import Foundation
import Combine

/// 潮汐（经期记录）的日期工具：统一以「当天 00:00」的 Date 表示 LocalDate。
enum TideDate {
    static func startOfDay(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }

    static func today() -> Date {
        startOfDay(Date())
    }

    static func parse(_ text: String) -> Date? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return nil }
        let parts = clean.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        guard let date = Calendar.current.date(from: comps) else { return nil }
        return startOfDay(date)
    }

    static func format(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func addDays(_ date: Date, _ n: Int) -> Date {
        let base = startOfDay(date)
        if let next = Calendar.current.date(byAdding: .day, value: n, to: base) {
            return startOfDay(next)
        }
        return base
    }

    static func daysBetween(_ a: Date, _ b: Date) -> Int {
        Calendar.current.dateComponents([.day], from: startOfDay(a), to: startOfDay(b)).day ?? 0
    }

    static func monthStart(_ date: Date) -> Date {
        let c = Calendar.current.dateComponents([.year, .month], from: date)
        var comps = DateComponents()
        comps.year = c.year
        comps.month = c.month
        comps.day = 1
        guard let d = Calendar.current.date(from: comps) else { return startOfDay(date) }
        return startOfDay(d)
    }

    static func addMonths(_ monthStartDate: Date, _ n: Int) -> Date {
        let base = monthStart(monthStartDate)
        if let next = Calendar.current.date(byAdding: .month, value: n, to: base) {
            return monthStart(next)
        }
        return base
    }

    static func daysInMonth(_ monthStartDate: Date) -> Int {
        Calendar.current.range(of: .day, in: .month, for: monthStart(monthStartDate))?.count ?? 30
    }

    /// 周一为一周第一天的前置空格数（周一 = 0 … 周日 = 6）。
    static func leadingBlank(_ monthStartDate: Date) -> Int {
        let weekday = Calendar.current.component(.weekday, from: monthStart(monthStartDate))
        return (weekday + 5) % 7
    }

    static func dayInMonth(_ monthStartDate: Date, _ dayNumber: Int) -> Date {
        addDays(monthStartDate, dayNumber - 1)
    }

    static func formatShort(_ date: Date?) -> String {
        guard let date else { return "—" }
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 0)月\(c.day ?? 0)日"
    }

    static func formatFull(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)年\(c.month ?? 0)月\(c.day ?? 0)日"
    }

    static func formatRange(_ start: Date?, _ end: Date?) -> String {
        guard let start, let end else { return "—" }
        if start == end { return formatShort(start) }
        return "\(formatShort(start)) - \(formatShort(end))"
    }
}

/// 经期预测（移植自 Android TidePredictor）。
enum TidePredictor {
    struct ValidPeriod {
        let period: TidePeriod
        let start: Date
        let end: Date?
    }

    static func validPeriods(_ periods: [TidePeriod]) -> [ValidPeriod] {
        var result: [ValidPeriod] = []
        for period in periods {
            guard let start = TideDate.parse(period.startDate) else { continue }
            let end = TideDate.parse(period.endDate)
            if let end, end < start { continue }
            result.append(ValidPeriod(period: period, start: start, end: end))
        }
        return result.sorted { $0.start < $1.start }
    }

    static func predict(periods: [TidePeriod], settings: TideSettings, today: Date = TideDate.today()) -> TidePrediction {
        let todayDate = TideDate.startOfDay(today)
        let valid = validPeriods(periods)
        let cycleLength = min(max(settings.cycleLength, 21), 45)
        let periodLength = min(max(settings.periodLength, 2), 10)

        let latestStart = valid.last?.start
        var nextStart: Date?
        if let start = latestStart {
            var candidate = TideDate.addDays(start, cycleLength)
            while TideDate.addDays(candidate, periodLength - 1) < todayDate {
                candidate = TideDate.addDays(candidate, cycleLength)
            }
            nextStart = candidate
        }
        let nextEnd = nextStart.map { TideDate.addDays($0, periodLength - 1) }
        let ovulation = nextStart.map { TideDate.addDays($0, -14) }
        let fertileStart = ovulation.map { TideDate.addDays($0, -5) }
        let fertileEnd = ovulation.map { TideDate.addDays($0, 1) }

        let currentActual = valid.last { item in
            let end = item.end ?? TideDate.addDays(item.start, periodLength - 1)
            return todayDate >= item.start && todayDate <= end
        }
        let currentPeriodDay = currentActual.map { TideDate.daysBetween($0.start, todayDate) + 1 }
        var predictedPeriodDay: Int?
        if let ns = nextStart, let ne = nextEnd, todayDate >= ns, todayDate <= ne {
            predictedPeriodDay = TideDate.daysBetween(ns, todayDate) + 1
        }
        let daysUntilNext = nextStart.map { TideDate.daysBetween(todayDate, $0) }

        return TidePrediction(
            cycleLength: cycleLength,
            periodLength: periodLength,
            anchorStart: latestStart,
            nextPeriodStart: nextStart,
            nextPeriodEnd: nextEnd,
            ovulationDate: ovulation,
            fertileStart: fertileStart,
            fertileEnd: fertileEnd,
            currentPeriodDay: currentPeriodDay,
            predictedPeriodDay: predictedPeriodDay,
            daysUntilNext: daysUntilNext
        )
    }

    static func hasEnoughForAutoAdjust(periods: [TidePeriod], today: Date = TideDate.today()) -> Bool {
        let todayDate = TideDate.startOfDay(today)
        let valid = validPeriods(periods)
        let cycles = valid.filter { item in
            item.end != nil || item.start <= todayDate
        }.count
        var samples: [Int] = []
        if valid.count >= 2 {
            for index in 0..<(valid.count - 1) {
                let diff = TideDate.daysBetween(valid[index].start, valid[index + 1].start)
                if (15...60).contains(diff) { samples.append(diff) }
            }
        }
        return cycles >= 3 && samples.count >= 2
    }

    static func autoAdjustedSettings(periods: [TidePeriod], current: TideSettings, today: Date = TideDate.today()) -> TideSettings? {
        if !hasEnoughForAutoAdjust(periods: periods, today: today) { return nil }
        let valid = validPeriods(periods)
        var cycleSamples: [Int] = []
        if valid.count >= 2 {
            for index in 0..<(valid.count - 1) {
                let diff = TideDate.daysBetween(valid[index].start, valid[index + 1].start)
                if (15...60).contains(diff) { cycleSamples.append(diff) }
            }
        }
        cycleSamples = Array(cycleSamples.suffix(6))
        var periodSamples: [Int] = []
        for item in valid {
            guard let end = item.end else { continue }
            let len = TideDate.daysBetween(item.start, end) + 1
            if (1...12).contains(len) { periodSamples.append(len) }
        }
        periodSamples = Array(periodSamples.suffix(6))
        if cycleSamples.isEmpty || periodSamples.isEmpty { return nil }
        let cycleAvg = Double(cycleSamples.reduce(0, +)) / Double(cycleSamples.count)
        let periodAvg = Double(periodSamples.reduce(0, +)) / Double(periodSamples.count)
        let cycle = min(max(Int(cycleAvg.rounded()), 21), 45)
        let periodLen = min(max(Int(periodAvg.rounded()), 2), 10)
        return TideSettings(cycleLength: cycle, periodLength: periodLen)
    }
}

/// 潮汐数据（移植自 Android data/TideStore.kt）：经期记录 / 周期设置 / 每天备注。
@MainActor
final class TideStore: ObservableObject {
    static let shared = TideStore()

    @Published private(set) var periods: [TidePeriod] = []
    @Published private(set) var settings: TideSettings = TideSettings()
    @Published private(set) var dayNotes: [String: String] = [:]

    private var loaded = false
    private var calibratedSignature: String = ""

    private struct TideFile: Codable {
        var periods: [TidePeriod] = []
        var settings: TideSettings = TideSettings()
        var dayNotes: [String: String] = [:]
        var calibratedSignature: String = ""
    }

    private init() {}

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            periods = DemoData.buildTidePeriods()
            dayNotes = DemoData.buildTideNotes()
            settings = TideSettings()
            return
        }
        if let saved = LocalJSON.load("tide.json", as: TideFile.self) {
            periods = saved.periods
            settings = TideSettings(
                cycleLength: min(max(saved.settings.cycleLength, 21), 45),
                periodLength: min(max(saved.settings.periodLength, 2), 10)
            )
            dayNotes = saved.dayNotes.filter { !$0.key.isEmpty && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            calibratedSignature = saved.calibratedSignature
        }
    }

    private func persist() {
        guard !AppEnvironment.isDemo else { return }
        LocalJSON.save(
            TideFile(periods: periods, settings: settings, dayNotes: dayNotes, calibratedSignature: calibratedSignature),
            to: "tide.json"
        )
    }

    func savePeriods(_ list: [TidePeriod]) {
        loadIfNeeded()
        periods = list
        persist()
    }

    func saveSettings(_ value: TideSettings) {
        loadIfNeeded()
        settings = TideSettings(
            cycleLength: min(max(value.cycleLength, 21), 45),
            periodLength: min(max(value.periodLength, 2), 10)
        )
        persist()
    }

    func calibrateIfNeeded(_ list: [TidePeriod]? = nil) -> TideSettings {
        loadIfNeeded()
        let input = list ?? periods
        let signature = input
            .sorted { a, b in
                if a.startDate != b.startDate { return a.startDate < b.startDate }
                if a.endDate != b.endDate { return a.endDate < b.endDate }
                return a.id < b.id
            }
            .map { "\($0.id):\($0.startDate):\($0.endDate)" }
            .joined(separator: "|")
        if calibratedSignature == signature { return settings }
        guard let adjusted = TidePredictor.autoAdjustedSettings(periods: input, current: settings) else {
            return settings
        }
        if adjusted != settings {
            settings = adjusted
        }
        calibratedSignature = signature
        persist()
        return adjusted
    }

    func setDayNote(_ date: String, _ note: String) {
        loadIfNeeded()
        let clean = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty {
            dayNotes.removeValue(forKey: date)
        } else {
            dayNotes[date] = String(clean.prefix(120))
        }
        persist()
    }
}
