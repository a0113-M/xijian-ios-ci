import Foundation

// 移植自 Android 版 data/Models.kt、data/db/Entities.kt、data/CardStore.kt、data/ChatSettingsStore.kt。

struct Contact: Identifiable, Codable, Equatable, Hashable {
    var id: Int64
    var name: String
    var avatar: String
    var lastMessage: String
    var time: String
    var unread: Int = 0
    var mood: String = "开心"
    var status: String = "在线"
    var isGroup: Bool = false
    var chatType: String = "card"
    var avatarImage: String = ""
    var lastAt: Int64 = 0
}

struct Message: Identifiable, Codable, Equatable {
    var id: Int64
    var contactId: Int64
    var text: String
    var fromMe: Bool
    var time: String
    var sentAt: Int64 = 0
    var withdrawn: Bool = false
    var quoteText: String? = nil
    var readStatus: String = ""
    var thought: String = ""
    var mood: String = ""
    var senderName: String = ""
    var sticker: Bool = false
}

struct MessageSearchRow: Identifiable, Equatable {
    var id: Int64
    var contactId: Int64
    var contactName: String
    var text: String
    var time: String
}

struct WordCard: Codable, Equatable {
    var name: String
    var useCount: Int = 0
    var category: String = ""
    var audio: String = ""
}

struct CardCategory: Codable, Equatable {
    var type: String
    var name: String
    var items: [WordCard] = []
    var disabled: Bool = false
    var contact: String = ""
    var label: String = ""

    /// 分类归属人（角色字卡 / 语音字卡取 contact，其余取分类名）。
    var owner: String {
        if (type == "role" || type == "voice") && !contact.isEmpty { return contact }
        return name
    }
}

struct ChatSettings: Codable, Equatable {
    var readOnly: Bool = false
    var proactive: Bool = true
    var showThought: Bool = true
    var showMood: Bool = true
    var interpretBall: Bool = false
    var callChatToMain: Bool = true
    var typingText: String = "对方正在输入中"
    var enterToSend: Bool = false
    var replyMinSec: Int = 1
    var replyMaxSec: Int = 60
    var chatBg: String = ""
    var chatBgImage: String = ""
    var divineEntry: String = "none"
    var pinned: Bool = false
    var allowMention: Bool = true
    var allowQuote: Bool = true
}

struct UserProfile: Codable, Equatable {
    var name: String = "我"
    var avatar: String = "我"
    var avatarImage: String = ""
}

/// 联系人概率设置（对应 Android 版 SettingsStore.kt 的 ContactProbability），阶段 1 先使用默认值。
struct ContactProbability: Codable, Equatable {
    var letterInterval: Int = 30
    var letterProb: Int = 5
    var momentInterval: Int = 30
    var momentProb: Int = 5
    var replyMomentProb: Int = 5
    var likeMomentProb: Int = 10
    var ignoreProb: Int = 50
    var textCardProb: Int = 40
    var messageCardProb: Int = 35
    var emojiCardProb: Int = 30
    var voiceCardProb: Int = 10
    var exclusiveCardProb: Int = 0
    var stickerDrawProb: Int = 30
    var pokeProb: Int = 5
    var thoughtProb: Int = 75
    var moodProb: Int = 75
}

struct TopBarState: Codable, Equatable {
    var weather: String = ""
    var time: String = ""
    var status: String = ""
    var idle: String = ""
    var mood: String = ""
}

// MARK: - 朋友圈（对应 Android data/Models.kt 的 Moment / MomentComment）

// MARK: - 活动（对应 Android data/ActivityStore.kt）

struct ActivityCard: Codable, Equatable, Hashable {
    var main: String
    var cat: String = "rest"
    var period: String = "any"
    var subs: [String] = []
}

struct ActivityEntry: Codable, Equatable, Hashable {
    var t: Int
    var name: String
    var desc: String = ""
    var cat: String = "rest"
    var real: Bool = false
    var endT: Int = 0
}

struct ActivityStat: Equatable {
    var name: String
    var cat: String
    var count: Int
}

struct ActivityStats: Equatable {
    var list: [ActivityStat]
    var total: Int
    var days: Int
}

// MARK: - 待办（对应 Android data/TodoStore.kt）

struct TodoItem: Identifiable, Codable, Equatable {
    var id: Int64
    var text: String
    var notes: String = ""
    var priority: Int = 0
    var contactName: String = ""
    var dateText: String = ""
    var timeText: String = ""
    var deadlineAt: Int64 = 0
    var done: Bool = false
    var createdAt: Int64 = 0
    var completedAt: Int64 = 0
    var completeNote: String = ""
    var failReason: String = ""

    var hasDeadline: Bool { deadlineAt > 0 }

    func isOverdue(now: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) -> Bool {
        !done && deadlineAt > 0 && now > deadlineAt
    }

    var completedOnTime: Bool {
        done && (deadlineAt <= 0 || completedAt <= 0 || completedAt <= deadlineAt)
    }
}

// MARK: - 信件（对应 Android data/LetterStore.kt）

struct LetterWord: Codable, Equatable, Hashable {
    var name: String
    var category: String = "文字"
}

struct LetterAnnotation: Codable, Equatable {
    var paragraph: Int = -1
    var text: String
    var timestamp: Int64 = 0
    var wordIndex: Int = -1
    var wordStart: Int = -1
    var wordEnd: Int = -1
    var wordIndices: [Int] = []
}

struct Letter: Identifiable, Codable, Equatable {
    var id: Int64
    var from: String
    var content: String
    var timestamp: Int64
    var read: Bool = false
    var favorite: Bool = false
    var pinned: Bool = false
    var outgoing: Bool = false
    var replies: [String] = []
    var annotations: [LetterAnnotation] = []
    var words: [LetterWord] = []
}

// MARK: - 人物档案（对应 Android data/PersonaStore.kt）

struct PersonaSummary: Codable, Equatable, Identifiable {
    var id: Int64
    var text: String
    var diaryId: Int64 = 0
    var diaryDate: Int64 = 0
    var sourceText: String = ""
}

struct Persona: Codable, Equatable, Identifiable {
    var id: Int64
    var name: String
    var fields: [String: String] = [:]
    var tags: [String] = []
    var summaries: [PersonaSummary] = []
}

// MARK: - 日记（对应 Android data/DiaryStore.kt 的 DiaryEntry / DiaryComment）

struct DiaryComment: Codable, Equatable, Hashable {
    var author: String
    var text: String
    var date: Int64 = 0
    var id: Int64 = 0
    var likes: Int = 0
    var likedByMe: Bool = false
    var replyTo: String = ""
}

struct DiaryEntry: Identifiable, Codable, Equatable {
    var id: Int64
    var content: String
    var date: Int64
    var category: String = "生活"
    var visibility: String = "private"
    var tags: [String] = []
    var images: [String] = []
    var likes: Int = 0
    var liked: Bool = false
    var favorite: Bool = false
    var comments: [DiaryComment] = []
}

struct MomentComment: Codable, Equatable, Hashable {
    var author: String
    var text: String
    var replyTo: String = ""
    var createdAt: Int64 = 0
}

struct Moment: Identifiable, Codable, Equatable {
    var id: Int64
    var name: String
    var text: String
    var time: String
    var avatar: String
    var likes: Int = 0
    var likedByMe: Bool = false
    var lines: [String] = []
    var comments: [MomentComment] = []
    var images: [String] = []
    var avatarImage: String = ""
    var createdAt: Int64 = 0
    var isContactPost: Bool = false
    var chatCard: Bool = false
    var likeNames: [String] = []
    var isDiary: Bool = false
    var diaryId: Int64 = 0
}

// MARK: - 记账（对应 Android data/LedgerStore.kt）

struct LedgerEntry: Identifiable, Codable, Equatable {
    var id: String
    var type: String = "expense"
    var amount: Double = 0
    var cat: String = "其他"
    var note: String = ""
    var ts: Int64 = 0
    var date: String = ""
    var bookId: String? = nil
}

struct LedgerBook: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var balance: Double = 0
    var includeTotal: Bool = true
    var isContact: Bool = false
    var contactName: String = ""
}

struct LedgerBudget: Codable, Equatable {
    var monthly: Double = 0
    var cats: [String: Double] = [:]
    /// 分类预算的插入顺序（Android 的 LinkedHashMap 顺序）。
    var catOrder: [String] = []

    func orderedCats() -> [(name: String, amount: Double)] {
        var result: [(String, Double)] = []
        for key in catOrder {
            if let value = cats[key] { result.append((key, value)) }
        }
        for key in cats.keys.sorted() where !catOrder.contains(key) {
            result.append((key, cats[key] ?? 0))
        }
        return result
    }
}

struct LedgerSummary: Equatable {
    var expense: Double
    var income: Double
    var balance: Double
    var entries: [LedgerEntry]
}

// MARK: - 商店（对应 Android data/ShopStore.kt）

struct ShopGood: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var price: Double = 0
    var cat: String = "other"
    var emoji: String = ""
    var desc: String = ""
}

struct ShopCartLine: Codable, Equatable, Hashable {
    var goodId: String
    var qty: Int = 1
}

struct ShopGiftItem: Codable, Equatable, Hashable {
    var name: String
    var price: Double = 0
    var qty: Int = 1
}

struct ShopGift: Identifiable, Codable, Equatable {
    var id: String
    var direction: String = "sent"
    var toContact: String = ""
    var fromContact: String = ""
    var items: [ShopGiftItem] = []
    var content: String = ""
    var total: Double = 0
    var note: String = ""
    var pack: String = ""
    var ts: Int64 = 0
}

// MARK: - 占卜（对应 Android data/DivineStore.kt / DivineDeckStore.kt）

struct DivineCard: Codable, Equatable, Hashable {
    var n: String
    var name: String
    var up: String
    var rev: String
    var upT: String
    var revT: String
    var image: String? = nil
    var tarot: Bool = true
}

struct DivineCell: Hashable {
    var row: Int
    var col: Int
}

struct DivineSpread: Identifiable, Equatable {
    var id: String
    var name: String
    var count: Int
    var positions: [String] = []
    var cols: Int = 3
    var cells: [DivineCell] = []
    var crossing: Set<Int> = []
}

struct DivineDrawCard: Equatable, Hashable {
    var card: DivineCard
    var reversed: Bool = false
    var kind: String = ""
}

struct DivineAsk: Codable, Equatable, Identifiable {
    var t: Int64
    var q: String = ""
    var mode: String = ""
    var sup: String = ""
    var text: String = ""
    var isSelf: Bool = false
    var note: String = ""
    var textHistory: [String] = []
    var cards: [String] = []
    var id: Int64 { t }

    enum CodingKeys: String, CodingKey {
        case t, q, mode, sup, text, note, textHistory, cards
        case isSelf = "self"
    }
}

struct DivineRecord: Codable, Equatable, Identifiable {
    var t: Int64
    var mode: String = "塔罗"
    var spread: String = ""
    var positions: [String] = []
    var question: String = ""
    var target: String = ""
    var cards: [String] = []
    var text: String = ""
    var interp: String = ""
    var selfInterp: String = ""
    var asks: [DivineAsk] = []
    var interpHistory: [String] = []
    var id: Int64 { t }
}

struct DivineDeckInfo: Codable, Equatable, Identifiable {
    var id: String
    var name: String
}

// MARK: - 互动（对应 Android data/InteractionStore.kt）

struct Interaction: Identifiable, Codable, Equatable {
    var id: String
    var kind: String = "choice"
    var title: String = ""
    var content: String = ""
    var options: [String] = []
    var startMinute: Int = -1
    var endMinute: Int = -1
    var enabled: Bool = true

    func isInWindow(_ minuteOfDay: Int) -> Bool {
        if !enabled { return false }
        if startMinute < 0 || endMinute < 0 { return true }
        if startMinute <= endMinute {
            return minuteOfDay >= startMinute && minuteOfDay <= endMinute
        }
        return minuteOfDay >= startMinute || minuteOfDay <= endMinute
    }

    var timeWindowLabel: String {
        if startMinute < 0 || endMinute < 0 { return "全天" }
        return "\(formatInteractionMinute(startMinute)) - \(formatInteractionMinute(endMinute))"
    }
}

struct InteractionResponse: Codable, Equatable {
    var interactionId: String
    var contactId: Int64
    var contactName: String
    var kind: String
    var question: String
    var answer: String
    var timestamp: Int64 = 0
}

struct InteractionUsage: Codable, Equatable {
    var contactId: Int64
    var contactName: String
    var interactionId: String
    var title: String
    var content: String
    var kind: String
    var count: Int
    var lastTimestamp: Int64
}

func formatInteractionMinute(_ minute: Int) -> String {
    if minute < 0 { return "--:--" }
    let normalized = ((minute % 1440) + 1440) % 1440
    return String(format: "%02d:%02d", normalized / 60, normalized % 60)
}

func parseInteractionMinute(_ text: String) -> Int? {
    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "：", with: ":")
    if clean.isEmpty { return nil }
    let parts = clean.split(separator: ":", omittingEmptySubsequences: false)
    guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
    guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
    return hour * 60 + minute
}

// MARK: - 潮汐（对应 Android data/TideStore.kt）

struct TidePeriod: Identifiable, Codable, Equatable {
    var id: Int64
    var startDate: String
    var endDate: String = ""
    var note: String = ""
}

struct TideSettings: Codable, Equatable {
    var cycleLength: Int = 28
    var periodLength: Int = 5
}

struct TidePrediction: Equatable {
    var cycleLength: Int
    var periodLength: Int
    var anchorStart: Date?
    var nextPeriodStart: Date?
    var nextPeriodEnd: Date?
    var ovulationDate: Date?
    var fertileStart: Date?
    var fertileEnd: Date?
    var currentPeriodDay: Int?
    var predictedPeriodDay: Int?
    var daysUntilNext: Int?
}
