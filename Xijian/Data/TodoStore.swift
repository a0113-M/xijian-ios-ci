import Foundation
import Combine

/// 待办截止时间的解析与格式化（移植自 Android TodoDeadlines）。
enum TodoDeadlines {
    /// 完整的截止时间文字，如「2027年1月2日 18:00」。
    static func format(_ ts: Int64) -> String {
        if ts <= 0 { return "不限时间" }
        let c = components(ts)
        return "\(c.year)年\(c.month)月\(c.day)日 \(pad(c.hour)):\(pad(c.minute))"
    }

    /// 列表里的简短截止时间：「今天 18:00」「明天 09:00」「1月2日 18:00」。
    static func formatShort(_ ts: Int64, now: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) -> String {
        if ts <= 0 { return "不限时间" }
        let calendar = Calendar.current
        let date = Date(timeIntervalSince1970: Double(ts) / 1000)
        let today = calendar.startOfDay(for: Date(timeIntervalSince1970: Double(now) / 1000))
        let target = calendar.startOfDay(for: date)
        let c = components(ts)
        let hm = "\(pad(c.hour)):\(pad(c.minute))"
        let dayDiff = calendar.dateComponents([.day], from: today, to: target).day ?? 0
        switch dayDiff {
        case 0: return "今天 \(hm)"
        case 1: return "明天 \(hm)"
        case 2: return "后天 \(hm)"
        case -1: return "昨天 \(hm)"
        default:
            if c.year == calendar.component(.year, from: Date()) {
                return "\(c.month)月\(c.day)日 \(hm)"
            }
            return "\(c.year)年\(c.month)月\(c.day)日 \(hm)"
        }
    }

    static func dateText(_ ts: Int64) -> String {
        if ts <= 0 { return "" }
        let c = components(ts)
        return "\(c.year)/\(c.month)/\(c.day)"
    }

    static func timeText(_ ts: Int64) -> String {
        if ts <= 0 { return "" }
        let c = components(ts)
        return "\(pad(c.hour)):\(pad(c.minute))"
    }

    /// 从旧版日期/时间文字换算截止时间戳（没有时间按当天 23:59）。
    static func fromTexts(dateText: String, timeText: String) -> Int64? {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy/M/d"
        let dateClean = dateText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "-", with: "/")
        guard let date = dateFormatter.date(from: dateClean) else { return nil }
        var hour = 23
        var minute = 59
        let timeClean = timeText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !timeClean.isEmpty {
            let timeFormatter = DateFormatter()
            timeFormatter.locale = Locale(identifier: "en_US_POSIX")
            timeFormatter.dateFormat = "H:mm"
            if let time = timeFormatter.date(from: timeClean) {
                let tc = Calendar.current.dateComponents([.hour, .minute], from: time)
                hour = tc.hour ?? 23
                minute = tc.minute ?? 59
            }
        }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        guard let result = Calendar.current.date(from: comps) else { return nil }
        return Int64(result.timeIntervalSince1970 * 1000)
    }

    static func components(_ ts: Int64) -> (year: Int, month: Int, day: Int, hour: Int, minute: Int) {
        let date = Date(timeIntervalSince1970: Double(ts) / 1000)
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return (c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
    }

    private static func pad(_ value: Int) -> String {
        String(format: "%02d", value)
    }
}

/// 待办数据（移植自 Android data/TodoStore.kt）。
@MainActor
final class TodoStore: ObservableObject {
    static let shared = TodoStore()

    @Published private(set) var items: [TodoItem] = []

    private let fileName = "todos.json"
    private var loaded = false

    private init() {}

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            items = DemoData.buildTodos()
            return
        }
        items = LocalJSON.load(fileName, as: [TodoItem].self) ?? []
    }

    func saveAll(_ list: [TodoItem]) {
        loadIfNeeded()
        items = list
        LocalJSON.save(list, to: fileName)
    }
}
