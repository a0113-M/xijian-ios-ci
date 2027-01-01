import SwiftUI

private struct ActOption: Identifiable {
    let key: String
    let label: String
    var id: String { key }
}

private let actPeriods: [ActOption] = [
    ActOption(key: "morning", label: "早晨"), ActOption(key: "forenoon", label: "上午"),
    ActOption(key: "noon", label: "中午"), ActOption(key: "afternoon", label: "下午"),
    ActOption(key: "evening", label: "傍晚"), ActOption(key: "night", label: "晚上"),
    ActOption(key: "late", label: "深夜"), ActOption(key: "any", label: "不限时段")
]

private let actCats: [ActOption] = [
    ActOption(key: "eat", label: "吃饭"), ActOption(key: "work", label: "工作"), ActOption(key: "move", label: "运动"),
    ActOption(key: "rest", label: "休息"), ActOption(key: "play", label: "娱乐"), ActOption(key: "social", label: "社交"),
    ActOption(key: "sleep", label: "睡觉"), ActOption(key: "care", label: "想你"), ActOption(key: "other", label: "其他")
]

private func activityCatColor(_ cat: String, palette: AzikaPalette) -> Color {
    switch cat {
    case "eat": return Color(hex: 0xD98A4A)
    case "work": return Color(hex: 0x5A7DB0)
    case "move": return Color(hex: 0x4AAA80)
    case "rest": return palette.deep
    case "play": return Color(hex: 0xC76E90)
    case "social": return Color(hex: 0x5A8CC0)
    case "sleep": return Color(hex: 0x6B7FA8)
    case "care": return Color(hex: 0xE05656)
    default: return Color(hex: 0x8A92A0)
    }
}

private func activityCatIcon(_ cat: String) -> String {
    switch cat {
    case "eat": return "ic_restaurant"
    case "work": return "ic_work_outline"
    case "move": return "ic_bolt"
    case "rest": return "ic_local_cafe"
    case "play": return "ic_play_circle_outline"
    case "social": return "ic_chat_bubble_outline"
    case "sleep": return "ic_bedtime"
    case "care": return "ic_favorite_border"
    default: return "ic_auto_awesome"
    }
}

private func actPeriodLabel(_ key: String) -> String {
    actPeriods.first { $0.key == key }?.label ?? "不限"
}

private func formatActivityMinute(_ minute: Int) -> String {
    String(format: "%02d:%02d", minute / 60, minute % 60)
}

private func activityDurationText(_ minutes: Int) -> String {
    if minutes < 1 { return "1 分钟" }
    if minutes < 60 { return "\(minutes) 分钟" }
    let h = minutes / 60
    let rest = minutes % 60
    return rest == 0 ? "\(h) 小时" : "\(h) 小时 \(rest) 分钟"
}

private func activityPeriodName(_ minute: Int) -> String {
    if minute < 330 { return "深夜" }
    if minute < 540 { return "早晨" }
    if minute < 690 { return "上午" }
    if minute < 810 { return "中午" }
    if minute < 1050 { return "下午" }
    if minute < 1170 { return "傍晚" }
    if minute < 1380 { return "晚上" }
    return "深夜"
}

/// 活动模块（移植自 Android 版 ui/screens/ActivityScreen.kt + ActivityStore.kt）。
struct ActivityScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var chat = ChatStore.shared
    @ObservedObject private var letterStore = LetterStore.shared
    @ObservedObject private var momentStore = MomentStore.shared

    let onBack: () -> Void

    @State private var loaded = false
    @State private var appliedDemo = false
    @State private var version = 0
    @State private var selectedId: Int64?
    @State private var nowMinute = ActivityStore.currentMinute()
    @State private var statDays = 7
    @State private var showLibrary = false
    @State private var editorIndex: Int?

    private var store: ActivityStore { ActivityStore.shared }

    private var persons: [Contact] {
        chat.contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" }
    }

    private var selected: Contact? {
        persons.first { $0.id == selectedId } ?? persons.first
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                if persons.isEmpty {
                    Spacer()
                    Text("还没有联系人，先去添加一个吧")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.muted)
                    Spacer()
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            contactsRow
                            Spacer().frame(height: 10)
                            if let contact = selected {
                                let list = entries(for: contact)
                                ActivityNowCard(entries: list, nowMinute: nowMinute)
                                Spacer().frame(height: 4)
                                Text(todayLine())
                                    .font(.system(size: 11))
                                    .foregroundStyle(theme.palette.muted)
                                    .frame(maxWidth: .infinity)
                                Text("\(contact.name) · 已记录 \(list.count) 件事")
                                    .font(.system(size: 11))
                                    .foregroundStyle(theme.palette.muted)
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 2)
                                Spacer().frame(height: 10)
                                ActivityTimelineCard(entries: list, nowMinute: nowMinute)
                                Spacer().frame(height: 12)
                                ActivityStatsCardView(
                                    stats: store.stats(days: statDays, contactId: String(contact.id)),
                                    contact: contact,
                                    days: statDays,
                                    onDaysChange: { statDays = $0 }
                                )
                            }
                            Spacer().frame(height: 30)
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 10)
                    }
                }
            }

            if showLibrary {
                CardDialogContainer(onDismiss: {
                    showLibrary = false
                    editorIndex = nil
                }) {
                    ActivityLibraryCard(
                        store: store,
                        lib: store.cardLib(),
                        version: $version,
                        onEdit: { editorIndex = $0 },
                        onAdd: { editorIndex = -1 },
                        onDismiss: {
                            showLibrary = false
                            editorIndex = nil
                        }
                    )
                }
                .zIndex(3)
            }

            if let editing = editorIndex {
                let lib = store.cardLib()
                CardDialogContainer(onDismiss: { editorIndex = nil }) {
                    ActivityEditorCard(
                        card: editing >= 0 && editing < lib.count ? lib[editing] : nil,
                        isNew: editing < 0,
                        onSave: { card in
                            if editing >= 0 {
                                store.updateCard(editing, card)
                            } else {
                                store.addCard(card)
                            }
                            version += 1
                            editorIndex = nil
                        },
                        onDelete: {
                            if editing >= 0 {
                                store.deleteCard(editing)
                                version += 1
                            }
                            editorIndex = nil
                        },
                        onDismiss: { editorIndex = nil }
                    )
                }
                .zIndex(5)
            }
        }
        .task {
            if !loaded {
                loaded = true
                letterStore.loadIfNeeded()
                momentStore.loadIfNeeded()
                _ = store.cardLib()
            }
            if !appliedDemo {
                appliedDemo = true
                if AppEnvironment.demoMode == "activity-library" {
                    showLibrary = true
                }
            }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                nowMinute = ActivityStore.currentMinute()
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
                Button {
                    showLibrary = true
                } label: {
                    HStack(spacing: 4) {
                        MaterialIcon(name: "ic_auto_awesome", size: 13)
                        Text("字卡").font(.system(size: 12))
                    }
                    .foregroundStyle(theme.palette.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            Text("活动")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .padding(.horizontal, 4)
        .frame(height: 52)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var contactsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(persons) { person in
                    let active = person.id == selected?.id
                    Button {
                        selectedId = person.id
                    } label: {
                        VStack(spacing: 4) {
                            ZStack {
                                Circle()
                                    .stroke(active ? theme.palette.primary : Color.clear, lineWidth: 2)
                                    .frame(width: 48, height: 48)
                                ContactAvatar(
                                    avatarText: person.avatar,
                                    imagePath: person.avatarImage,
                                    size: 44,
                                    corner: 22,
                                    backgroundColor: theme.palette.primary,
                                    fontSize: 17
                                )
                            }
                            .frame(width: 48, height: 48)
                            Text(person.name)
                                .font(.system(size: 11))
                                .foregroundStyle(active ? theme.palette.primary : theme.palette.muted)
                                .lineLimit(1)
                        }
                        .frame(width: 58)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func entries(for contact: Contact) -> [ActivityEntry] {
        _ = version
        _ = nowMinute
        let dateStr = ActivityStore.todayString()
        let generated = store.dayList(dateStr, String(contact.id))
        let real = collectRealActivities(contact: contact)
        return (generated.filter { $0.t <= nowMinute } + real).sorted { $0.t < $1.t }
    }

    private func collectRealActivities(contact: Contact) -> [ActivityEntry] {
        var result: [ActivityEntry] = []
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date()).timeIntervalSince1970 * 1000
        for letter in letterStore.letters where !letter.outgoing && letter.from == contact.name && Double(letter.timestamp) >= todayStart {
            let date = Date(timeIntervalSince1970: Double(letter.timestamp) / 1000)
            let c = calendar.dateComponents([.hour, .minute], from: date)
            let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            if minute <= nowMinute {
                let body = letter.content.replacingOccurrences(of: "\n", with: " ")
                result.append(ActivityEntry(t: minute, name: "给你写了一封信", desc: String(body.prefix(30)), cat: "social", real: true))
            }
        }
        for moment in momentStore.moments where moment.name == contact.name {
            if let minute = Self.parseRelativeMinute(moment.time, nowMinute: nowMinute), minute <= nowMinute {
                let desc = moment.text
                    .replacingOccurrences(of: "\r\n", with: " ")
                    .replacingOccurrences(of: "\n", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                result.append(ActivityEntry(t: minute, name: "发了一条朋友圈", desc: desc, cat: "social", real: true))
            }
        }
        return result
    }

    static func parseRelativeMinute(_ text: String, nowMinute: Int) -> Int? {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
        if text.contains("昨天") || text.contains("前天") { return nil }
        if text.contains("刚刚") { return nowMinute }
        func numberBefore(_ suffix: String) -> Int? {
            guard let range = text.range(of: suffix) else { return nil }
            let digits = String(text[..<range.lowerBound].reversed().prefix { $0.isNumber }.reversed())
            return Int(digits)
        }
        if let minutes = numberBefore("分钟前") { return nowMinute - minutes }
        if let hours = numberBefore("小时前") { return nowMinute - hours * 60 }
        if let colon = text.range(of: ":") {
            var hourPart = String(text[..<colon.lowerBound])
            while hourPart.count > 2 { hourPart.removeFirst() }
            let minutePart = String(text[colon.upperBound...].prefix(2))
            if let h = Int(hourPart), let m = Int(minutePart) { return h * 60 + m }
        }
        return nil
    }

    private func todayLine() -> String {
        let c = Calendar.current.dateComponents([.month, .day, .weekday], from: Date())
        let weekdays = ["日", "一", "二", "三", "四", "五", "六"]
        let weekday = weekdays[min(max((c.weekday ?? 1) - 1, 0), 6)]
        return "今天 · \(c.month ?? 0)月\(c.day ?? 0)日 周\(weekday)"
    }
}

// MARK: - 现在卡

private struct ActivityNowCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let entries: [ActivityEntry]
    let nowMinute: Int

    var body: some View {
        let last = entries.last
        let gap = last != nil ? nowMinute - (last?.t ?? 0) : 0
        let cat: String
        let live: Bool
        let title: String
        let meta: String
        let desc: String

        if let last {
            cat = last.cat
            live = gap <= 180
            title = last.real ? last.name : (gap <= 180 ? "正在\(last.name)" : last.name)
            meta = gap <= 180
                ? "开始于 \(formatActivityMinute(last.t)) · 已进行 \(gap) 分钟"
                : "\(formatActivityMinute(last.t)) 记录 · 之后还没有新动态"
            desc = last.desc
        } else if nowMinute < 375 {
            cat = "sleep"
            live = false
            title = "TA 还在睡"
            meta = "天还没亮，TA 还没有动静"
            desc = "TA 醒了以后，今天的动态会陆续出现在下面"
        } else {
            cat = "rest"
            live = false
            title = "今天还没有动态"
            meta = "TA 还没记录今天的任何事"
            desc = "等 TA 有了动静，时间轴上就会显示"
        }

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                MaterialIcon(name: activityCatIcon(cat), size: 14)
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Color.white.opacity(0.18), in: Circle())
                Text(title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                if live {
                    Text("进行中")
                        .font(.system(size: 9))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Color.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                Spacer(minLength: 0)
            }
            Spacer().frame(height: 5)
            Text(meta)
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.85))
            if !desc.isEmpty {
                Spacer().frame(height: 3)
                Text(desc)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [theme.palette.primary, theme.palette.deep], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
    }
}

// MARK: - 今日轨迹

private struct ActivityTimelineCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let entries: [ActivityEntry]
    let nowMinute: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if entries.isEmpty {
                Text("还没有记录，等 TA 有了动静再来看看吧")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
            } else {
                HStack {
                    Text("今日轨迹")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.palette.text)
                    Spacer()
                    Text("\(entries.count) 条记录")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.muted)
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 6)

                ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                    let period = activityPeriodName(entry.t)
                    let previousPeriod = index > 0 ? activityPeriodName(entries[index - 1].t) : ""
                    if period != previousPeriod {
                        HStack(spacing: 6) {
                            Text(period)
                                .font(.system(size: 9))
                                .foregroundStyle(theme.palette.muted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(theme.palette.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            Rectangle()
                                .fill(theme.palette.primary.opacity(0.08))
                                .frame(height: 1)
                        }
                        .padding(.leading, 50)
                        .padding(.vertical, 2)
                    }
                    TimelineRowView(
                        entry: entry,
                        isLast: index == entries.count - 1,
                        nowMinute: nowMinute,
                        nextT: index + 1 < entries.count ? entries[index + 1].t : nil
                    )
                }
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 10)
        .padding(.top, 12)
        .padding(.bottom, entries.isEmpty ? 0 : 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.palette.primary.opacity(0.2), lineWidth: 1)
        )
    }
}

private struct TimelineRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let entry: ActivityEntry
    let isLast: Bool
    let nowMinute: Int
    let nextT: Int?

    private var isNow: Bool { isLast }

    var body: some View {
        let color = activityCatColor(entry.cat, palette: theme.palette)
        HStack(alignment: .top, spacing: 0) {
            Text(formatActivityMinute(entry.t))
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
                .frame(width: 42, alignment: .trailing)
                .padding(.top, 8)
                .padding(.trailing, 8)

            VStack(spacing: 0) {
                ZStack {
                    Circle().fill(color)
                    if isNow {
                        Circle().stroke(theme.palette.primary.opacity(0.25), lineWidth: 3)
                    }
                    MaterialIcon(name: activityCatIcon(entry.cat), size: 14)
                        .foregroundStyle(.white)
                }
                .frame(width: 26, height: 26)
                if !isLast {
                    Rectangle()
                        .fill(theme.palette.primary.opacity(0.22))
                        .frame(width: 2, height: 24)
                }
            }
            .frame(width: 26)

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Text(entry.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.palette.text)
                        if entry.real {
                            ActivityTagView(text: "动态", background: theme.palette.primary.opacity(0.15), contentColor: theme.palette.primary)
                        }
                        if isNow {
                            ActivityTagView(text: "最近", background: theme.palette.primary, contentColor: .white)
                        }
                        if !durationText.isEmpty {
                            ActivityTagView(text: durationText, background: theme.palette.primary.opacity(0.08), contentColor: theme.palette.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    if !entry.desc.isEmpty {
                        Spacer().frame(height: 2)
                        Text(entry.desc)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color(hex: 0x66606E))
                            .lineSpacing(3)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, isNow ? 6 : 0)
                .padding(.vertical, isNow ? 4 : 0)
                .background(isNow ? theme.palette.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .padding(.leading, 8)
            .padding(.top, 3)
            .padding(.bottom, isLast ? 14 : 10)
        }
    }

    private var durationText: String {
        if isNow {
            let gap = nowMinute - entry.t
            return (0...180).contains(gap) ? "已 \(activityDurationText(gap))" : ""
        }
        if let nextT {
            return activityDurationText(nextT - entry.t)
        }
        return ""
    }
}

private struct ActivityTagView: View {
    let text: String
    let background: Color
    let contentColor: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9))
            .foregroundStyle(contentColor)
            .lineLimit(1)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(background, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

// MARK: - 活动统计

private struct ActivityStatsCardView: View {
    @EnvironmentObject private var theme: ThemeStore
    let stats: ActivityStats
    let contact: Contact?
    let days: Int
    let onDaysChange: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("活动统计")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                HStack(spacing: 0) {
                    statTab("近7天", selected: days == 7) { onDaysChange(7) }
                    statTab("近30天", selected: days == 30) { onDaysChange(30) }
                }
                .padding(3)
                .background(theme.palette.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            Spacer().frame(height: 6)

            if let contact, !stats.list.isEmpty {
                Text("\(contact.name) · 近\(days)天 · 共 \(stats.total) 件事 · 日均 \(String(format: "%.1f", Double(stats.total) / Double(days))) 件")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                Spacer().frame(height: 6)
                let maxCount = max(stats.list[0].count, 1)
                ForEach(Array(stats.list.prefix(8).enumerated()), id: \.offset) { index, item in
                    ActivityStatRowView(rank: index + 1, item: item, maxCount: maxCount)
                }
                if stats.list.count > 8 {
                    Text("还有 \(stats.list.count - 8) 件事没上榜")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
            } else {
                Text(contact == nil ? "还没有联系人，先去添加一个吧" : "近\(days)天还没有记录")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.palette.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private func statTab(_ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(selected ? .white : theme.palette.muted)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(selected ? theme.palette.primary : Color.clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct ActivityStatRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let rank: Int
    let item: ActivityStat
    let maxCount: Int

    var body: some View {
        let color = activityCatColor(item.cat, palette: theme.palette)
        let fraction = max(min(CGFloat(item.count) / CGFloat(max(maxCount, 1)), 1), 0.08)
        HStack(spacing: 0) {
            Text("\(rank)")
                .font(.system(size: 10))
                .foregroundStyle(rank <= 3 ? .white : theme.palette.muted)
                .frame(width: 17, height: 17)
                .background(rank <= 3 ? color : theme.palette.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            Spacer().frame(width: 8)
            Text(item.name)
                .font(.system(size: 12))
                .foregroundStyle(theme.palette.text)
                .lineLimit(1)
                .frame(width: 78, alignment: .leading)
            Spacer().frame(width: 6)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.palette.primary.opacity(0.1))
                    Capsule().fill(color).frame(width: max(geo.size.width * fraction, 4))
                }
            }
            .frame(height: 5)
            Spacer().frame(width: 6)
            Text("\(item.count) 次")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
                .frame(width: 38, alignment: .trailing)
        }
        .padding(.vertical, 5)
    }
}

// MARK: - 活动字卡库弹窗

private struct LibActionChip: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let enabled: Bool
    let danger: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(
                    !enabled ? theme.palette.muted : (danger ? Color(hex: 0xE05555) : theme.palette.deep)
                )
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    !enabled ? Color(hex: 0xF0F0F0) : (danger ? Color(hex: 0xFDECEC) : Color.white),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

private struct ActivityLibraryCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let store: ActivityStore
    let lib: [ActivityCard]
    @Binding var version: Int
    let onEdit: (Int) -> Void
    let onAdd: () -> Void
    let onDismiss: () -> Void

    @State private var expanded: Int?
    @State private var subText = ""
    @State private var selecting = false
    @State private var selected: Set<Int> = []
    @State private var confirmDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text("活动字卡")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                if !lib.isEmpty && !selecting {
                    Button {
                        selecting = true
                        selected = []
                        expanded = nil
                        subText = ""
                    } label: {
                        HStack(spacing: 4) {
                            MaterialIcon(name: "ic_check_circle_outline", size: 13)
                            Text("多选").font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(theme.palette.deep)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    Spacer().frame(width: 8)
                }
                Button {
                    if selecting {
                        selecting = false
                        selected = []
                    } else {
                        onDismiss()
                    }
                } label: {
                    MaterialIcon(name: "ic_close", size: 21)
                        .foregroundStyle(theme.palette.muted)
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 6)

            if selecting {
                HStack(spacing: 6) {
                    Text("已选 \(selected.count) 张")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Spacer()
                    let allSelected = !lib.isEmpty && selected.count >= lib.count
                    LibActionChip(text: allSelected ? "取消全选" : "全选", enabled: true, danger: false) {
                        selected = allSelected ? [] : Set(lib.indices)
                    }
                    LibActionChip(text: "删除 (\(selected.count))", enabled: !selected.isEmpty, danger: true) {
                        confirmDelete = true
                    }
                    LibActionChip(text: "取消", enabled: true, danger: false) {
                        selecting = false
                        selected = []
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Text("记录活动时，先随机抽一张主字卡，再从它下面的次字卡里随机抽一条。点主字卡展开管理次字卡。")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                    .lineSpacing(3)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            Spacer().frame(height: 10)

            if lib.isEmpty {
                Text("还没有主字卡，点下方按钮添加")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            }

            ForEach(Array(lib.enumerated()), id: \.offset) { index, card in
                cardBlock(index: index, card: card)
            }

            Spacer().frame(height: 4)
            Button(action: onAdd) {
                Text("添加主字卡")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .alert("删除选中的活动字卡", isPresented: $confirmDelete) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                store.deleteCards(selected)
                selected = []
                selecting = false
                expanded = nil
                version += 1
            }
        } message: {
            Text("会删除选中的 \(selected.count) 张主字卡以及它们下面的次字卡，无法恢复。")
        }
        .onChange(of: lib.count) { _, newCount in
            selected = selected.filter { $0 < newCount }
            if let current = expanded, current >= newCount { expanded = nil }
            if newCount == 0 && selecting {
                selecting = false
                selected = []
            }
        }
    }

    @ViewBuilder
    private func cardBlock(index: Int, card: ActivityCard) -> some View {
        let expandedHere = !selecting && expanded == index
        let checked = selected.contains(index)
        let catColor = activityCatColor(card.cat, palette: theme.palette)
        VStack(alignment: .leading, spacing: 0) {
            Button {
                if selecting {
                    if checked { selected.remove(index) } else { selected.insert(index) }
                } else {
                    expanded = expandedHere ? nil : index
                    subText = ""
                }
            } label: {
                HStack(spacing: 0) {
                    if selecting {
                        ZStack {
                            Circle().fill(checked ? theme.palette.primary : Color.clear)
                            Circle().stroke(checked ? theme.palette.primary : theme.palette.muted.opacity(0.55), lineWidth: 2)
                            if checked {
                                Text("✓").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                            }
                        }
                        .frame(width: 20, height: 20)
                        Spacer().frame(width: 8)
                    } else {
                        Circle().fill(catColor).frame(width: 8, height: 8)
                        Spacer().frame(width: 8)
                    }
                    Text(card.main)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Text(actPeriodLabel(card.period))
                        .font(.system(size: 9))
                        .foregroundStyle(theme.palette.primary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(theme.palette.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    Spacer().frame(width: 6)
                    Text("\(card.subs.count) 条")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.muted)
                    if !selecting {
                        Spacer().frame(width: 4)
                        Text(expandedHere ? "▾" : "▸")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expandedHere {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(card.subs.enumerated()), id: \.offset) { subIndex, sub in
                        HStack(alignment: .top, spacing: 6) {
                            Text(sub)
                                .font(.system(size: 12))
                                .foregroundStyle(Color(hex: 0x555555))
                                .lineSpacing(3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button {
                                store.removeSub(index, subIndex: subIndex)
                                version += 1
                            } label: {
                                Text("×")
                                    .font(.system(size: 15))
                                    .foregroundStyle(theme.palette.muted)
                                    .padding(.horizontal, 4)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    HStack(spacing: 6) {
                        TextField("添加次字卡…", text: $subText)
                            .font(.system(size: 12))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(theme.palette.line, lineWidth: 0.8)
                            )
                        Button {
                            let clean = subText.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !clean.isEmpty {
                                store.addSub(index, clean)
                                subText = ""
                                version += 1
                            }
                        } label: {
                            Text("添加")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    HStack(spacing: 8) {
                        Button {
                            expanded = nil
                            onEdit(index)
                        } label: {
                            Text("编辑")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(theme.palette.deep)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        Button {
                            store.deleteCard(index)
                            version += 1
                            expanded = nil
                        } label: {
                            Text("删除")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(Color(hex: 0xE05656))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(Color(hex: 0xE05656).opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
        }
        .background(
            selecting && checked ? theme.palette.primary.opacity(0.08) : theme.palette.bg,
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(
                    selecting && checked ? theme.palette.primary.opacity(0.55) : theme.palette.primary.opacity(0.18),
                    lineWidth: 1
                )
        )
        .padding(.bottom, 8)
    }
}

// MARK: - 添加 / 编辑主字卡

private struct ActivityEditorCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let card: ActivityCard?
    let isNew: Bool
    let onSave: (ActivityCard) -> Void
    let onDelete: () -> Void
    let onDismiss: () -> Void

    @State private var name: String
    @State private var period: String
    @State private var cat: String

    init(card: ActivityCard?, isNew: Bool, onSave: @escaping (ActivityCard) -> Void, onDelete: @escaping () -> Void, onDismiss: @escaping () -> Void) {
        self.card = card
        self.isNew = isNew
        self.onSave = onSave
        self.onDelete = onDelete
        self.onDismiss = onDismiss
        _name = State(initialValue: card?.main ?? "")
        _period = State(initialValue: card?.period ?? "any")
        _cat = State(initialValue: card?.cat ?? "rest")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isNew ? "添加主字卡" : "编辑主字卡")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 12)
            TextField("主字卡名，如：学习", text: $name)
                .font(.system(size: 14))
                .foregroundStyle(theme.palette.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.3), lineWidth: 1)
                )
                .onChange(of: name) { _, newValue in
                    if newValue.count > 8 { name = String(newValue.prefix(8)) }
                }

            Spacer().frame(height: 14)
            Text("时段 · 什么时候会出现")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 6)
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(actPeriods) { option in
                    optionChip(label: option.label, selected: period == option.key, icon: nil) {
                        period = option.key
                    }
                }
            }

            Spacer().frame(height: 14)
            Text("分类 · 时间轴上的图标")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 6)
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(actCats) { option in
                    optionChip(label: option.label, selected: cat == option.key, icon: activityCatIcon(option.key)) {
                        cat = option.key
                    }
                }
            }

            Spacer().frame(height: 10)
            Text("时段决定这张卡在一天中哪个时间段被抽到；分类决定时间轴上显示的图标。")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(3)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            Spacer().frame(height: 16)
            HStack(spacing: 8) {
                if !isNew {
                    Button(action: onDelete) {
                        Text("删除")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color(hex: 0xE05656))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color(hex: 0xE05656).opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Button(action: onDismiss) {
                    Text("取消")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.palette.deep)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                Button {
                    let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty {
                        onSave(ActivityCard(main: clean, cat: cat, period: period, subs: card?.subs ?? []))
                    }
                } label: {
                    Text("保存")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func optionChip(label: String, selected: Bool, icon: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    MaterialIcon(name: icon, size: 12)
                        .foregroundStyle(selected ? theme.palette.primary : theme.palette.muted)
                }
                Text(label)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? theme.palette.primary : Color(hex: 0x66606E))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(selected ? theme.palette.primary.opacity(0.12) : theme.palette.bg, in: Capsule())
            .overlay(
                Capsule().stroke(selected ? theme.palette.primary : theme.palette.primary.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
