import SwiftUI

/// 互动模块（移植自 Android ui/screens/InteractionScreen.kt + data/InteractionStore.kt）。
/// 负责互动库管理（提醒 / 选项提问 / 填写提问）、搜索、筛选、制作 / 编辑 / 删除、互动统计；
/// 互动触发引擎与聊天里的互动卡片在后续阶段接入。
struct InteractionScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = InteractionStore.shared
    let onBack: () -> Void

    @State private var loaded = false
    @State private var appliedDemo = false
    @State private var filter = "all"
    @State private var creating = false
    @State private var editing: Interaction?
    @State private var deleting: Interaction?
    @State private var showStats = false
    @State private var showSearch = false
    @State private var query = ""

    private var items: [Interaction] { store.items }

    private var filtered: [Interaction] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { item in
            let kindLabel = item.kind == "reminder" ? "提醒" : (item.kind == "choice" ? "选项提问" : "填写提问")
            let matchesFilter: Bool
            switch filter {
            case "reminder": matchesFilter = item.kind == "reminder"
            case "choice": matchesFilter = item.kind == "choice"
            case "fill": matchesFilter = item.kind == "fill"
            default: matchesFilter = true
            }
            if !matchesFilter { return false }
            if q.isEmpty { return true }
            if item.title.localizedCaseInsensitiveContains(q) { return true }
            if item.content.localizedCaseInsensitiveContains(q) { return true }
            if item.options.contains(where: { $0.localizedCaseInsensitiveContains(q) }) { return true }
            return kindLabel.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if showSearch {
                    searchRow
                }
                filterRow
                ScrollView {
                    LazyVStack(spacing: 0) {
                        Text("联系人会在固定时间有概率弹出提醒卡片或向你提问；也可以制作自己的选项提问和填写提问。")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.palette.deep)
                            .lineSpacing(5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .padding(.vertical, 4)
                        if filtered.isEmpty {
                            Text(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "这里还没有互动" : "没有找到相关互动")
                                .font(.system(size: 13))
                                .foregroundStyle(theme.palette.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 30)
                        } else {
                            ForEach(filtered) { item in
                                InteractionLibraryCard(item: item) {
                                    editing = item
                                }
                                .padding(.bottom, 8)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
                .scrollIndicators(.hidden)
                bottomButton
            }

            if creating {
                CardDialogContainer(maxHeight: 640, onDismiss: { creating = false }) {
                    InteractionEditorCard(
                        initial: nil,
                        onDismiss: { creating = false },
                        onSave: { updated in
                            store.add(updated)
                            creating = false
                        },
                        onDeleteRequest: nil
                    )
                }
                .zIndex(3)
            }

            if let item = editing {
                CardDialogContainer(maxHeight: 640, onDismiss: { editing = nil }) {
                    InteractionEditorCard(
                        initial: item,
                        onDismiss: { editing = nil },
                        onSave: { updated in
                            store.update(updated)
                            editing = nil
                        },
                        onDeleteRequest: { deleting = item }
                    )
                }
                .zIndex(4)
            }

            if let item = deleting {
                CardDialogContainer(onDismiss: { deleting = nil }) {
                    ConfirmCardView(
                        title: "删除互动",
                        text: "确定删除「\(String(item.content.prefix(20)))」这条互动吗？",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            store.delete(item.id)
                            deleting = nil
                            editing = nil
                        },
                        onDismiss: { deleting = nil }
                    )
                }
                .zIndex(5)
            }

            if showStats {
                CardDialogContainer(maxHeight: 640, onDismiss: { showStats = false }) {
                    InteractionStatsCard(store: store, onDismiss: { showStats = false })
                }
                .zIndex(4)
            }
        }
        .onAppear {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
            }
            if !appliedDemo {
                appliedDemo = true
                switch AppEnvironment.demoMode {
                case "interaction-stats":
                    showStats = true
                case "interaction-editor":
                    creating = true
                case "interaction-edit":
                    editing = store.items.first
                case "interaction-search":
                    showSearch = true
                default:
                    break
                }
            }
        }
    }

    private var topBar: some View {
        ZStack {
            HStack(spacing: 6) {
                Button(action: onBack) {
                    MaterialIcon(name: "ic_chevron_left", size: 24)
                        .foregroundStyle(theme.palette.deep)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                Button {
                    showSearch.toggle()
                    if !showSearch { query = "" }
                } label: {
                    MaterialIcon(name: "ic_search", size: 17)
                        .foregroundStyle(theme.palette.deep)
                        .frame(width: 28, height: 28)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                Button {
                    creating = true
                } label: {
                    Text("制作")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            Text("互动")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .frame(height: 52)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var searchRow: some View {
        HStack(spacing: 0) {
            MaterialIcon(name: "ic_search", size: 16)
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(width: 6)
            TextField(
                "",
                text: Binding(get: { query }, set: { query = String($0.prefix(40)) }),
                prompt: Text("搜索互动标题、内容或选项…").foregroundStyle(theme.palette.muted.opacity(0.7))
            )
            .font(.system(size: 12.5))
            .foregroundStyle(theme.palette.text)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    MaterialIcon(name: "ic_close", size: 18)
                        .foregroundStyle(theme.palette.muted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.palette.primary.opacity(0.25), lineWidth: 1)
        )
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
    }

    private var filterRow: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    filterChip("all", "全部 \(items.count)")
                    filterChip("reminder", "提醒 \(items.filter { $0.kind == "reminder" }.count)")
                    filterChip("choice", "选项提问 \(items.filter { $0.kind == "choice" }.count)")
                    filterChip("fill", "填写提问 \(items.filter { $0.kind == "fill" }.count)")
                }
            }
            Button {
                showStats = true
            } label: {
                MaterialIcon(name: "ic_bar_chart", size: 16)
                    .foregroundStyle(theme.palette.primary)
                    .frame(width: 28, height: 28)
                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
    }

    private func filterChip(_ key: String, _ label: String) -> some View {
        let active = filter == key
        return Button {
            filter = key
        } label: {
            Text(label)
                .font(.system(size: 11.5, weight: active ? .medium : .regular))
                .foregroundStyle(active ? Color.white : theme.palette.muted)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(active ? theme.palette.primary : theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var bottomButton: some View {
        Button {
            creating = true
        } label: {
            Text("＋ 制作互动")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(theme.palette.bg.ignoresSafeArea(edges: .bottom))
    }
}

// MARK: - 互动卡片

private struct InteractionLibraryCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let item: Interaction
    let onClick: () -> Void

    var body: some View {
        let accent: Color = item.kind == "reminder" ? Color(hex: 0x4AA8D8) : (item.kind == "choice" ? theme.palette.primary : Color(hex: 0xE0A050))
        let label = item.kind == "reminder" ? "提醒" : (item.kind == "choice" ? "选项提问" : "填写提问")
        let icon = item.kind == "reminder" ? "ic_notifications" : (item.kind == "choice" ? "ic_touch_app" : "ic_help_outline")
        Button(action: onClick) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(accent.opacity(0.14))
                            .frame(width: 28, height: 28)
                        MaterialIcon(name: icon, size: 16)
                            .foregroundStyle(accent)
                    }
                    Spacer().frame(width: 8)
                    Text(label)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    Spacer()
                    Text(item.timeWindowLabel)
                        .font(.system(size: 9.5))
                        .foregroundStyle(theme.palette.muted)
                    Spacer().frame(width: 4)
                    MaterialIcon(name: "ic_edit", size: 14)
                        .foregroundStyle(theme.palette.muted)
                }
                if !item.title.isEmpty {
                    Spacer().frame(height: 7)
                    Text(item.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                        .lineLimit(1)
                        .multilineTextAlignment(.leading)
                }
                Spacer().frame(height: 4)
                Text(item.content)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.text)
                    .lineSpacing(6.5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if item.kind == "choice" && !item.options.isEmpty {
                    Spacer().frame(height: 8)
                    Text("选项：" + item.options.joined(separator: "  /  "))
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                        .lineSpacing(5.5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !item.enabled {
                    Spacer().frame(height: 6)
                    Text("已停用")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(hex: 0xE05555))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 制作 / 编辑互动弹窗

private struct InteractionEditorCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let initial: Interaction?
    let onDismiss: () -> Void
    let onSave: (Interaction) -> Void
    let onDeleteRequest: (() -> Void)?

    @State private var kind: String
    @State private var title: String
    @State private var content: String
    @State private var optionsText: String
    @State private var startText: String
    @State private var endText: String
    @State private var enabled: Bool
    @State private var error: String = ""

    init(initial: Interaction?, onDismiss: @escaping () -> Void, onSave: @escaping (Interaction) -> Void, onDeleteRequest: (() -> Void)?) {
        self.initial = initial
        self.onDismiss = onDismiss
        self.onSave = onSave
        self.onDeleteRequest = onDeleteRequest
        _kind = State(initialValue: initial?.kind ?? "choice")
        _title = State(initialValue: initial?.title ?? "")
        _content = State(initialValue: initial?.content ?? "")
        _optionsText = State(initialValue: (initial?.options ?? []).joined(separator: "\n"))
        let startInit: String
        if let initial, initial.startMinute >= 0 {
            startInit = formatInteractionMinute(initial.startMinute)
        } else {
            startInit = ""
        }
        _startText = State(initialValue: startInit)
        let endInit: String
        if let initial, initial.endMinute >= 0 {
            endInit = formatInteractionMinute(initial.endMinute)
        } else {
            endInit = ""
        }
        _endText = State(initialValue: endInit)
        _enabled = State(initialValue: initial?.enabled ?? true)
    }

    private var titlePlaceholder: String {
        if kind == "reminder" { return "例如：该睡觉啦" }
        if kind == "choice" { return "例如：想问问你" }
        return "例如：想听听你的答案"
    }

    private var contentPlaceholder: String {
        if kind == "reminder" { return "例如：已经很晚了，快去睡觉吧" }
        if kind == "choice" { return "例如：我今天有个聚会，帮我选一条领带" }
        return "例如：今天有什么让你开心的小事？"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(initial == nil ? "制作互动" : "编辑互动")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                Button(action: onDismiss) {
                    MaterialIcon(name: "ic_close", size: 22)
                        .foregroundStyle(theme.palette.muted)
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 12)

            Text("互动类型")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 6)
            HStack(spacing: 6) {
                ForEach(["reminder", "choice", "fill"], id: \.self) { key in
                    let label = key == "reminder" ? "提醒" : (key == "choice" ? "选项提问" : "填写提问")
                    let active = kind == key
                    Button {
                        kind = key
                        error = ""
                    } label: {
                        Text(label)
                            .font(.system(size: 12, weight: active ? .medium : .regular))
                            .foregroundStyle(active ? Color.white : theme.palette.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(active ? theme.palette.primary : theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer().frame(height: 12)

            Text("标题")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 5)
            InteractionTextField(value: $title, placeholder: titlePlaceholder, maxLength: 40)
                .onChange(of: title) { _, _ in error = "" }
            Spacer().frame(height: 10)

            Text(kind == "reminder" ? "提醒内容" : "问题内容")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 5)
            InteractionTextField(value: $content, placeholder: contentPlaceholder, maxLength: 200, minHeight: 76)
                .onChange(of: content) { _, _ in error = "" }

            if kind == "choice" {
                Spacer().frame(height: 10)
                Text("选项（每行一个，至少两个）")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                Spacer().frame(height: 5)
                InteractionTextField(value: $optionsText, placeholder: "例如：\n蓝色\n藏青\n黑色\n红色", maxLength: 300, minHeight: 86)
                    .onChange(of: optionsText) { _, _ in error = "" }
            }

            Spacer().frame(height: 10)
            Text("固定时间（可选，HH:mm）")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 5)
            HStack(spacing: 8) {
                InteractionTextField(value: $startText, placeholder: "开始 22:30", maxLength: 5)
                    .onChange(of: startText) { _, _ in error = "" }
                InteractionTextField(value: $endText, placeholder: "结束 23:30", maxLength: 5)
                    .onChange(of: endText) { _, _ in error = "" }
            }
            Spacer().frame(height: 4)
            Text("留空表示全天都会触发；结束时间早于开始时间表示跨午夜。")
                .font(.system(size: 9.5))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(4)

            Spacer().frame(height: 10)
            Button {
                enabled.toggle()
            } label: {
                HStack(spacing: 0) {
                    Text("启用该互动")
                        .font(.system(size: 12.5))
                        .foregroundStyle(theme.palette.text)
                    Spacer()
                    ZStack {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(enabled ? theme.palette.primary : Color.clear)
                            .frame(width: 20, height: 20)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .stroke(enabled ? theme.palette.primary : theme.palette.muted.opacity(0.7), lineWidth: 1.5)
                            .frame(width: 20, height: 20)
                        if enabled {
                            Text("✓")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)

            if !error.isEmpty {
                Spacer().frame(height: 8)
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(Color(hex: 0xE05555))
            }
            Spacer().frame(height: 12)
            HStack(spacing: 8) {
                if initial != nil && onDeleteRequest != nil {
                    dialogAction("删除", primary: false, danger: true) { onDeleteRequest?() }
                }
                dialogAction("取消", primary: false) { onDismiss() }
                dialogAction(initial == nil ? "制作" : "保存", primary: true) { submit() }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dialogAction(_ text: String, primary: Bool, danger: Bool = false, onClick: @escaping () -> Void) -> some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(danger ? Color(hex: 0xE05555) : (primary ? Color.white : theme.palette.muted))
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(
                    danger ? Color(hex: 0xFBE9E9) : (primary ? theme.palette.primary : theme.palette.bg),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
        }
        .buttonStyle(.plain)
    }

    private func submit() {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        var seen = Set<String>()
        var options: [String] = []
        for raw in optionsText.components(separatedBy: .newlines) {
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty && seen.insert(value).inserted {
                options.append(value)
            }
        }
        let startHas = !startText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let endHas = !endText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        if cleanTitle.isEmpty {
            error = "请填写标题"
            return
        }
        if cleanContent.isEmpty {
            error = "请填写内容或问题"
            return
        }
        if kind == "choice" && options.count < 2 {
            error = "选项提问至少需要两个选项"
            return
        }
        if startHas != endHas {
            error = "开始时间和结束时间需要同时填写或同时留空"
            return
        }
        let start = startHas ? parseInteractionMinute(startText) : -1
        let end = endHas ? parseInteractionMinute(endText) : -1
        if startHas && (start == nil || end == nil) {
            error = "时间格式应为 HH:mm，例如 22:30"
            return
        }
        error = ""
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        onSave(Interaction(
            id: initial?.id ?? "user_\(String(nowMs, radix: 36))",
            kind: kind,
            title: cleanTitle,
            content: cleanContent,
            options: kind == "choice" ? options : [],
            startMinute: start ?? -1,
            endMinute: end ?? -1,
            enabled: enabled
        ))
    }
}

private struct InteractionTextField: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var value: String
    let placeholder: String
    let maxLength: Int
    var minHeight: CGFloat = 0

    var body: some View {
        TextField(
            "",
            text: Binding(get: { value }, set: { value = String($0.prefix(maxLength)) }),
            prompt: Text(placeholder).foregroundStyle(theme.palette.muted.opacity(0.65)),
            axis: .vertical
        )
        .font(.system(size: 13))
        .foregroundStyle(theme.palette.text)
        .lineSpacing(6)
        .frame(maxWidth: .infinity, minHeight: minHeight > 0 ? minHeight : nil, alignment: .topLeading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color(hex: 0xD0D0D0), lineWidth: 0.8)
        )
    }
}

// MARK: - 互动统计弹窗

private struct InteractionContactStat: Identifiable {
    let contactId: Int64
    let contactName: String
    let total: Int
    let items: [InteractionUsage]
    var id: Int64 { contactId }
}

private struct InteractionStatsCard: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject var store: InteractionStore
    let onDismiss: () -> Void

    private var grouped: [InteractionContactStat] {
        let byContact = Dictionary(grouping: store.usage, by: { $0.contactId })
        return byContact.map { contactId, list in
            let sorted = list.sorted { a, b in
                if a.count != b.count { return a.count > b.count }
                return a.lastTimestamp > b.lastTimestamp
            }
            let name = sorted.first?.contactName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return InteractionContactStat(
                contactId: contactId,
                contactName: name.isEmpty ? "联系人 \(contactId)" : name,
                total: list.reduce(0) { $0 + $1.count },
                items: sorted
            )
        }
        .sorted { $0.total > $1.total }
    }

    private func usageLabel(_ item: InteractionUsage) -> String {
        let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if item.kind == "reminder" {
            return !title.isEmpty ? title : (!content.isEmpty ? content : "提醒")
        }
        return !content.isEmpty ? content : (!title.isEmpty ? title : "互动")
    }

    var body: some View {
        let stats = grouped
        let answerCounts = Dictionary(grouping: store.responses, by: { $0.contactId }).mapValues { $0.count }
        let totalUsage = store.usage.reduce(0) { $0 + $1.count }
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("互动统计")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                Button(action: onDismiss) {
                    MaterialIcon(name: "ic_close", size: 22)
                        .foregroundStyle(theme.palette.muted)
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 3)
            Text("累计触发 \(totalUsage) 次 · 已回应 \(store.responses.count) 次")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 12)
            if stats.isEmpty {
                Text("还没有联系人触发过互动")
                    .font(.system(size: 12.5))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
            } else {
                ForEach(stats) { stat in
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(stat.contactName)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(theme.palette.text)
                            Spacer()
                            Text("共 \(stat.total) 次")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(theme.palette.primary)
                        }
                        if let top = stat.items.first {
                            Spacer().frame(height: 5)
                            Text("最常用：\(usageLabel(top))（\(top.count) 次）")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(theme.palette.deep)
                                .lineSpacing(5.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if stat.items.count > 1 {
                            Spacer().frame(height: 4)
                            ForEach(Array(stat.items.dropFirst().prefix(3).enumerated()), id: \.offset) { _, item in
                                HStack(spacing: 6) {
                                    Text("· \(usageLabel(item))")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(theme.palette.muted)
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text("\(item.count) 次")
                                        .font(.system(size: 10))
                                        .foregroundStyle(theme.palette.muted)
                                }
                                .padding(.vertical, 1)
                            }
                        }
                        Spacer().frame(height: 4)
                        Text("已回应 \(answerCounts[stat.contactId] ?? 0) 次")
                            .font(.system(size: 10))
                            .foregroundStyle(theme.palette.muted)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.bottom, 8)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
