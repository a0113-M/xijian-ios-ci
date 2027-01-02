import SwiftUI

// MARK: - 潮汐（移植自 Android ui/screens/TideScreen.kt + data/TideStore.kt）

private let tideRose = Color(hex: 0xE06C8A)
private let tideRoseDeep = Color(hex: 0xB34A68)
private let tideRoseSoft = Color(hex: 0xFFE5EC)
private let tideBlue = Color(hex: 0x5B8FD9)
private let tideBlueSoft = Color(hex: 0xE4EEFC)
private let tideMint = Color(hex: 0x4FAE92)
private let tideMintSoft = Color(hex: 0xE0F3EC)
private let tidePinkLight = Color(hex: 0xF6A8BE)

private enum TideMarkAction {
    case markStart, markEnd, cancel
}

private struct TideRange {
    let start: Date
    let end: Date

    func contains(_ date: Date) -> Bool {
        date >= start && date <= end
    }
}

private struct TideCycleForecast {
    let periodStart: Date
    let periodEnd: Date
    let ovulation: Date
    let ovulationStart: Date
    let ovulationEnd: Date
}

private struct TideOvulationForecast {
    let ovulation: Date
    let start: Date
    let end: Date
}

struct TideScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = TideStore.shared
    let onBack: () -> Void

    @State private var loaded = false
    @State private var appliedDemo = false
    @State private var month: Date = TideDate.monthStart(TideDate.today())
    @State private var selectedDate: Date? = TideDate.today()
    @State private var noteDate: Date?
    @State private var toastText: String?

    private var periods: [TidePeriod] { store.periods }
    private var settings: TideSettings { store.settings }
    private var dayNotes: [String: String] { store.dayNotes }

    private var prediction: TidePrediction {
        TidePredictor.predict(periods: periods, settings: settings, today: TideDate.today())
    }

    private var selectedDay: Date {
        selectedDate ?? TideDate.today()
    }

    private var startRecord: TidePeriod? {
        let iso = TideDate.format(selectedDay)
        return periods.first { TideDate.parse($0.startDate) != nil && $0.startDate == iso }
    }

    private var containingPeriod: TidePeriod? {
        let day = selectedDay
        let matched = periods.filter { period -> Bool in
            guard let start = TideDate.parse(period.startDate) else { return false }
            let end = TideDate.parse(period.endDate)
            return day > start && (end == nil || day <= end!)
        }
        return matched.max { $0.startDate < $1.startDate }
    }

    private var futureSelected: Bool {
        selectedDay > TideDate.today()
    }

    private var markAction: TideMarkAction? {
        if futureSelected { return nil }
        if startRecord != nil { return .cancel }
        if containingPeriod != nil { return .markEnd }
        return .markStart
    }

    private var markButtonText: String {
        switch markAction {
        case .markStart: return "标记开始"
        case .markEnd: return "标记结束"
        case .cancel: return "取消标记"
        case nil: return "未来日期不可标记经期"
        }
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(spacing: 0) {
                        TideSummaryCardView(prediction: prediction, hasRecords: !periods.isEmpty)
                        Spacer().frame(height: 12)
                        TideSettingsCardView(
                            settings: settings,
                            effectiveCycle: prediction.cycleLength,
                            effectivePeriod: prediction.periodLength,
                            recordsEnough: TidePredictor.hasEnoughForAutoAdjust(periods: periods),
                            autoCalibrated: TidePredictor.hasEnoughForAutoAdjust(periods: periods)
                                && TidePredictor.autoAdjustedSettings(periods: periods, current: settings) == settings,
                            onChange: { store.saveSettings($0) }
                        )
                        Spacer().frame(height: 12)
                        TideCalendarCardView(
                            month: month,
                            today: TideDate.today(),
                            periods: periods,
                            prediction: prediction,
                            dayNotes: dayNotes,
                            selectedDate: selectedDate,
                            onPrevMonth: { month = TideDate.addMonths(month, -1) },
                            onNextMonth: { month = TideDate.addMonths(month, 1) },
                            onToday: { month = TideDate.monthStart(TideDate.today()) },
                            onDayClick: { date in selectedDate = date },
                            onDayLongClick: { date in
                                selectedDate = date
                                noteDate = date
                            }
                        )
                        Spacer().frame(height: 8)
                        TideSelectedDayNoteCard(
                            date: selectedDate,
                            note: selectedDate.flatMap { dayNotes[TideDate.format($0)] } ?? ""
                        )
                        Spacer().frame(height: 14)
                        TideRecordsSectionView(periods: periods, periodLength: prediction.periodLength)
                        Spacer().frame(height: 10)
                        Text("经期预测仅供参考，实际周期会因作息、压力与身体状况变化。")
                            .font(.system(size: 9.5))
                            .foregroundStyle(theme.palette.muted)
                            .lineSpacing(4.5)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                        Spacer().frame(height: 18)
                    }
                    .padding(.horizontal, 14)
                }
                .scrollIndicators(.hidden)
                markButton
            }

            if let noteDate {
                CardDialogContainer(onDismiss: { self.noteDate = nil }) {
                    TideDayNoteCard(
                        date: noteDate,
                        initialNote: dayNotes[TideDate.format(noteDate)] ?? "",
                        onDismiss: { self.noteDate = nil },
                        onSave: { text in
                            store.setDayNote(TideDate.format(noteDate), text)
                            self.noteDate = nil
                        }
                    )
                    .id(TideDate.format(noteDate))
                }
                .zIndex(3)
            }

            if let toastText {
                VStack {
                    Spacer()
                    Text(toastText)
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.72), in: Capsule())
                        .padding(.bottom, 80)
                }
                .zIndex(6)
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
                _ = store.calibrateIfNeeded(store.periods)
            }
            if !appliedDemo {
                appliedDemo = true
                if AppEnvironment.demoMode == "tide-note" {
                    noteDate = TideDate.today()
                }
            }
        }
    }

    private var topBar: some View {
        ZStack {
            HStack {
                Button(action: onBack) {
                    MaterialIcon(name: "ic_chevron_left", size: 24)
                        .foregroundStyle(theme.palette.deep)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
            }
            Text("潮汐")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .padding(.horizontal, 4)
        .frame(height: 52)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var markButton: some View {
        Button(action: handleMarkClick) {
            Text(markButtonText)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    LinearGradient(
                        colors: markAction == nil
                            ? [Color(hex: 0xC9C4D4), Color(hex: 0xB8B2C4)]
                            : [tideRose, tideRoseDeep],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(theme.palette.bg.ignoresSafeArea(edges: .bottom))
    }

    private func savePeriods(_ list: [TidePeriod]) {
        store.savePeriods(list)
        _ = store.calibrateIfNeeded(list)
    }

    private func handleMarkClick() {
        let date = selectedDay
        guard let action = markAction else {
            showToast("未来的日期不可标记经期")
            return
        }
        switch action {
        case .cancel:
            guard let target = startRecord else { return }
            savePeriods(periods.filter { $0.id != target.id })
            showToast("已取消标记")
        case .markEnd:
            guard let target = containingPeriod, let start = TideDate.parse(target.startDate) else { return }
            if !(date > start) {
                showToast("结束日期需要晚于开始日期")
                return
            }
            let updated = periods.map { period -> TidePeriod in
                var copy = period
                if period.id == target.id { copy.endDate = TideDate.format(date) }
                return copy
            }.sorted { $0.startDate < $1.startDate }
            savePeriods(updated)
            showToast("已标记结束")
        case .markStart:
            let created = TidePeriod(
                id: Int64(Date().timeIntervalSince1970 * 1000),
                startDate: TideDate.format(date),
                endDate: ""
            )
            let updated = (periods + [created]).sorted { $0.startDate < $1.startDate }
            savePeriods(updated)
            showToast("已标记开始")
        }
    }

    private func showToast(_ text: String) {
        toastText = text
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if toastText == text { toastText = nil }
        }
    }
}

// MARK: - 概览卡

private struct TideSummaryCardView: View {
    let prediction: TidePrediction
    let hasRecords: Bool

    var body: some View {
        let statusLabel: String
        let bigText: String
        let subtitle: String
        if !hasRecords {
            statusLabel = "开始记录你的周期"
            bigText = "—"
            subtitle = "记录最近一次经期后，潮汐会帮你预测下一次"
        } else if let current = prediction.currentPeriodDay {
            statusLabel = "经期中"
            bigText = "第 \(current) 天"
            subtitle = "好好休息，注意保暖和补水"
        } else if let predicted = prediction.predictedPeriodDay {
            statusLabel = "预计经期"
            bigText = "第 \(predicted) 天"
            subtitle = "如已经来经期，记得点日历记录下来"
        } else if let next = prediction.nextPeriodStart {
            statusLabel = "距离下次经期"
            if let days = prediction.daysUntilNext, days > 0 {
                bigText = "\(days) 天"
            } else {
                bigText = "今天"
            }
            subtitle = "预计 \(TideDate.formatShort(next)) 开始"
        } else {
            statusLabel = "距离下次经期"
            bigText = "—"
            subtitle = ""
        }

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(statusLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer().frame(height: 3)
                    Text(bigText)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(.white)
                    if !subtitle.isEmpty {
                        Spacer().frame(height: 3)
                        Text(subtitle)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineSpacing(4.5)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    Circle().fill(Color.white.opacity(0.18))
                    MaterialIcon(name: "ic_water_drop", size: 32)
                        .foregroundStyle(.white)
                }
                .frame(width: 66, height: 66)
            }
            Spacer().frame(height: 14)
            Rectangle()
                .fill(Color.white.opacity(0.22))
                .frame(height: 0.5)
            Spacer().frame(height: 12)
            HStack(spacing: 8) {
                TideSummaryPill(label: "预计经期", value: TideDate.formatRange(prediction.nextPeriodStart, prediction.nextPeriodEnd))
                TideSummaryPill(label: "排卵日", value: TideDate.formatShort(prediction.ovulationDate))
            }
            Spacer().frame(height: 8)
            HStack(spacing: 8) {
                TideSummaryPill(label: "排卵期", value: TideDate.formatRange(prediction.fertileStart, prediction.fertileEnd))
                TideSummaryPill(label: "平均周期", value: "\(prediction.cycleLength) 天 · 经期 \(prediction.periodLength) 天")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [tidePinkLight, tideRose], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }
}

private struct TideSummaryPill: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.76))
            Spacer().frame(height: 2)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - 周期设置卡

private struct TideSettingsCardView: View {
    @EnvironmentObject private var theme: ThemeStore
    let settings: TideSettings
    let effectiveCycle: Int
    let effectivePeriod: Int
    let recordsEnough: Bool
    let autoCalibrated: Bool
    let onChange: (TideSettings) -> Void

    private var desc: String {
        if autoCalibrated { return "已根据你记录的经期自动调整周期长度和经期长度" }
        if recordsEnough { return "当前使用手动设置的预测参数，仅用于预测，不会生成实际经期记录" }
        return "周期设置仅用于预测；记录满 3 次完整经期后会自动根据记录校准"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 4) {
                Text("周期设置")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer(minLength: 0)
                Text(autoCalibrated ? "已自动校准：\(effectiveCycle)天 / \(effectivePeriod)天" : "预测：\(effectiveCycle)天 / \(effectivePeriod)天")
                    .font(.system(size: 9.5, weight: autoCalibrated ? .medium : .regular))
                    .foregroundStyle(autoCalibrated ? tideRoseDeep : theme.palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer().frame(height: 3)
            Text(desc)
                .font(.system(size: 9))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 8)
            TideStepperRowView(
                title: "周期长度",
                subtitle: "两次经期开始日的间隔，记录足够后按平均周期预测",
                value: settings.cycleLength,
                unit: "天",
                minValue: 21,
                maxValue: 45,
                onChange: { onChange(TideSettings(cycleLength: $0, periodLength: settings.periodLength)) }
            )
            Spacer().frame(height: 8)
            TideStepperRowView(
                title: "经期长度",
                subtitle: "每次经期通常持续的天数",
                value: settings.periodLength,
                unit: "天",
                minValue: 2,
                maxValue: 10,
                onChange: { onChange(TideSettings(cycleLength: settings.cycleLength, periodLength: $0)) }
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct TideStepperRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let subtitle: String
    let value: Int
    let unit: String
    let minValue: Int
    let maxValue: Int
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(theme.palette.text)
                Spacer().frame(height: 1)
                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(theme.palette.muted)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(width: 6)
            TideStepButton(text: "-", enabled: value > minValue) {
                onChange(max(value - 1, minValue))
            }
            Text("\(value)\(unit)")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(tideRoseDeep)
                .padding(.horizontal, 8)
            TideStepButton(text: "+", enabled: value < maxValue) {
                onChange(min(value + 1, maxValue))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct TideStepButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let enabled: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(enabled ? tideRoseDeep : theme.palette.muted)
                .frame(width: 26, height: 26)
                .background(
                    enabled ? tideRoseSoft : theme.palette.line.opacity(0.45),
                    in: Circle()
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

// MARK: - 日历卡

private struct TideCalendarCardView: View {
    @EnvironmentObject private var theme: ThemeStore
    let month: Date
    let today: Date
    let periods: [TidePeriod]
    let prediction: TidePrediction
    let dayNotes: [String: String]
    let selectedDate: Date?
    let onPrevMonth: () -> Void
    let onNextMonth: () -> Void
    let onToday: () -> Void
    let onDayClick: (Date) -> Void
    let onDayLongClick: (Date) -> Void

    private var actualRanges: [TideRange] {
        periods.compactMap { period -> TideRange? in
            guard let start = TideDate.parse(period.startDate) else { return nil }
            let rawEnd = TideDate.parse(period.endDate) ?? TideDate.addDays(start, prediction.periodLength - 1)
            let end = rawEnd > today ? today : rawEnd
            if end < start { return nil }
            return TideRange(start: start, end: end)
        }
    }

    private var predictedRanges: [TideRange] {
        var ranges: [TideRange] = []
        if let ns = prediction.nextPeriodStart, let ne = prediction.nextPeriodEnd {
            ranges.append(TideRange(start: ns, end: ne))
        }
        for period in periods {
            guard let start = TideDate.parse(period.startDate) else { continue }
            let end = TideDate.parse(period.endDate)
            let forecastStart = start > today ? start : TideDate.addDays(today, 1)
            let forecastEnd = end ?? TideDate.addDays(start, prediction.periodLength - 1)
            if forecastStart <= forecastEnd {
                ranges.append(TideRange(start: forecastStart, end: forecastEnd))
            }
        }
        return ranges
    }

    private var historicalOvulationForecasts: [TideOvulationForecast] {
        let starts = periods.compactMap { TideDate.parse($0.startDate) }.sorted()
        let cycle = max(prediction.cycleLength, 1)
        var result: [TideOvulationForecast] = []
        for (index, start) in starts.enumerated() {
            let nextStart = index + 1 < starts.count ? starts[index + 1] : TideDate.addDays(start, cycle)
            let ovulation = TideDate.addDays(nextStart, -14)
            result.append(TideOvulationForecast(
                ovulation: ovulation,
                start: TideDate.addDays(ovulation, -5),
                end: TideDate.addDays(ovulation, 1)
            ))
        }
        return result
    }

    private var repeatedCycleForecasts: [TideCycleForecast] {
        guard let anchor = prediction.anchorStart else { return [] }
        let cycle = max(prediction.cycleLength, 1)
        let length = max(prediction.periodLength, 1)
        let monthStartDate = TideDate.monthStart(month)
        let monthEnd = TideDate.addDays(monthStartDate, TideDate.daysInMonth(monthStartDate) - 1)
        let daysToMonth = TideDate.daysBetween(anchor, monthStartDate)
        let k: Int = daysToMonth <= 20 ? 1 : max(1, (daysToMonth - 20) / cycle)
        var cursor = TideDate.addDays(anchor, k * cycle)
        let limit = TideDate.addDays(monthEnd, 20)
        var result: [TideCycleForecast] = []
        var safety = 0
        while cursor <= limit && safety < 200 {
            let ovulation = TideDate.addDays(cursor, -14)
            result.append(TideCycleForecast(
                periodStart: cursor,
                periodEnd: TideDate.addDays(cursor, length - 1),
                ovulation: ovulation,
                ovulationStart: TideDate.addDays(ovulation, -5),
                ovulationEnd: TideDate.addDays(ovulation, 1)
            ))
            cursor = TideDate.addDays(cursor, cycle)
            safety += 1
        }
        return result
    }

    private var cells: [Date?] {
        let monthStartDate = TideDate.monthStart(month)
        let leading = TideDate.leadingBlank(monthStartDate)
        let daysInMonth = TideDate.daysInMonth(monthStartDate)
        let rows = (leading + daysInMonth + 6) / 7
        var list: [Date?] = Array(repeating: nil, count: rows * 7)
        if daysInMonth > 0 {
            for day in 1...daysInMonth {
                let index = leading + day - 1
                if index < list.count {
                    list[index] = TideDate.dayInMonth(monthStartDate, day)
                }
            }
        }
        return list
    }

    var body: some View {
        let monthStartDate = TideDate.monthStart(month)
        let mc = Calendar.current.dateComponents([.year, .month], from: monthStartDate)
        let monthLabel = "\(mc.year ?? 0)年\(mc.month ?? 0)月"
        let actual = actualRanges
        let predicted = predictedRanges
        let historical = historicalOvulationForecasts
        let repeated = repeatedCycleForecasts
        let cellList = cells
        let currentMonth = TideDate.monthStart(today)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button(action: onPrevMonth) {
                    MaterialIcon(name: "ic_chevron_left", size: 18)
                        .foregroundStyle(tideRoseDeep)
                        .frame(width: 30, height: 30)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                Text(monthLabel)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                    .frame(maxWidth: .infinity)
                Button(action: onNextMonth) {
                    MaterialIcon(name: "ic_chevron_right", size: 18)
                        .foregroundStyle(tideRoseDeep)
                        .frame(width: 30, height: 30)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            if monthStartDate != currentMonth {
                Spacer().frame(height: 4)
                HStack {
                    Spacer()
                    Button(action: onToday) {
                        Text("回到本月")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(tideRoseDeep)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer().frame(height: 6)
            HStack(spacing: 0) {
                ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { label in
                    Text(label)
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.palette.muted)
                        .frame(maxWidth: .infinity)
                }
            }
            Spacer().frame(height: 4)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 2) {
                ForEach(Array(cellList.enumerated()), id: \.offset) { _, cell in
                    if let date = cell {
                        let isActual = actual.contains { $0.contains(date) }
                        let isPredicted = !isActual && date >= today && (
                            predicted.contains { $0.contains(date) }
                                || repeated.contains { date >= $0.periodStart && date <= $0.periodEnd }
                        )
                        let isOvulation = prediction.ovulationDate == date
                            || historical.contains { $0.ovulation == date }
                            || repeated.contains { $0.ovulation == date }
                        let isFertile = (prediction.fertileStart != nil && prediction.fertileEnd != nil
                            && date >= prediction.fertileStart! && date <= prediction.fertileEnd!)
                            || historical.contains { date >= $0.start && date <= $0.end }
                            || repeated.contains { date >= $0.ovulationStart && date <= $0.ovulationEnd }
                        let isToday = date == today
                        let hasNote = !(dayNotes[TideDate.format(date)] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        let selected = selectedDate == date
                        TideDayCellView(
                            date: date,
                            actual: isActual,
                            predicted: isPredicted && !isActual,
                            ovulation: isOvulation && !isActual,
                            fertile: isFertile,
                            isToday: isToday,
                            hasNote: hasNote,
                            selected: selected,
                            onClick: { onDayClick(date) },
                            onLongClick: { onDayLongClick(date) }
                        )
                    } else {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                    }
                }
            }
            Spacer().frame(height: 8)
            HStack(spacing: 4) {
                TideLegendItemView(label: "经期", color: tideRose, border: nil)
                TideLegendItemView(label: "预测", color: tideRoseSoft, border: tideRose)
                TideLegendItemView(label: "排卵日", color: tideBlueSoft, border: tideBlue)
                TideLegendItemView(label: "排卵期", color: tideMintSoft, border: tideMint)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct TideDayCellView: View {
    @EnvironmentObject private var theme: ThemeStore
    let date: Date
    let actual: Bool
    let predicted: Bool
    let ovulation: Bool
    let fertile: Bool
    let isToday: Bool
    let hasNote: Bool
    let selected: Bool
    let onClick: () -> Void
    let onLongClick: () -> Void

    var body: some View {
        let background: Color
        if actual {
            background = tideRose
        } else if predicted {
            background = tideRoseSoft
        } else if ovulation {
            background = tideBlueSoft
        } else if fertile {
            background = tideMintSoft
        } else {
            background = Color.clear
        }
        let textColor: Color
        if actual {
            textColor = .white
        } else if predicted {
            textColor = tideRoseDeep
        } else if ovulation {
            textColor = tideBlue
        } else if fertile {
            textColor = tideMint
        } else if isToday {
            textColor = tideRoseDeep
        } else {
            textColor = theme.palette.text
        }
        let selectedColor = Color(hex: 0x8E7CC3)
        let borderColor: Color
        let borderWidth: CGFloat
        if selected {
            borderColor = selectedColor
            borderWidth = 1.6
        } else if isToday && actual {
            borderColor = .white
            borderWidth = 1.5
        } else if isToday {
            borderColor = tideRoseDeep
            borderWidth = 1.5
        } else if predicted {
            borderColor = tideRose.opacity(0.55)
            borderWidth = 1
        } else if ovulation {
            borderColor = tideBlue.opacity(0.55)
            borderWidth = 1
        } else {
            borderColor = .clear
            borderWidth = 0
        }
        let day = Calendar.current.component(.day, from: date)

        ZStack {
            Color.clear
            VStack(spacing: 0) {
                Text("\(day)")
                    .font(.system(size: 12.5, weight: (isToday || actual) ? .semibold : .regular))
                    .foregroundStyle(textColor)
                if ovulation || hasNote || (isToday && !actual) {
                    Spacer().frame(height: 2)
                    HStack(spacing: 2) {
                        if ovulation {
                            Circle().fill(tideBlue).frame(width: 3, height: 3)
                        }
                        if hasNote {
                            Circle().fill(Color(hex: 0x9B7ED9)).frame(width: 3, height: 3)
                        }
                        if isToday && !actual && !ovulation && !hasNote {
                            Circle().fill(tideRoseDeep).frame(width: 3, height: 3)
                        }
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .background(background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            if borderWidth > 0 {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(borderColor, lineWidth: borderWidth)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture(perform: onClick)
        .onLongPressGesture(minimumDuration: 0.4, perform: onLongClick)
    }
}

private struct TideLegendItemView: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    let color: Color
    let border: Color?

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 9, height: 9)
                .overlay {
                    if let border {
                        Circle().stroke(border, lineWidth: 1)
                    }
                }
            Text(label)
                .font(.system(size: 9.5))
                .foregroundStyle(theme.palette.muted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 经期记录

private struct TideRecordsSectionView: View {
    @EnvironmentObject private var theme: ThemeStore
    let periods: [TidePeriod]
    let periodLength: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 4) {
                Text("经期记录")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer(minLength: 0)
                if !periods.isEmpty {
                    Text("\(periods.count) 条")
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.palette.muted)
                }
            }
            Spacer().frame(height: 6)
            if periods.isEmpty {
                Text("还没有经期记录\n点击底部按钮或日历日期记录你的经期")
                    .font(.system(size: 11.5))
                    .foregroundStyle(theme.palette.muted)
                    .lineSpacing(6.5)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .padding(.horizontal, 16)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                ForEach(periods.sorted { $0.startDate > $1.startDate }) { period in
                    let start = TideDate.parse(period.startDate)
                    let end = TideDate.parse(period.endDate)
                    let effectiveEnd = end ?? start.map { TideDate.addDays($0, max(periodLength, 1) - 1) }
                    let days: Int
                    if let start, let effectiveEnd {
                        days = max(TideDate.daysBetween(start, effectiveEnd) + 1, 1)
                    } else {
                        days = 0
                    }
                    HStack(spacing: 0) {
                        ZStack {
                            Circle().fill(tideRoseSoft)
                            MaterialIcon(name: "ic_water_drop", size: 18)
                                .foregroundStyle(tideRose)
                        }
                        .frame(width: 36, height: 36)
                        Spacer().frame(width: 10)
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 6) {
                                Text("\(TideDate.formatShort(start)) - \(TideDate.formatShort(effectiveEnd))")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(theme.palette.text)
                                if days > 0 {
                                    Text(end == nil ? "\(days) 天 · 预测" : "\(days) 天")
                                        .font(.system(size: 9, weight: .medium))
                                        .foregroundStyle(tideRoseDeep)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(tideRoseSoft, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 1)
                    )
                    .padding(.bottom, 7)
                }
            }
        }
    }
}

// MARK: - 当天备注卡

private struct TideSelectedDayNoteCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let date: Date?
    let note: String

    var body: some View {
        if let date {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 4) {
                    Text(TideDate.formatFull(date))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Spacer(minLength: 0)
                    Text(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "长按日期写备注" : "长按日期可修改备注")
                        .font(.system(size: 9.5))
                        .foregroundStyle(theme.palette.muted)
                }
                Spacer().frame(height: 5)
                Text(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "这一天还没有备注" : note)
                    .font(.system(size: 12.5))
                    .foregroundStyle(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? theme.palette.muted : theme.palette.text)
                    .lineSpacing(6.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 1)
            )
        } else {
            Text("点击日期查看当天备注，长按日期写备注")
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
    }
}

// MARK: - 当天备注弹窗

private struct TideDayNoteCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let date: Date
    let onDismiss: () -> Void
    let onSave: (String) -> Void

    @State private var note: String

    init(date: Date, initialNote: String, onDismiss: @escaping () -> Void, onSave: @escaping (String) -> Void) {
        self.date = date
        self.onDismiss = onDismiss
        self.onSave = onSave
        _note = State(initialValue: initialNote)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(TideDate.formatFull(date))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Spacer().frame(height: 3)
            Text("当天备注（不会改动经期开始和结束）")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Spacer().frame(height: 12)
            TextField(
                "",
                text: Binding(get: { note }, set: { note = String($0.prefix(120)) }),
                prompt: Text("写下这一天的备注…").foregroundStyle(theme.palette.muted.opacity(0.65)),
                axis: .vertical
            )
            .font(.system(size: 13))
            .foregroundStyle(theme.palette.text)
            .lineSpacing(6)
            .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 1)
            )
            Spacer().frame(height: 12)
            HStack(spacing: 10) {
                Button(action: onDismiss) {
                    Text("取消")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.palette.muted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                Button {
                    onSave(note.trimmingCharacters(in: .whitespacesAndNewlines))
                } label: {
                    Text("保存备注")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(tideRose, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
    }
}
