import Foundation
import Combine

/// 待办提醒字卡（移植自 Android data/ReminderCardStore.kt）：
/// 完成卡片 + 通用字卡（按重要等级 0-4）+ 每个联系人独立的提醒字卡 / 完成卡片。
@MainActor
final class ReminderCardStore: ObservableObject {
    static let shared = ReminderCardStore()

    @Published private var saved: [String: [String]] = [:]

    private let fileName = "reminder_cards.json"
    private var loaded = false

    static let priorityLabels = ["无", "低", "中", "高", "紧急"]

    private static let defaultsByPriority: [Int: [String]] = [
        0: [
            "路过轻轻提醒一下，你还有件小事没做哦～",
            "突然想起，你的待办清单里还有一条呢",
            "不着急，但别忘了这件事呀",
            "我来提醒你一下，还有件小事在等你",
            "忙完记得看看这个，别忘啦",
            "偷偷提醒：还有一件事没处理哦"
        ],
        1: [
            "这件小事今天顺手做掉吧～",
            "有空的时候处理一下就好，不急",
            "轻轻戳一下你，还有个小任务哦",
            "别忘了，这件事也在等你",
            "慢慢来，做完记得告诉我",
            "想起来就去做一下吧，很快的"
        ],
        2: [
            "这件待办该提上日程啦",
            "提醒你一下，今天还有这件事要做",
            "该处理这个了，一点点来就好",
            "时间差不多啦，记得把这件事完成",
            "先把这件做完，再安心休息吧",
            "今天也别忘了这件事哦"
        ],
        3: [
            "这件事比较重要，先处理它吧",
            "认真提醒你，这个待办别忘了",
            "这件挺重要的，今天尽量完成哦",
            "先把手头的事放一放，处理这个吧",
            "重要的事优先，别忘了呀",
            "这件事需要你认真对待一下哦"
        ],
        4: [
            "这个真的很急，现在就去做吧！",
            "紧急提醒！先处理这件事",
            "别拖了，这件事现在就要完成",
            "很急很急，先看这个待办",
            "深呼吸，然后马上去做这件事",
            "这件事最优先，现在开始吧"
        ]
    ]

    static let celebrationDefaults: [String] = [
        "完成啦！你真的很棒",
        "又搞定一件，给你鼓掌～",
        "太厉害了，清单又轻了一点",
        "做得好！记得夸夸自己",
        "完成！离轻松一点又近了一步",
        "这件也搞定了，继续保持",
        "漂亮！一件一件来就好",
        "完成啦，辛苦你了",
        "又完成一项，今天很争气哦",
        "搞定！要不要休息一下？",
        "完成得真好，我替你开心",
        "清单减一，快乐加一",
        "好棒，这件的压力可以放下了",
        "完成！今天也在好好生活呢",
        "搞定啦，剩下的慢慢来"
    ]

    private init() {}

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo { return }
        if let file = LocalJSON.load(fileName, as: [String: [String]].self) {
            saved = file
        }
    }

    private func persist() {
        LocalJSON.save(saved, to: fileName)
    }

    static func defaults(_ priority: Int) -> [String] {
        defaultsByPriority[min(max(priority, 0), 4)] ?? defaultsByPriority[0]!
    }

    private func priorityKey(_ priority: Int, _ contactName: String?) -> String {
        let p = min(max(priority, 0), 4)
        let name = contactName ?? ""
        return name.isEmpty ? "p\(p)" : "contact_\(name)_p\(p)"
    }

    private func celebrationKey(_ contactName: String?) -> String {
        let name = contactName ?? ""
        return name.isEmpty ? "celebration" : "contact_\(name)_celebration"
    }

    // MARK: - 通用 / 联系人提醒字卡

    func cards(_ priority: Int, contactName: String? = nil) -> [String] {
        loadIfNeeded()
        let key = priorityKey(priority, contactName)
        let isContact = !(contactName ?? "").isEmpty
        let fallback = isContact ? [] : Self.defaults(priority)
        guard let raw = saved[key] else { return fallback }
        let result = raw.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if result.isEmpty && isContact { return [] }
        return result.isEmpty ? fallback : result
    }

    func add(_ priority: Int, _ text: String, contactName: String? = nil) {
        loadIfNeeded()
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return }
        var list = cards(priority, contactName: contactName)
        if !list.contains(clean) { list.append(clean) }
        saved[priorityKey(priority, contactName)] = list
        persist()
    }

    func remove(_ priority: Int, _ index: Int, contactName: String? = nil) {
        loadIfNeeded()
        var list = cards(priority, contactName: contactName)
        guard list.indices.contains(index) else { return }
        list.remove(at: index)
        saved[priorityKey(priority, contactName)] = list
        persist()
    }

    // MARK: - 完成卡片

    func celebration(contactName: String? = nil) -> [String] {
        loadIfNeeded()
        let key = celebrationKey(contactName)
        let isContact = !(contactName ?? "").isEmpty
        let fallback = isContact ? [] : Self.celebrationDefaults
        guard let raw = saved[key] else { return fallback }
        let result = raw.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if result.isEmpty && isContact { return [] }
        return result.isEmpty ? fallback : result
    }

    func addCelebration(_ text: String, contactName: String? = nil) {
        loadIfNeeded()
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return }
        var list = celebration(contactName: contactName)
        if !list.contains(clean) { list.append(clean) }
        saved[celebrationKey(contactName)] = list
        persist()
    }

    func removeCelebration(_ index: Int, contactName: String? = nil) {
        loadIfNeeded()
        var list = celebration(contactName: contactName)
        guard list.indices.contains(index) else { return }
        list.remove(at: index)
        saved[celebrationKey(contactName)] = list
        persist()
    }

    // MARK: - 随机抽取（优先联系人自己的，回退通用）

    func randomCard(contactName: String?, priority: Int) -> String? {
        if let contactName, !contactName.isEmpty, let card = cards(priority, contactName: contactName).randomElement() {
            return card
        }
        return cards(priority, contactName: nil).randomElement()
    }

    func randomCelebration(_ contactName: String?) -> String? {
        if let contactName, !contactName.isEmpty, let card = celebration(contactName: contactName).randomElement() {
            return card
        }
        return celebration(contactName: nil).randomElement()
    }
}
