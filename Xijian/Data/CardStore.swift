import Foundation

/// 字卡库（移植自 Android 版 data/CardStore.kt）。
/// 分类结构：topBar（聊天顶部字卡）/ mind（想法情绪）/ general（通用）/ role（角色）/ voice（语音）/ message（消息字卡）。
final class CardStore {
    static let shared = CardStore()

    private struct CardFile: Codable {
        var categories: [CardCategory]
    }

    private var cache: [CardCategory]?
    private let file = "cards.json"

    private init() {}

    private static let mergeKeyPrefix = "xijian.card.merge."

    // MARK: - 读写

    func load() -> [CardCategory] {
        if let cache { return cache }
        if !AppEnvironment.isDemo,
           let data = LocalJSON.load(file, as: CardFile.self),
           !data.categories.isEmpty {
            cache = data.categories
            return data.categories
        }
        let preset = Self.emptyPreset()
        cache = preset
        if !AppEnvironment.isDemo {
            LocalJSON.save(CardFile(categories: preset), to: file)
        }
        return preset
    }

    func save(_ categories: [CardCategory]) {
        cache = categories
        if !AppEnvironment.isDemo {
            LocalJSON.save(CardFile(categories: categories), to: file)
        }
    }

    static func emptyPreset() -> [CardCategory] {
        [
            CardCategory(type: "topBar", name: "天气"),
            CardCategory(type: "topBar", name: "时间"),
            CardCategory(type: "topBar", name: "对方状态"),
            CardCategory(type: "topBar", name: "空闲状态"),
            CardCategory(type: "topBar", name: "心情状态"),
            CardCategory(type: "general", name: "文字"),
            CardCategory(type: "general", name: "emoji"),
            CardCategory(type: "general", name: "数字"),
            CardCategory(type: "general", name: "颜文字"),
            CardCategory(type: "general", name: "拍一拍")
        ]
    }

    subscript(type: String, name: String) -> CardCategory? {
        load().first { $0.type == type && $0.name == name }
    }

    func isMergeWithText(_ name: String) -> Bool {
        UserDefaults.standard.bool(forKey: Self.mergeKeyPrefix + name)
    }

    func setMergeWithText(_ name: String, merged: Bool) {
        UserDefaults.standard.set(merged, forKey: Self.mergeKeyPrefix + name)
    }

    // MARK: - 查询

    func topBarPools() -> [String: [String]] {
        var result: [String: [String]] = [:]
        for category in load() where category.type == "topBar" {
            result[category.name] = category.items.map { $0.name }.filter { !$0.isEmpty }
        }
        return result
    }

    func mindCards(_ categoryName: String) -> [String] {
        load()
            .filter { $0.type == "mind" && $0.name == categoryName }
            .flatMap { $0.items.map { $0.name } }
            .filter { !$0.isEmpty }
    }

    func patCards() -> [String] {
        load()
            .filter { $0.type == "general" && $0.name == "拍一拍" }
            .flatMap { $0.items.map { $0.name } }
            .filter { !$0.isEmpty }
    }

    func randomPokeText() -> String {
        var candidates: [String] = []
        for category in load() where category.type == "general" && category.name == "拍一拍" && !category.disabled {
            candidates.append(contentsOf: category.items.map { $0.name }.filter { !$0.isEmpty })
        }
        return candidates.randomElement() ?? ""
    }

    func randomEmojiCard() -> String? {
        var candidates: [String] = []
        for category in load()
        where category.type == "general" && !category.disabled &&
            (category.name == "emoji" || category.name == "颜文字" || category.name == "表情") {
            candidates.append(contentsOf: category.items.map { $0.name }.filter { !$0.isEmpty })
        }
        return candidates.randomElement()
    }

    func randomRoleCard(contactName: String?) -> String? {
        guard let contactName, !contactName.isEmpty else { return nil }
        var candidates: [String] = []
        for category in load()
        where category.type == "role" && !category.disabled && category.owner == contactName {
            candidates.append(contentsOf: category.items.map { $0.name }.filter { !$0.isEmpty })
        }
        return candidates.randomElement()
    }

    func voiceCards(contactName: String? = nil) -> [WordCard] {
        load()
            .filter { category in
                category.type == "voice" && !category.disabled &&
                    ((contactName ?? "").isEmpty || category.owner == contactName)
            }
            .flatMap { $0.items }
            .filter { !$0.name.isEmpty && !$0.audio.isEmpty && FileManager.default.fileExists(atPath: $0.audio) }
    }

    func randomVoiceCardAny(contactName: String? = nil) -> WordCard? {
        voiceCards(contactName: contactName).randomElement()
    }

    // MARK: - 抽卡

    private struct Pick {
        let categoryName: String
        let type: String
        let name: String
    }

    private func incrementUseCount(_ categories: inout [CardCategory], type: String, categoryName: String, name: String) {
        for index in categories.indices where categories[index].type == type && categories[index].name == categoryName {
            for itemIndex in categories[index].items.indices where categories[index].items[itemIndex].name == name {
                categories[index].items[itemIndex].useCount += 1
            }
        }
    }

    /// 抽 1-2 张字卡，支持「与文字合并」，并累加使用次数（对应 Android randomCardText）。
    func randomCardText(contactName: String? = nil, allowEmojiCards: Bool = true, messageCardProb: Int = 35) -> String {
        var categories = load()
        let ownerName = contactName ?? ""
        var candidates: [Pick] = []

        for category in categories {
            if category.disabled { continue }
            if category.type == "general" && (category.name == "拍一拍" || category.name == "数字") { continue }
            if !allowEmojiCards && category.type == "general" &&
                (category.name == "emoji" || category.name == "颜文字" || category.name == "表情") { continue }
            if category.type == "role" && (ownerName.isEmpty || category.owner != ownerName) { continue }
            if category.type == "message" && (ownerName.isEmpty || category.name != ownerName) { continue }
            if category.type == "general" || category.type == "role" {
                for item in category.items where item.audio.isEmpty {
                    candidates.append(Pick(categoryName: category.name, type: category.type, name: item.name))
                }
            }
        }

        let ownMessageCards: [Pick] = categories
            .filter { $0.type == "message" && !$0.disabled && !ownerName.isEmpty && $0.name == ownerName }
            .flatMap { category in
                category.items
                    .filter { !$0.name.isEmpty && $0.audio.isEmpty }
                    .map { Pick(categoryName: category.name, type: "message", name: $0.name) }
            }
        let messageCardLimit = min(max(messageCardProb, 0), 100)
        if let pick = ownMessageCards.randomElement(),
           candidates.isEmpty || Double.random(in: 0..<100) < Double(messageCardLimit) {
            incrementUseCount(&categories, type: pick.type, categoryName: pick.categoryName, name: pick.name)
            save(categories)
            return pick.name
        }
        if candidates.isEmpty {
            return "你还没有添加字卡，在侧边栏字卡里添加一些吧。"
        }

        let mergedGeneral = categories
            .filter { $0.type == "general" && !$0.disabled && $0.name != "文字" && isMergeWithText($0.name) }
            .map { $0.name }
        var selected: [Pick] = []
        if !mergedGeneral.isEmpty && Double.random(in: 0..<1) < 0.3 {
            for name in ["文字"] + mergedGeneral {
                let cards = candidates.filter { $0.type == "general" && $0.categoryName == name }
                if let card = cards.randomElement() { selected.append(card) }
            }
        } else {
            let count = 1 + Int.random(in: 0..<2)
            var used = Set<Int>()
            var attempts = 0
            while selected.count < count && attempts < 20 {
                let index = Int.random(in: 0..<candidates.count)
                if used.insert(index).inserted { selected.append(candidates[index]) }
                attempts += 1
            }
        }
        if selected.isEmpty, let card = candidates.randomElement() {
            selected.append(card)
        }
        for pick in selected {
            incrementUseCount(&categories, type: pick.type, categoryName: pick.categoryName, name: pick.name)
        }
        save(categories)
        return selected.shuffled().map { $0.name }.joined(separator: " ")
    }

    /// 回答用户提问时，从可用字卡中随机选 1...maxCards 张合并回复。
    func randomAskReply(contactName: String?, maxCards: Int) -> String {
        var categories = load()
        let ownerName = contactName ?? ""
        var candidates: [Pick] = []
        for category in categories {
            if category.disabled { continue }
            if category.type == "general" {
                if category.name == "拍一拍" || category.name == "数字" { continue }
                for item in category.items where item.audio.isEmpty && !item.name.isEmpty {
                    candidates.append(Pick(categoryName: category.name, type: category.type, name: item.name))
                }
            } else if category.type == "role" {
                if ownerName.isEmpty || category.owner != ownerName { continue }
                for item in category.items where item.audio.isEmpty && !item.name.isEmpty {
                    candidates.append(Pick(categoryName: category.name, type: category.type, name: item.name))
                }
            } else if category.type == "message" {
                if ownerName.isEmpty || category.name != ownerName { continue }
                for item in category.items where item.audio.isEmpty && !item.name.isEmpty {
                    candidates.append(Pick(categoryName: category.name, type: category.type, name: item.name))
                }
            }
        }
        if candidates.isEmpty { return "嗯嗯" }
        let limit = min(max(maxCards, 1), 10)
        let count = limit <= 1 ? 1 : 1 + Int.random(in: 0..<limit)
        let selected = Array(candidates.shuffled().prefix(count))
        for pick in selected {
            incrementUseCount(&categories, type: pick.type, categoryName: pick.categoryName, name: pick.name)
        }
        save(categories)
        return selected.map { $0.name }.joined(separator: " ")
    }

    // MARK: - 消息字卡（从用户聊天内容里拾取单字）

    private func isMeaningfulPart(_ part: String) -> Bool {
        part.unicodeScalars.contains { CharacterSet.alphanumerics.contains($0) }
    }

    func pickMessageCardText(_ sourceText: String) -> String? {
        let raw = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { return nil }
        // Swift 的 Character 即字素簇，对应 Android 的 BreakIterator.getCharacterInstance()
        let parts = raw.filter { !$0.isWhitespace }.map { String($0) }
        if parts.count < 2 { return nil }
        let maxLen = min(parts.count, 6)
        let minLen = min(parts.count, 2)
        for _ in 0..<16 {
            let target = maxLen > minLen ? Int.random(in: minLen...maxLen) : minLen
            let indices = Array(parts.indices.shuffled().prefix(target)).sorted()
            var picked = indices.map { parts[$0] }.joined()
            picked = String(picked.drop(while: { "，,。.、！!？?；;：: ".contains($0) }))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let meaningful = indices.filter { isMeaningfulPart(parts[$0]) }.count
            if meaningful >= 1 && picked.count >= 2 {
                return picked
            }
        }
        let validIndices = parts.indices.filter { isMeaningfulPart(parts[$0]) }
        if validIndices.isEmpty { return nil }
        let count = min(validIndices.count, 3)
        let picked = Array(validIndices.shuffled().prefix(count)).sorted()
            .map { parts[$0] }.joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return picked.isEmpty ? nil : picked
    }

    @discardableResult
    func addMessageCard(contactName: String, cardText: String) -> Bool {
        let owner = contactName.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = cardText.trimmingCharacters(in: .whitespacesAndNewlines)
        if owner.isEmpty || text.isEmpty { return false }
        var categories = load()
        if let index = categories.firstIndex(where: { $0.type == "message" && $0.name == owner }) {
            if categories[index].items.contains(where: { $0.name == text }) { return false }
            categories[index].items.append(WordCard(name: text, category: owner))
        } else {
            categories.append(CardCategory(
                type: "message",
                name: owner,
                items: [WordCard(name: text, category: owner)]
            ))
        }
        save(categories)
        return true
    }

    @discardableResult
    func createMessageCardFromText(contactName: String, sourceText: String) -> String? {
        guard let text = pickMessageCardText(sourceText) else { return nil }
        return addMessageCard(contactName: contactName, cardText: text) ? text : nil
    }

    func addPatCard(_ text: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return }
        var categories = load()
        if let index = categories.firstIndex(where: { $0.type == "general" && $0.name == "拍一拍" }) {
            if categories[index].items.contains(where: { $0.name == value }) { return }
            categories[index].items.insert(WordCard(name: value), at: 0)
        } else {
            categories.append(CardCategory(type: "general", name: "拍一拍", items: [WordCard(name: value)]))
        }
        save(categories)
    }

    // MARK: - 信件字卡（对应 Android sampleLetterWords / randomLetterWords / randomReplyWords）

    /// 联系人自动写信：随机抽 1-100 张字卡。
    func randomLetterWords(contactName: String? = nil) -> [LetterWord] {
        let count = 1 + Int.random(in: 0..<100)
        return sampleLetterWords(count: count, contactName: contactName)
    }

    /// 联系人回信：随机抽 1-100 张字卡。
    func randomReplyWords(contactName: String? = nil) -> [LetterWord] {
        let count = 1 + Int.random(in: 0..<100)
        return sampleLetterWords(count: count, contactName: contactName)
    }

    private func sampleLetterWords(count: Int, contactName: String? = nil) -> [LetterWord] {
        let categories = load()
        var candidates: [LetterWord] = []
        for category in categories {
            if category.disabled { continue }
            if category.type == "general" && category.name != "拍一拍" {
                for item in category.items where item.audio.isEmpty && !item.name.isEmpty {
                    candidates.append(LetterWord(name: item.name, category: cardCategoryDisplayName(category)))
                }
            } else if category.type == "role", let contactName, !contactName.isEmpty,
                      category.owner == contactName {
                for item in category.items where item.audio.isEmpty && !item.name.isEmpty {
                    candidates.append(LetterWord(name: item.name, category: cardCategoryDisplayName(category)))
                }
            }
        }
        if candidates.isEmpty { return [] }
        return (0..<count).map { _ in candidates.randomElement()! }
    }
}

/// 字卡分类显示名（移植自 Android CardStore.kt 的 cardCategoryDisplayName）。
func cardCategoryDisplayName(_ category: CardCategory) -> String {
    if category.type == "role" || category.type == "voice" {
        let owner = category.owner
        if !category.label.isEmpty { return "\(owner).\(category.label)" }
        if category.name == owner { return owner }
        let suffix: String
        if category.name.hasPrefix("\(owner)#") {
            suffix = String(category.name.dropFirst(owner.count + 1))
        } else if category.name.hasPrefix("\(owner).") {
            suffix = String(category.name.dropFirst(owner.count + 1))
        } else {
            suffix = ""
        }
        return suffix.isEmpty ? owner : "\(owner).\(suffix)"
    }
    return category.name
}
