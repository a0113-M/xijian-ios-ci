import Foundation

/// 活动字卡库 + 每日活动时间轴（移植自 Android 版 data/ActivityStore.kt）。
/// 今天的活动时间轴实时生成（上一件事结束后从结束那一刻接着生成下一件），过去的日子用固定时间表 + 概率记录。
final class ActivityStore {
    static let shared = ActivityStore()

    private struct ActFile: Codable {
        var lib: [ActivityCard]? = nil
        var days: [String: [String: [ActivityEntry]]] = [:]
        var defaultLibV1: Bool = false
    }

    private var loaded = false
    private var storedLib: [ActivityCard]? = nil
    private var storedDays: [String: [String: [ActivityEntry]]] = [:]
    private var migratedDefaultLib = false

    private init() {}

    // MARK: - 读写

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo { return }
        if let saved = LocalJSON.load("activity.json", as: ActFile.self) {
            storedLib = saved.lib
            storedDays = saved.days
            migratedDefaultLib = saved.defaultLibV1
        }
    }

    private func persist() {
        guard !AppEnvironment.isDemo else { return }
        LocalJSON.save(
            ActFile(lib: storedLib, days: storedDays, defaultLibV1: migratedDefaultLib),
            to: "activity.json"
        )
    }

    private func ensureDefaultLibrary() {
        loadIfNeeded()
        if migratedDefaultLib { return }
        if storedLib == nil || (storedLib?.isEmpty ?? true) {
            storedLib = activityDefaultCards
        }
        migratedDefaultLib = true
        persist()
    }

    // MARK: - 字卡库管理

    func cardLib() -> [ActivityCard] {
        ensureDefaultLibrary()
        return storedLib ?? []
    }

    func saveLib(_ cards: [ActivityCard]) {
        ensureDefaultLibrary()
        storedLib = cards
        persist()
    }

    func deleteCards(_ indices: Set<Int>) {
        if indices.isEmpty { return }
        let remaining = cardLib().enumerated().filter { !indices.contains($0.offset) }.map { $0.element }
        saveLib(remaining)
    }

    func addCard(_ card: ActivityCard) {
        saveLib(cardLib() + [card])
    }

    func updateCard(_ index: Int, _ card: ActivityCard) {
        var list = cardLib()
        guard list.indices.contains(index) else { return }
        list[index] = card
        saveLib(list)
    }

    func deleteCard(_ index: Int) {
        var list = cardLib()
        guard list.indices.contains(index) else { return }
        list.remove(at: index)
        saveLib(list)
    }

    func addSub(_ index: Int, _ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var list = cardLib()
        guard list.indices.contains(index) else { return }
        list[index].subs.append(clean)
        saveLib(list)
    }

    func removeSub(_ index: Int, subIndex: Int) {
        var list = cardLib()
        guard list.indices.contains(index), list[index].subs.indices.contains(subIndex) else { return }
        list[index].subs.remove(at: subIndex)
        saveLib(list)
    }

    // MARK: - 每日时间轴

    func dayList(_ dateStr: String, _ contactId: String) -> [ActivityEntry] {
        if dateStr == Self.todayString() {
            return todayLiveList(dateStr, contactId)
        }
        loadIfNeeded()
        if let existing = storedDays[dateStr]?[contactId] {
            return existing
        }
        let generated = generateDay(dateStr, contactId)
        storedDays[dateStr, default: [:]][contactId] = generated
        writeDays()
        return generated
    }

    private func saveLiveEntries(_ dateStr: String, _ contactId: String, _ entries: [ActivityEntry]) {
        storedDays[dateStr, default: [:]][contactId] = entries
        writeDays()
    }

    private func writeDays() {
        let keys = storedDays.keys.sorted()
        if keys.count > 35 {
            keys.prefix(keys.count - 35).forEach { storedDays.removeValue(forKey: $0) }
        }
        persist()
    }

    private func periodOfMinute(_ minute: Int) -> String {
        switch minute {
        case 370..<540: return "morning"
        case 540..<720: return "forenoon"
        case 720..<840: return "noon"
        case 840..<1090: return "afternoon"
        case 1090..<1210: return "evening"
        case 1210..<1390: return "night"
        default: return "late"
        }
    }

    private func pickPeriodCard(_ lib: [ActivityCard], period: String, rng: inout Rng, lastMain: String) -> ActivityCard? {
        let pool = lib.filter { $0.period == period || $0.period == "any" }
        if pool.isEmpty { return nil }
        var candidates = pool.filter { $0.main != lastMain }
        if candidates.isEmpty { candidates = pool }
        let index = min(Int(rng.next() * Double(candidates.count)), candidates.count - 1)
        return candidates[index]
    }

    private func pickCardSub(_ card: ActivityCard, rng: inout Rng) -> String {
        if card.subs.isEmpty { return "" }
        let index = min(Int(rng.next() * Double(card.subs.count)), card.subs.count - 1)
        return card.subs[index]
    }

    private func liveDuration(_ card: ActivityCard, rng: inout Rng) -> Int {
        switch card.cat {
        case "care": return 8 + Int(rng.next() * 12)
        case "sleep": return 60 + Int(rng.next() * 90)
        default: return 18 + Int(rng.next() * 40)
        }
    }

    private func todayLiveList(_ dateStr: String, _ contactId: String) -> [ActivityEntry] {
        loadIfNeeded()
        let nowMinute = Self.currentMinute()
        let parsed = storedDays[dateStr]?[contactId] ?? []
        let lib = cardLib()
        var entries: [ActivityEntry] = []
        let isLiveFormat = !parsed.isEmpty && parsed.allSatisfy { $0.endT > 0 }
        if isLiveFormat { entries = parsed }
        var changed = !parsed.isEmpty && !isLiveFormat
        if lib.isEmpty {
            if changed { saveLiveEntries(dateStr, contactId, entries) }
            return entries
        }
        if entries.isEmpty {
            var rng = Rng(seed: fnvHash("\(dateStr)|\(contactId)|live|start"))
            let ago = 4 + Int(rng.next() * 22)
            let start = max(nowMinute - ago, 0)
            let useCare = rng.next() < 0.15 && entries.last?.cat != "care"
            if useCare {
                let care = Self.careEntries[min(Int(rng.next() * Double(Self.careEntries.count)), Self.careEntries.count - 1)]
                let dur = 8 + Int(rng.next() * 12)
                entries.append(ActivityEntry(t: start, name: care.name, desc: care.desc, cat: care.cat, endT: start + dur))
            } else if let card = pickPeriodCard(lib, period: periodOfMinute(nowMinute), rng: &rng, lastMain: "") {
                let dur = liveDuration(card, rng: &rng)
                entries.append(ActivityEntry(
                    t: start,
                    name: card.main,
                    desc: pickCardSub(card, rng: &rng),
                    cat: card.cat,
                    endT: start + dur
                ))
            }
            if !entries.isEmpty { changed = true }
        }
        // 上一件事结束后，以结束时间为起点接着生成下一件事，直到接上当前时间
        var guardCount = 0
        while !entries.isEmpty && guardCount < 60 {
            let last = entries[entries.count - 1]
            let nextStart = last.endT
            if nextStart <= 0 || nextStart > nowMinute { break }
            var rng = Rng(seed: fnvHash("\(dateStr)|\(contactId)|live|\(nextStart)"))
            let useCare = rng.next() < 0.18 && last.cat != "care"
            if useCare {
                let care = Self.careEntries[min(Int(rng.next() * Double(Self.careEntries.count)), Self.careEntries.count - 1)]
                let dur = 8 + Int(rng.next() * 12)
                entries.append(ActivityEntry(t: nextStart, name: care.name, desc: care.desc, cat: care.cat, endT: nextStart + dur))
            } else {
                guard let card = pickPeriodCard(lib, period: periodOfMinute(nextStart % 1440), rng: &rng, lastMain: last.name) else { break }
                let dur = liveDuration(card, rng: &rng)
                entries.append(ActivityEntry(
                    t: nextStart,
                    name: card.main,
                    desc: pickCardSub(card, rng: &rng),
                    cat: card.cat,
                    endT: nextStart + dur
                ))
            }
            changed = true
            guardCount += 1
        }
        if changed { saveLiveEntries(dateStr, contactId, entries) }
        return entries
    }

    private func generateDay(_ dateStr: String, _ contactId: String) -> [ActivityEntry] {
        var rng = Rng(seed: fnvHash(dateStr + "|" + contactId))
        let lib = cardLib()
        if lib.isEmpty { return [] }
        var usedMains: [String] = []

        func pickCard(_ period: String) -> ActivityCard? {
            let pool = lib.filter { $0.period == period || $0.period == "any" }
            if pool.isEmpty { return nil }
            var available = pool.filter { !usedMains.contains($0.main) }
            if available.isEmpty { available = pool }
            let index = min(Int(rng.next() * Double(available.count)), available.count - 1)
            let card = available[index]
            usedMains.append(card.main)
            return card
        }
        func tt(_ minValue: Int, _ maxValue: Int) -> Int {
            minValue + Int(rng.next() * Double(maxValue - minValue))
        }
        var list: [ActivityEntry] = []
        func push(_ period: String, _ minValue: Int, _ maxValue: Int) {
            guard let card = pickCard(period) else { return }
            let sub: String
            if !card.subs.isEmpty {
                sub = card.subs[min(Int(rng.next() * Double(card.subs.count)), card.subs.count - 1)]
            } else {
                sub = ""
            }
            list.append(ActivityEntry(t: tt(minValue, maxValue), name: card.main, desc: sub, cat: card.cat))
        }
        push("morning", 370, 465)
        push("morning", 475, 535)
        push("forenoon", 545, 690)
        push("noon", 725, 815)
        push("afternoon", 850, 1045)
        push("evening", 1090, 1180)
        push("night", 1210, 1350)
        push("late", 1390, 1430)
        if rng.next() < 0.45 {
            let care = Self.careEntries[min(Int(rng.next() * Double(Self.careEntries.count)), Self.careEntries.count - 1)]
            list.append(ActivityEntry(t: tt(600, 1330), name: care.name, desc: care.desc, cat: care.cat))
        }
        return list.sorted { $0.t < $1.t }
    }

    // MARK: - 统计

    func isRecorded(_ dateStr: String, _ contactId: String, _ minute: Int) -> Bool {
        let value = Int64(fnvHash("\(dateStr)|\(contactId)|rec|\(minute)")) & 0xFFFFFFFF
        return value % 100 < 88
    }

    func stats(days: Int, contactId: String) -> ActivityStats {
        let nowMinute = Self.currentMinute()
        var counts: [String: (name: String, cat: String, count: Int)] = [:]
        var total = 0
        var dayCount = 0
        let calendar = Calendar.current
        for i in 0..<days {
            let date = calendar.date(byAdding: .day, value: -i, to: Date()) ?? Date()
            let ds = Self.formatDate(date)
            let list = dayList(ds, contactId)
            var hit = false
            for entry in list {
                if i == 0 && entry.t > nowMinute { continue }
                if i > 0 && !isRecorded(ds, contactId, entry.t) { continue }
                hit = true
                let old = counts[entry.name]?.count ?? 0
                counts[entry.name] = (entry.name, entry.cat, old + 1)
                total += 1
            }
            if hit { dayCount += 1 }
        }
        let stats = counts.values
            .map { ActivityStat(name: $0.name, cat: $0.cat, count: $0.count) }
            .sorted { $0.count > $1.count }
        return ActivityStats(list: stats, total: total, days: dayCount)
    }

    // MARK: - 工具

    static func formatDate(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func todayString() -> String {
        formatDate(Date())
    }

    static func currentMinute() -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// FNV-1a 32 位哈希（对应 Android ActivityStore 的 hash()）。
    private func fnvHash(_ str: String) -> Int32 {
        var h: Int32 = -2128831035
        for unit in str.utf16 {
            h ^= Int32(unit)
            h = h &* 16777619
        }
        return h
    }

    private struct Rng {
        var state: Int32

        init(seed: Int32) {
            state = seed
        }

        mutating func next() -> Double {
            state = state &+ Int32(bitPattern: 0x6D2B79F5)
            var t = state ^ Int32(bitPattern: UInt32(bitPattern: state) >> 15)
            t = t &* (1 | state)
            t = t &+ ((t ^ Int32(bitPattern: UInt32(bitPattern: t) >> 7)) &* (61 | t))
            let result = UInt32(bitPattern: t ^ Int32(bitPattern: UInt32(bitPattern: t) >> 14))
            return Double(result) / 4294967296.0
        }
    }

    private static let careEntries: [ActivityEntry] = [
        ActivityEntry(t: 0, name: "想起你了", desc: "突然想起你，翻了翻你们的聊天记录", cat: "care"),
        ActivityEntry(t: 0, name: "想你了", desc: "看到有趣的东西，第一个想到你", cat: "care"),
        ActivityEntry(t: 0, name: "给你写信中", desc: "正在给你写信，写写又删删", cat: "care"),
        ActivityEntry(t: 0, name: "翻你们的朋友圈", desc: "翻到你们的合照，嘴角上扬", cat: "care"),
        ActivityEntry(t: 0, name: "偷偷看你", desc: "点开你的头像，看了好一会儿又退出来", cat: "care"),
        ActivityEntry(t: 0, name: "想见你", desc: "路过你们常去的地方，放慢了脚步", cat: "care"),
        ActivityEntry(t: 0, name: "等你的消息", desc: "手机亮了一下，第一反应以为是你", cat: "care"),
        ActivityEntry(t: 0, name: "记下想和你说的话", desc: "在备忘录里写了一句，想见面时告诉你", cat: "care"),
        ActivityEntry(t: 0, name: "看你的动态", desc: "把你的朋友圈从头翻到尾，又悄悄点了个赞", cat: "care"),
        ActivityEntry(t: 0, name: "听你喜欢的歌", desc: "随机播到你喜欢的那首，停下来听完", cat: "care")
    ]
}
