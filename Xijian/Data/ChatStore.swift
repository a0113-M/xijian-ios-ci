import Foundation
import Combine

/// 聊天数据与逻辑（移植自 Android 版 ChatRepository.kt + ChatViewModel.kt + ChatTyping.kt）。
/// Android 版使用 Room 数据库，iOS 版用 `chat.json` 单文件存储（联系人 + 全部消息）。
@MainActor
final class ChatStore: ObservableObject {
    static let shared = ChatStore()

    @Published private(set) var contacts: [Contact] = []
    @Published private(set) var messages: [Message] = []
    @Published private(set) var typingContacts: Set<Int64> = []
    private(set) var activeContactId: Int64?

    private struct ChatFile: Codable {
        var contacts: [Contact]
        var messages: [Message]
        var nextContactId: Int64
        var nextMessageId: Int64
    }

    private let fileName = "chat.json"
    private var nextContactId: Int64 = 1
    private var nextMessageId: Int64 = 1
    private var typingCounts: [Int64: Int] = [:]

    private init() {
        if AppEnvironment.isDemo {
            let seed = DemoData.build()
            contacts = seed.contacts
            messages = seed.messages
            nextContactId = seed.nextContactId
            nextMessageId = seed.nextMessageId
        } else if let data = LocalJSON.load(fileName, as: ChatFile.self) {
            contacts = data.contacts
            messages = data.messages
            nextContactId = data.nextContactId
            nextMessageId = data.nextMessageId
        }
    }

    // MARK: - 基础工具

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static func nowTime() -> String {
        timeFormatter.string(from: Date())
    }

    static func timeString(ms: Int64) -> String {
        timeFormatter.string(from: Date(timeIntervalSince1970: Double(ms) / 1000))
    }

    static func nowMs() -> Int64 {
        Int64(Date().timeIntervalSince1970 * 1000)
    }

    private func persist() {
        guard !AppEnvironment.isDemo else { return }
        LocalJSON.save(
            ChatFile(
                contacts: contacts,
                messages: messages,
                nextContactId: nextContactId,
                nextMessageId: nextMessageId
            ),
            to: fileName
        )
    }

    // MARK: - 查询

    func contact(_ id: Int64) -> Contact? {
        contacts.first { $0.id == id }
    }

    /// 某个联系人的消息，按 sentAt、id 升序。
    func messages(for contactId: Int64) -> [Message] {
        messages
            .filter { $0.contactId == contactId }
            .sorted { ($0.sentAt, $0.id) < ($1.sentAt, $1.id) }
    }

    func recentMessages(contactId: Int64, limit: Int = 12) -> [Message] {
        Array(
            messages
                .filter { $0.contactId == contactId && !$0.withdrawn }
                .sorted { ($0.sentAt, $0.id) > ($1.sentAt, $1.id) }
                .prefix(limit)
        )
    }

    func searchMessages(_ query: String) -> [MessageSearchRow] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if keyword.isEmpty { return [] }
        let hiddenContactIds = Set(
            contacts
                .filter { !$0.isGroup && ($0.chatType == "ai" || $0.name == "占卜聊天") }
                .map { $0.id }
        )
        let nameById = Dictionary(uniqueKeysWithValues: contacts.map { ($0.id, $0.name) })
        return messages
            .filter { message in
                !message.withdrawn &&
                    !hiddenContactIds.contains(message.contactId) &&
                    (message.text.localizedCaseInsensitiveContains(keyword) ||
                        (message.quoteText ?? "").localizedCaseInsensitiveContains(keyword) ||
                        message.senderName.localizedCaseInsensitiveContains(keyword))
            }
            .sorted { ($0.sentAt, $0.id) > ($1.sentAt, $1.id) }
            .prefix(100)
            .compactMap { message in
                guard let name = nameById[message.contactId] else { return nil }
                return MessageSearchRow(
                    id: message.id,
                    contactId: message.contactId,
                    contactName: name,
                    text: message.text,
                    time: message.time
                )
            }
    }

    // MARK: - 打开 / 关闭聊天

    func openChat(_ contactId: Int64) {
        activeContactId = contactId
        clearUnread(contactId)
    }

    func closeChat(_ contactId: Int64? = nil) {
        if contactId == nil || activeContactId == contactId {
            activeContactId = nil
        }
    }

    private func clearUnread(_ contactId: Int64) {
        guard let index = contacts.firstIndex(where: { $0.id == contactId }), contacts[index].unread != 0 else { return }
        contacts[index].unread = 0
        persist()
    }

    // MARK: - 发送

    func send(to contactId: Int64, text: String, quoteText: String? = nil, sticker: Bool = false) {
        sendCore(to: contactId, text: text, quoteText: quoteText, sticker: sticker, allowPatBack: false)
    }

    /// 对应 Android ChatViewModel.sendPat：发送「我拍了拍 TA」，联系人 30% 概率拍回来。
    func sendPat(to contactId: Int64, text: String, targetName: String? = nil) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, let contact = contact(contactId) else { return }
        let cleanedTarget = targetName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let displayTarget = cleanedTarget.isEmpty ? contact.name : cleanedTarget
        let display = "我" + value.replacingOccurrences(of: "你", with: displayTarget)
        sendCore(to: contactId, text: "pat:" + display, quoteText: nil, sticker: false, allowPatBack: true)
    }

    private func sendCore(to contactId: Int64, text: String, quoteText: String?, sticker: Bool, allowPatBack: Bool) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        let now = Self.nowTime()
        let ts = Self.nowMs()
        let id = nextMessageId
        nextMessageId += 1
        let quote = quoteText?.trimmingCharacters(in: .whitespacesAndNewlines)
        let message = Message(
            id: id,
            contactId: contactId,
            text: value,
            fromMe: true,
            time: now,
            sentAt: ts,
            quoteText: (quote?.isEmpty ?? true) ? nil : quote,
            sticker: sticker
        )
        messages.append(message)
        let preview = Self.outgoingPreview(value, sticker: sticker)
        updateContact(contactId) { contact in
            contact.lastMessage = preview
            contact.time = now
            contact.unread = 0
            contact.lastAt = ts
        }
        persist()
        maybeCreateMessageCard(contactId: contactId, text: value, sticker: sticker)
        Task { [weak self] in
            await self?.autoReply(
                contactId: contactId,
                sentText: allowPatBack ? "" : value,
                sentSticker: sticker,
                allowPatBack: allowPatBack
            )
        }
    }

    /// 提问消息：先发出「ask|时长|最多字卡数|问题」，到时间后追加字卡回答（对应 Android sendAskQuestion）。
    /// 返回值是这条提问消息的 id（追加回答时用）。
    @discardableResult
    func sendAskQuestion(
        to contactId: Int64,
        question: String,
        replySeconds: Int,
        maxCards: Int,
        targetMembers: [String] = []
    ) -> Int64 {
        let clean = question
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "|", with: "｜")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        guard !clean.isEmpty else { return 0 }
        let unlimited = replySeconds <= 0
        let delaySec = unlimited ? 0 : min(max(replySeconds, 1), 86400)
        let waitMs: Int64 = unlimited ? Int64.random(in: 2500...7000) : Int64(delaySec) * 1000
        let cardLimit = min(max(maxCards, 1), 10)
        let payload = "ask|\(delaySec)|\(cardLimit)|\(String(clean.prefix(200)))"

        let now = Self.nowTime()
        let ts = Self.nowMs()
        let id = nextMessageId
        nextMessageId += 1
        messages.append(Message(
            id: id,
            contactId: contactId,
            text: payload,
            fromMe: true,
            time: now,
            sentAt: ts
        ))
        updateContact(contactId) { contact in
            contact.lastMessage = Self.outgoingPreview(payload, sticker: false)
            contact.time = now
            contact.unread = 0
            contact.lastAt = ts
        }
        persist()

        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(waitMs) * 1_000_000)
            guard let self, let chatContact = self.contact(contactId) else { return }
            let isGroup = chatContact.isGroup
            let memberNames = isGroup ? self.groupMemberNames(contactId) : []
            var responders: [String] = []
            if isGroup {
                var seen = Set<String>()
                let picked = targetMembers
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty && memberNames.contains($0) }
                responders = picked.filter { seen.insert($0).inserted }
                if responders.isEmpty, let one = memberNames.randomElement() {
                    responders = [one]
                }
            } else {
                responders = [""]
            }
            if responders.isEmpty { return }
            for (index, responder) in responders.enumerated() {
                if index > 0 {
                    try? await Task.sleep(nanoseconds: 350_000_000)
                }
                let senderName = isGroup ? responder : ""
                let cardOwner = isGroup ? responder : chatContact.name
                if cardOwner.isEmpty { continue }
                let reply = CardStore.shared.randomAskReply(contactName: cardOwner, maxCards: cardLimit)
                if !reply.isEmpty {
                    let answerer = senderName.isEmpty ? chatContact.name : senderName
                    self.appendAskAnswer(messageId: id, answerer: answerer, answer: reply)
                }
            }
        }
        return id
    }

    /// 给 ask| 提问消息追加一条字卡回答（answers 是 JSON 数组，存在 payload 第五段）。
    func appendAskAnswer(messageId: Int64, answerer: String, answer: String) {
        guard let index = messages.firstIndex(where: { $0.id == messageId }) else { return }
        let raw = messages[index].text
        guard raw.hasPrefix("ask|") else { return }
        let parts = raw.components(separatedBy: "|")
        guard parts.count >= 4 else { return }
        let base = parts[0...3].joined(separator: "|")
        var entries: [[String: String]] = []
        if parts.count >= 5 {
            let rest = parts[4...].joined(separator: "|")
            if let data = rest.data(using: .utf8),
               let existing = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                entries = existing.map {
                    ["name": ($0["name"] as? String) ?? "", "text": ($0["text"] as? String) ?? ""]
                }
            }
        }
        entries.append([
            "name": answerer.replacingOccurrences(of: "|", with: " ").trimmingCharacters(in: .whitespaces),
            "text": answer.replacingOccurrences(of: "|", with: " ").trimmingCharacters(in: .whitespaces)
        ])
        let jsonData = try? JSONSerialization.data(withJSONObject: entries, options: [])
        let json = jsonData.flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        messages[index].text = base + "|" + json
        persist()
    }

    static func outgoingPreview(_ value: String, sticker: Bool) -> String {
        if sticker && (value.hasPrefix("img:") || value.hasPrefix("mood:") || value.hasPrefix("wcemoji:")) {
            return "[表情包]"
        }
        if value.hasPrefix("ask|") {
            let parts = value.components(separatedBy: "|")
            let question = parts.count > 3 ? parts[3] : ""
            return question.isEmpty ? "[提问]" : "[提问] \(question)"
        }
        if value.hasPrefix("img:") { return "[图片]" }
        if value.hasPrefix("audio:") { return "[语音]" }
        if value.hasPrefix("pat:") {
            let text = String(value.dropFirst(4))
            return text.isEmpty ? "拍了拍" : text
        }
        if value.hasPrefix("tginvite|") { return "[陪伴邀请]" }
        return value
    }

    private static func incomingPreview(_ value: String, isSticker: Bool) -> String {
        if isSticker { return "[表情包]" }
        if value.hasPrefix("img:") { return "[图片]" }
        if value.hasPrefix("audio:") { return "[语音]" }
        if value.hasPrefix("pat:") {
            let text = String(value.dropFirst(4))
            return text.isEmpty ? "拍了拍" : text
        }
        if value.hasPrefix("hb|") { return "[红包]" }
        if value.hasPrefix("tginvite|") { return "[陪伴邀请]" }
        return value
    }

    // MARK: - 收到消息 / 抽卡

    @discardableResult
    func receiveCard(
        contactId: Int64,
        text: String,
        quoteText: String? = nil,
        thought: String = "",
        mood: String = "",
        senderName: String = "",
        sticker: Bool = false
    ) -> Int64 {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return 0 }
        let now = Self.nowTime()
        let ts = Self.nowMs()
        let isSticker = sticker || value.hasPrefix("mood:") || value.hasPrefix("wcemoji:")
        let id = nextMessageId
        nextMessageId += 1
        let quote = quoteText?.trimmingCharacters(in: .whitespacesAndNewlines)
        let message = Message(
            id: id,
            contactId: contactId,
            text: value,
            fromMe: false,
            time: now,
            sentAt: ts,
            quoteText: (quote?.isEmpty ?? true) ? nil : quote,
            thought: thought,
            mood: mood,
            senderName: senderName,
            sticker: isSticker
        )
        messages.append(message)
        let preview = Self.incomingPreview(value, isSticker: isSticker)
        let isActive = activeContactId == contactId
        updateContact(contactId) { contact in
            contact.lastMessage = preview
            contact.time = now
            contact.lastAt = ts
            contact.unread = isActive ? 0 : contact.unread + 1
        }
        persist()
        return id
    }

    /// 对应 Android ChatViewModel.drawCard()：按当前联系人抽 1-2 张字卡，以对方消息发出来。
    func drawCard(contactId: Int64) {
        guard let contact = contact(contactId) else { return }
        let probability = ProbabilityStore.shared.contact(contactId)
        let text = CardStore.shared.randomCardText(
            contactName: contact.name,
            messageCardProb: probability.messageCardProb
        )
        receiveCard(contactId: contactId, text: text)
    }

    // MARK: - 自动回复

    private func maybeCreateMessageCard(contactId: Int64, text: String, sticker: Bool) {
        if sticker { return }
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.count < 2 { return }
        let prefixes = ["img:", "audio:", "sys:", "sysg:", "pat:", "hb|", "tginvite|", "mood:", "wcemoji:", "["]
        if prefixes.contains(where: { raw.hasPrefix($0) }) { return }
        guard let contact = contact(contactId) else { return }
        if contact.chatType == "ai" || contact.name == "占卜聊天" { return }
        if Double.random(in: 0..<1) >= 0.05 { return }
        let owner: String
        if contact.isGroup {
            guard let picked = groupMemberNames(contactId).randomElement() else { return }
            owner = picked
        } else {
            owner = contact.name
        }
        CardStore.shared.createMessageCardFromText(contactName: owner, sourceText: raw)
    }

    private func markLastOutgoingRead(contactId: Int64, status: String) {
        guard let index = messages.lastIndex(where: { $0.contactId == contactId && $0.fromMe }) else { return }
        messages[index].readStatus = status
        persist()
    }

    private func autoReply(contactId: Int64, sentText: String = "", sentSticker: Bool = false, allowPatBack: Bool = false) async {
        let settings = ChatSettingsStore.shared.read(contactId)
        let probability = ProbabilityStore.shared.contact(contactId)
        // 没开「已读不回」时每条都会回复；开启后按 ignoreProb 概率不回复
        if settings.readOnly && Double.random(in: 0..<100) < Double(probability.ignoreProb) {
            markLastOutgoingRead(contactId: contactId, status: "已读不回")
            return
        }
        markLastOutgoingRead(contactId: contactId, status: "已读")

        let minSec = max(settings.replyMinSec, 1)
        let maxSec = max(settings.replyMaxSec, minSec)
        let delayMs: Int64 = maxSec > minSec
            ? Int64.random(in: Int64(minSec) * 1000...Int64(maxSec) * 1000)
            : Int64(minSec) * 1000
        typingBegin(contactId)
        var typingActive = true
        func endTyping() {
            if typingActive {
                typingActive = false
                self.typingEnd(contactId)
            }
        }
        defer { endTyping() }

        try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)

        let cardStore = CardStore.shared
        if allowPatBack && Double.random(in: 0..<1) < 0.3 {
            let pat = cardStore.randomPokeText()
            if !pat.isEmpty {
                let fallback = contact(contactId)?.name ?? ""
                let name = groupSenderName(contactId: contactId, sentText: sentText)
                let patName = name.isEmpty ? fallback : name
                let patText = "pat:" + patName + pat.replacingOccurrences(of: "你", with: "我")
                receiveCard(contactId: contactId, text: patText, senderName: name)
                return
            }
        }

        let chatContact = contact(contactId)
        let isGroup = chatContact?.isGroup == true
        let senderName = groupSenderName(contactId: contactId, sentText: sentText)
        let contactName = chatContact?.name ?? ""
        let cardContactName = senderName.isEmpty ? contactName : senderName

        let roll = Double.random(in: 0..<100)
        let textLimit = Double(probability.textCardProb)
        let emojiLimit = textLimit + Double(probability.emojiCardProb)
        let voiceLimit = emojiLimit + Double(probability.voiceCardProb)
        let exclusiveLimit = voiceLimit + Double(probability.exclusiveCardProb)
        let plainText: () -> String = {
            cardStore.randomCardText(contactName: cardContactName, allowEmojiCards: false, messageCardProb: probability.messageCardProb)
        }
        let card: String
        if roll < textLimit {
            card = plainText()
        } else if roll < emojiLimit {
            card = cardStore.randomEmojiCard() ?? plainText()
        } else if roll < voiceLimit {
            // 语音字卡留到阶段 3 移植，先用文字字卡兜底
            card = plainText()
        } else if roll < exclusiveLimit {
            card = cardStore.randomRoleCard(contactName: cardContactName) ?? plainText()
        } else {
            card = plainText()
        }

        // 30% 概率引用最近一条消息
        var quote: String? = nil
        if Double.random(in: 0..<1) < 0.3 {
            let candidates = recentMessages(contactId: contactId, limit: 16).filter { message in
                let text = message.text
                if message.withdrawn || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
                let blocked = ["sys:", "sysg:", "tginvite|", "ask|", "interact|", "pat:"]
                if blocked.contains(where: { text.hasPrefix($0) }) { return false }
                if message.fromMe { return true }
                return isGroup && settings.allowQuote && !message.senderName.isEmpty && message.senderName != senderName
            }
            if let message = candidates.randomElement() {
                let sender: String
                if message.fromMe {
                    sender = "我"
                } else {
                    sender = message.senderName.isEmpty ? (contactName.isEmpty ? "TA" : contactName) : message.senderName
                }
                let isSticker = message.sticker || message.text.hasPrefix("mood:") || message.text.hasPrefix("wcemoji:")
                quote = QuoteCodec.encode(fromMe: message.fromMe, sticker: isSticker, sender: sender, text: message.text)
            }
        }

        // 群聊 42% 概率 @ 一位成员
        var mentionTarget: String? = nil
        if isGroup && settings.allowMention && Double.random(in: 0..<1) < 0.42 {
            let profile = UserProfileStore.shared.read()
            let userName = profile.name.isEmpty ? "我" : profile.name
            let names = [userName] + groupMemberNames(contactId)
            var seen = Set<String>()
            let filtered = names.filter { !$0.isEmpty && $0 != senderName && seen.insert($0).inserted }
            mentionTarget = filtered.randomElement()
        }

        let mentionable = !card.isEmpty &&
            !["img:", "audio:", "mood:", "wcemoji:", "hb|", "pat:", "tginvite|"].contains(where: { card.hasPrefix($0) })
        let finalCard: String
        if mentionable, let mention = mentionTarget {
            finalCard = "@\(mention) \(card)"
        } else {
            finalCard = card
        }

        let mind = MindGenerator.generate(contactId: contactId)
        receiveCard(
            contactId: contactId,
            text: finalCard,
            quoteText: quote,
            thought: mind.thought,
            mood: mind.mood,
            senderName: senderName
        )
        endTyping()

        // 5% 概率追加一拍
        if Double.random(in: 0..<100) < Double(probability.pokeProb) {
            let poke = cardStore.randomPokeText()
            if !poke.isEmpty {
                try? await Task.sleep(nanoseconds: UInt64(Int64.random(in: 500...1200)) * 1_000_000)
                let name = senderName.isEmpty ? (contact(contactId)?.name ?? "") : senderName
                receiveCard(
                    contactId: contactId,
                    text: "pat:" + name + poke.replacingOccurrences(of: "你", with: "我"),
                    senderName: senderName
                )
            }
        }
    }

    // MARK: - 群聊

    func groupMemberNames(_ contactId: Int64) -> [String] {
        guard let contact = contact(contactId), contact.isGroup else { return [] }
        let ids = GroupStore.shared.members(of: contactId)
        var names: [String]
        if !ids.isEmpty {
            names = ids.compactMap { memberId in
                contacts.first { $0.id == memberId && !$0.isGroup }?.name
            }
        } else {
            names = contacts
                .filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" }
                .map { $0.name }
        }
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    func groupSenderName(contactId: Int64, sentText: String = "") -> String {
        guard let contact = contact(contactId), contact.isGroup else { return "" }
        let names = groupMemberNames(contactId)
        if !names.isEmpty {
            if !sentText.isEmpty {
                let mentioned = names.filter { !$0.isEmpty && sentText.contains("@\($0)") }
                if let picked = mentioned.randomElement() { return picked }
            }
            return names.randomElement() ?? ""
        }
        return ""
    }

    // MARK: - 联系人管理

    @discardableResult
    func addContact(
        name: String,
        avatar: String = "",
        isGroup: Bool = false,
        chatType: String = "card",
        memberCount: Int = 0,
        memberIds: [Int64] = []
    ) -> Int64 {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return 0 }
        let id = nextContactId
        nextContactId += 1
        let avatarText = avatar.trimmingCharacters(in: .whitespacesAndNewlines)
        let status: String
        if isGroup {
            status = memberCount > 0 ? "\(memberCount) 人" : "群聊"
        } else {
            status = "在线"
        }
        let contact = Contact(
            id: id,
            name: clean,
            avatar: avatarText.isEmpty ? String(clean.prefix(1)) : avatarText,
            lastMessage: isGroup ? "群聊创建成功" : "新联系人",
            time: Self.nowTime(),
            unread: 0,
            mood: "平静",
            status: status,
            isGroup: isGroup,
            chatType: chatType == "ai" ? "ai" : "card",
            avatarImage: "",
            lastAt: Self.nowMs()
        )
        contacts.append(contact)
        persist()
        if isGroup && id > 0 {
            GroupStore.shared.save(id, memberIds: memberIds)
            receiveCard(contactId: id, text: "sys:群聊创建成功")
        }
        return id
    }

    func updateGroupMembers(groupId: Int64, memberIds: [Int64]) {
        GroupStore.shared.save(groupId, memberIds: memberIds)
        updateContact(groupId) { $0.status = "\(memberIds.count) 人" }
        persist()
    }

    func deleteContact(_ contactId: Int64) {
        contacts.removeAll { $0.id == contactId }
        messages.removeAll { $0.contactId == contactId }
        GroupStore.shared.remove(contactId)
        persist()
    }

    func updateContact(_ contactId: Int64, name: String, avatar: String, isGroup: Bool, avatarImage: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let avatarText = avatar.trimmingCharacters(in: .whitespacesAndNewlines)
        updateContact(contactId) { contact in
            contact.name = clean
            contact.avatar = avatarText.isEmpty ? String(clean.prefix(1)) : avatarText
            contact.isGroup = isGroup
            contact.avatarImage = avatarImage
        }
        persist()
    }

    func updateMoodStatus(_ contactId: Int64, mood: String, status: String) {
        updateContact(contactId) { contact in
            contact.mood = mood.trimmingCharacters(in: .whitespacesAndNewlines)
            contact.status = status.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        persist()
    }

    func clearMessages(_ contactId: Int64) {
        messages.removeAll { $0.contactId == contactId }
        updateContact(contactId) { contact in
            contact.lastMessage = ""
            contact.time = ""
        }
        persist()
    }

    func deleteMessage(_ messageId: Int64) {
        guard let target = messages.first(where: { $0.id == messageId }) else { return }
        messages.removeAll { $0.id == messageId }
        syncPreview(contactId: target.contactId)
        persist()
    }

    func updateMessage(_ messageId: Int64, text: String) {
        guard let index = messages.firstIndex(where: { $0.id == messageId }) else { return }
        messages[index].text = text
        syncPreview(contactId: messages[index].contactId)
        persist()
    }

    func withdrawMessage(_ messageId: Int64) {
        guard let index = messages.firstIndex(where: { $0.id == messageId }) else { return }
        messages[index].withdrawn = true
        syncPreview(contactId: messages[index].contactId)
        persist()
    }

    private func syncPreview(contactId: Int64) {
        let latest = messages
            .filter { $0.contactId == contactId && !$0.withdrawn }
            .max { ($0.sentAt, $0.id) < ($1.sentAt, $1.id) }
        updateContact(contactId) { contact in
            contact.lastMessage = latest?.text ?? ""
            contact.time = latest?.time ?? ""
        }
    }

    private func updateContact(_ contactId: Int64, _ transform: (inout Contact) -> Void) {
        guard let index = contacts.firstIndex(where: { $0.id == contactId }) else { return }
        transform(&contacts[index])
    }

    // MARK: - 正在输入

    private func typingBegin(_ contactId: Int64) {
        typingCounts[contactId, default: 0] += 1
        typingContacts.insert(contactId)
    }

    private func typingEnd(_ contactId: Int64) {
        guard let current = typingCounts[contactId] else { return }
        if current <= 1 {
            typingCounts.removeValue(forKey: contactId)
            typingContacts.remove(contactId)
        } else {
            typingCounts[contactId] = current - 1
        }
    }
}
