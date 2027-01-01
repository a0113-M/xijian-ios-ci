import Foundation
import Combine

/// 信件数据（移植自 Android 版 data/LetterStore.kt + LetterScreen.kt 的收发逻辑）。
@MainActor
final class LetterStore: ObservableObject {
    static let shared = LetterStore()

    @Published private(set) var letters: [Letter] = []

    private var pendingReplies: [String: Int64] = [:]
    private var lastAutoAt: Int64 = 0

    private struct LetterFile: Codable {
        var letters: [Letter] = []
        var pendingReplies: [String: Int64] = [:]
        var lastAutoAt: Int64 = 0
    }

    private let fileName = "letters.json"
    private var loaded = false

    private init() {}

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            letters = DemoData.buildLetters()
            return
        }
        guard let file = LocalJSON.load(fileName, as: LetterFile.self) else { return }
        letters = file.letters
        pendingReplies = file.pendingReplies
        lastAutoAt = file.lastAutoAt
    }

    private func persist() {
        LocalJSON.save(
            LetterFile(letters: letters, pendingReplies: pendingReplies, lastAutoAt: lastAutoAt),
            to: fileName
        )
    }

    func letter(_ id: Int64) -> Letter? {
        letters.first { $0.id == id }
    }

    func update(_ letter: Letter) {
        loadIfNeeded()
        guard let index = letters.firstIndex(where: { $0.id == letter.id }) else { return }
        letters[index] = letter
        persist()
    }

    func saveAll(_ list: [Letter]) {
        loadIfNeeded()
        letters = list
        persist()
    }

    // MARK: - 寄信 & 待回复

    @discardableResult
    func addOutgoing(to name: String, content: String) -> Letter {
        loadIfNeeded()
        let now = ChatStore.nowMs()
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let letter = Letter(
            id: now,
            from: name,
            content: "",
            timestamp: now,
            read: true,
            outgoing: true,
            words: [LetterWord(name: trimmed, category: "文字")]
        )
        letters.append(letter)
        // 寄出信后 30 秒 - 2 分钟内收到回信
        pendingReplies[String(now)] = now + 30_000 + Int64.random(in: 0..<90_000)
        persist()
        return letter
    }

    func removePendingReply(_ id: Int64) {
        if pendingReplies.removeValue(forKey: String(id)) != nil {
            persist()
        }
    }

    /// 处理到期的回信（对应 Android processDueReplies）。
    func processDueReplies() {
        loadIfNeeded()
        if pendingReplies.isEmpty { return }
        let now = ChatStore.nowMs()
        var changed = false
        for (key, dueAt) in pendingReplies {
            guard dueAt <= now else { continue }
            if let id = Int64(key), let index = letters.firstIndex(where: { $0.id == id }) {
                let letter = letters[index]
                if letter.replies.isEmpty {
                    let words = CardStore.shared.randomReplyWords(contactName: letter.from)
                    if !words.isEmpty {
                        let replyText = "亲爱的 我，\n\n" +
                            words.map { $0.name }.joined(separator: " ") +
                            "\n\n\(letter.from)\n\(Self.replyTimeText())"
                        letters[index].replies.append(replyText)
                    }
                }
            }
            pendingReplies.removeValue(forKey: key)
            changed = true
        }
        if changed { persist() }
    }

    private static func replyTimeText() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy/M/d HH:mm"
        return formatter.string(from: Date())
    }

    // MARK: - 自动来信：联系人按概率随机发信（对应 SettingsStore letterInterval / letterProb）

    func autoTick(contacts: [Contact]) {
        loadIfNeeded()
        if AppEnvironment.isDemo { return }
        let now = ChatStore.nowMs()
        let persons = contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" }
        guard let sender = persons.randomElement() else { return }
        let probability = ProbabilityStore.shared.contact(sender.id)
        let interval = Int64(probability.letterInterval) * 60 * 1000
        if now - lastAutoAt < interval { return }
        lastAutoAt = now
        persist()
        if Double.random(in: 0..<100) >= Double(probability.letterProb) { return }
        let words = CardStore.shared.randomLetterWords(contactName: sender.name)
        if words.isEmpty { return }
        let letter = Letter(
            id: now,
            from: sender.name,
            content: "",
            timestamp: now,
            read: false,
            words: words
        )
        letters.append(letter)
        persist()
    }
}
