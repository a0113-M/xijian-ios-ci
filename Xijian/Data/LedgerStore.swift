import Foundation
import Combine

/// 预算计算（对应 Android LedgerScreen.kt 的 BudgetComputation）。
struct BudgetComputation: Equatable {
    var monthly: Double
    var spent: Double
    var rest: Double
    var dayAvg: Double
    var todayDynamic: Double
    var todaySpent: Double
    var todayAvailable: Double
    var todayOver: Bool
    var todayOverAmount: Double
    var days: Int
    var has: Bool
    var isCurrentMonth: Bool
    var calBudgets: [Int: Double]
}

/// 记账用到的日期 / 金额 / 预算计算（移植自 Android LedgerScreen.kt 文件底部工具函数）。
enum LedgerCalc {
    static func round2(_ value: Double) -> Double {
        (value * 100.0).rounded() / 100.0
    }

    static func formatMoney(_ value: Double) -> String {
        String(format: "%.2f", round2(value))
    }

    static func todayString() -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func dateString(year: Int, month: Int, day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func formatDateCN(_ date: String) -> String {
        guard let p = parseDateParts(date) else { return date }
        return "\(p.year)年\(p.month)月\(p.day)日"
    }

    static func parseDateParts(_ date: String) -> (year: Int, month: Int, day: Int)? {
        let parts = date.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        return (y, m, d)
    }

    /// 把 yyyy-MM-dd 解析成当天 00:00 的 Date（对应 Android parseDate）。
    static func parseDate(_ date: String) -> Date? {
        guard let p = parseDateParts(date) else { return nil }
        var comps = DateComponents()
        comps.year = p.year
        comps.month = p.month
        comps.day = p.day
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        return Calendar.current.date(from: comps)
    }

    static func daysInMonth(_ year: Int, _ month: Int) -> Int {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        guard let date = Calendar.current.date(from: comps),
              let range = Calendar.current.range(of: .day, in: .month, for: date) else { return 30 }
        return range.count
    }

    /// 当月 1 号是星期几（1 = 周日，与 Android Calendar.DAY_OF_WEEK 一致）。
    static func firstWeekdayOfMonth(year: Int, month: Int) -> Int {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        guard let date = Calendar.current.date(from: comps) else { return 1 }
        return Calendar.current.component(.weekday, from: date)
    }

    static func computeBudget(year: Int, month: Int, entries: [LedgerEntry], budget: LedgerBudget) -> BudgetComputation {
        let days = daysInMonth(year, month)
        let now = Date()
        let cal = Calendar.current
        let isCurrent = cal.component(.year, from: now) == year && cal.component(.month, from: now) == month
        let todayDate = isCurrent ? cal.component(.day, from: now) : days
        var spent = 0.0
        var spentByDay: [Int: Double] = [:]
        for entry in entries where entry.type != "income" {
            guard let p = parseDateParts(entry.date) else { continue }
            spent += entry.amount
            spentByDay[p.day, default: 0] += entry.amount
        }
        spent = round2(spent)
        let monthly = budget.monthly
        let rest = round2(monthly - spent)
        let dayAvg = monthly > 0 ? monthly / Double(days) : 0.0
        var calBudgets: [Int: Double] = [:]
        if monthly > 0 && isCurrent {
            var before = 0.0
            for day in 1...days {
                let left = days - day + 1
                let dynamic = left > 0 ? (monthly - before) / Double(left) : 0.0
                calBudgets[day] = max(0.0, dynamic)
                before += spentByDay[day] ?? 0.0
            }
        } else {
            for day in 1...days { calBudgets[day] = dayAvg }
        }
        let todaySpent = isCurrent ? round2(spentByDay[todayDate] ?? 0.0) : 0.0
        let todayDynamic = monthly > 0 ? (calBudgets[todayDate] ?? dayAvg) : 0.0
        let todayOver = isCurrent && monthly > 0 && todaySpent > todayDynamic
        let todayAvailable = max(0.0, todayDynamic - todaySpent)
        let todayOverAmount = max(0.0, todaySpent - todayDynamic)
        return BudgetComputation(
            monthly: monthly,
            spent: spent,
            rest: rest,
            dayAvg: dayAvg,
            todayDynamic: todayDynamic,
            todaySpent: todaySpent,
            todayAvailable: todayAvailable,
            todayOver: todayOver,
            todayOverAmount: todayOverAmount,
            days: days,
            has: monthly > 0,
            isCurrentMonth: isCurrent,
            calBudgets: calBudgets
        )
    }

    static func weekStart() -> Date {
        let cal = Calendar.current
        let now = Date()
        let dow = (cal.component(.weekday, from: now) + 5) % 7
        let startOfDay = cal.startOfDay(for: now)
        return cal.date(byAdding: .day, value: -dow, to: startOfDay) ?? startOfDay
    }

    static func weekEnd() -> Date {
        let cal = Calendar.current
        let start = weekStart()
        let day6 = cal.date(byAdding: .day, value: 6, to: start) ?? start
        var comps = cal.dateComponents([.year, .month, .day], from: day6)
        comps.hour = 23
        comps.minute = 59
        comps.second = 59
        return cal.date(from: comps) ?? day6
    }

    static func weekRangeLabel() -> String {
        let cal = Calendar.current
        let s = cal.dateComponents([.month, .day], from: weekStart())
        let e = cal.dateComponents([.month, .day], from: weekEnd())
        return "本周 · \(s.month ?? 0).\(s.day ?? 0) - \(e.month ?? 0).\(e.day ?? 0)"
    }

    static func monthRange(year: Int, month: Int) -> (start: Date, end: Date) {
        let cal = Calendar.current
        var startComps = DateComponents()
        startComps.year = year
        startComps.month = month
        startComps.day = 1
        startComps.hour = 0
        startComps.minute = 0
        startComps.second = 0
        var endComps = DateComponents()
        endComps.year = year
        endComps.month = month
        endComps.day = daysInMonth(year, month)
        endComps.hour = 23
        endComps.minute = 59
        endComps.second = 59
        let start = cal.date(from: startComps) ?? Date()
        let end = cal.date(from: endComps) ?? start
        return (start, end)
    }

    static func expenseData(entries: [LedgerEntry], start: Date, end: Date) -> [String: Double] {
        var result: [String: Double] = [:]
        for entry in entries where entry.type != "income" {
            guard let date = parseDate(entry.date) else { continue }
            if date >= start && date <= end {
                let cat = entry.cat.isEmpty ? "其他" : entry.cat
                result[cat, default: 0] += entry.amount
            }
        }
        return result.mapValues { round2($0) }
    }
}

/// 记账数据（移植自 Android data/LedgerStore.kt）。
@MainActor
final class LedgerStore: ObservableObject {
    static let shared = LedgerStore()

    @Published private(set) var entries: [LedgerEntry] = []
    @Published private(set) var books: [LedgerBook] = []
    @Published private(set) var budget: LedgerBudget = LedgerBudget()

    private var loaded = false

    private struct FileData: Codable {
        var entries: [LedgerEntry] = []
        var books: [LedgerBook]? = nil
        var budget: LedgerBudget? = nil
    }

    private init() {}

    // MARK: - 读写

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            let seed = DemoData.buildLedger()
            books = seed.books
            budget = seed.budget
            entries = []
            var ordered: [LedgerEntry] = []
            for entry in seed.entries {
                if !seed.books.contains(where: { $0.id == entry.bookId }) {
                    var copy = entry
                    copy.bookId = nil
                    ordered.append(copy)
                } else {
                    ordered.append(entry)
                }
            }
            ordered.sort { $0.ts > $1.ts }
            entries = ordered
            for entry in ordered { applyBookDelta(entry.bookId, delta: deltaOf(entry)) }
            return
        }
        if let saved = LocalJSON.load("ledger.json", as: FileData.self) {
            entries = saved.entries
            if let savedBooks = saved.books {
                books = savedBooks
            } else {
                books = LedgerStore.defaultBooks()
                persist()
            }
            if let savedBudget = saved.budget { budget = savedBudget }
        } else {
            books = LedgerStore.defaultBooks()
            persist()
        }
    }

    private func persist() {
        guard !AppEnvironment.isDemo else { return }
        LocalJSON.save(FileData(entries: entries, books: books, budget: budget), to: "ledger.json")
    }

    // MARK: - 账目

    private func deltaOf(_ entry: LedgerEntry) -> Double {
        entry.type == "income" ? entry.amount : -entry.amount
    }

    private func applyBookDelta(_ bookId: String?, delta: Double) {
        guard let bookId, !bookId.isEmpty, delta != 0 else { return }
        guard let index = books.firstIndex(where: { $0.id == bookId }) else { return }
        var list = books
        list[index].balance = LedgerCalc.round2(list[index].balance + delta)
        books = list
    }

    func addEntry(_ entry: LedgerEntry) {
        loadIfNeeded()
        entries.insert(entry, at: 0)
        applyBookDelta(entry.bookId, delta: deltaOf(entry))
        persist()
    }

    func updateEntry(_ updated: LedgerEntry) {
        loadIfNeeded()
        guard let index = entries.firstIndex(where: { $0.id == updated.id }) else { return }
        let old = entries[index]
        applyBookDelta(old.bookId, delta: -deltaOf(old))
        entries[index] = updated
        applyBookDelta(updated.bookId, delta: deltaOf(updated))
        persist()
    }

    func deleteEntry(_ id: String) {
        loadIfNeeded()
        guard let old = entries.first(where: { $0.id == id }) else { return }
        applyBookDelta(old.bookId, delta: -deltaOf(old))
        entries.removeAll { $0.id == id }
        persist()
    }

    // MARK: - 账本

    func saveBooks(_ list: [LedgerBook]) {
        loadIfNeeded()
        books = list
        persist()
    }

    func bookTotal() -> Double {
        loadIfNeeded()
        return books.filter { $0.includeTotal }.reduce(0.0) { $0 + $1.balance }
    }

    // MARK: - 预算

    func saveBudget(_ value: LedgerBudget) {
        loadIfNeeded()
        budget = value
        persist()
    }

    // MARK: - 月度汇总

    func entriesForMonth(year: Int, month: Int) -> [LedgerEntry] {
        loadIfNeeded()
        return entries.filter { entry in
            guard let p = LedgerCalc.parseDateParts(entry.date) else { return false }
            return p.year == year && p.month == month
        }
    }

    func summaryForMonth(year: Int, month: Int) -> LedgerSummary {
        let list = entriesForMonth(year: year, month: month)
        let expense = list.filter { $0.type != "income" }.reduce(0.0) { $0 + $1.amount }
        let income = list.filter { $0.type == "income" }.reduce(0.0) { $0 + $1.amount }
        return LedgerSummary(
            expense: LedgerCalc.round2(expense),
            income: LedgerCalc.round2(income),
            balance: LedgerCalc.round2(income - expense),
            entries: list
        )
    }

    // MARK: - 工具

    static func round2(_ value: Double) -> Double { LedgerCalc.round2(value) }

    static func defaultBooks() -> [LedgerBook] {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        return ["微信", "支付宝", "银行卡", "零钱通", "余额宝"].enumerated().map { index, name in
            LedgerBook(id: "bk_\(now)_\(index)", name: name, balance: 0.0, includeTotal: true)
        }
    }

    static func newId() -> String {
        "lg_\(Int64(Date().timeIntervalSince1970 * 1000))_\(Int.random(in: 100000...999999))"
    }
}
