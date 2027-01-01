import SwiftUI

private let todoPriorityLabels = ["无", "低", "中", "高", "紧急"]

/// 待办模块（移植自 Android 版 ui/screens/TodoScreen.kt + TodoStore.kt + ReminderCardStore.kt）。
struct TodoScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = TodoStore.shared
    @ObservedObject private var reminderStore = ReminderCardStore.shared

    let contacts: [Contact]
    let onBack: () -> Void

    @State private var loaded = false
    @State private var appliedDemo = false
    @State private var filter = "pending"
    @State private var now = ChatStore.nowMs()

    @State private var editorOpen = false
    @State private var editingItem: TodoItem?
    @State private var editorDeadline: Int64 = 0
    @State private var editorContact = ""
    @State private var showDeadlinePicker = false
    @State private var showContactPicker = false

    @State private var deletingItem: TodoItem?
    @State private var showReminderInfo = false
    @State private var completingItem: TodoItem?
    @State private var completionCelebration = ""
    @State private var failPromptItem: TodoItem?
    @State private var failPromptDismissed: Set<Int64> = []

    @State private var selecting = false
    @State private var selectedIds: Set<Int64> = []
    @State private var confirmBatchDelete = false
    @State private var confirmClearAll = false
    @State private var swipedId: Int64?

    private var items: [TodoItem] { store.items }

    private var priorityColors: [Color] {
        [theme.palette.purpleMuted, Color(hex: 0x5CB85C), Color(hex: 0xF0A030), Color(hex: 0xE55A5A), Color(hex: 0x7B5EA7)]
    }

    private var pickableContacts: [Contact] {
        var seen = Set<Int64>()
        return contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" && seen.insert($0.id).inserted }
    }

    private var filtered: [TodoItem] {
        let base: [TodoItem]
        switch filter {
        case "pending": base = items.filter { !$0.done && !$0.isOverdue(now: now) }
        case "done": base = items.filter { $0.done }
        case "failed": base = items.filter { $0.isOverdue(now: now) }
        default: base = items
        }
        switch filter {
        case "pending":
            return base.sorted { a, b in
                let ah = a.deadlineAt > 0 ? a.deadlineAt : Int64.max
                let bh = b.deadlineAt > 0 ? b.deadlineAt : Int64.max
                if ah != bh { return ah < bh }
                return a.createdAt > b.createdAt
            }
        case "failed":
            return base.sorted { $0.deadlineAt < $1.deadlineAt }
        case "done":
            return base.sorted { a, b in
                let at = a.completedAt > 0 ? a.completedAt : a.createdAt
                let bt = b.completedAt > 0 ? b.completedAt : b.createdAt
                return at > bt
            }
        default:
            return base.sorted { a, b in
                if a.done != b.done { return !a.done }
                let ah = a.deadlineAt > 0 ? a.deadlineAt : Int64.max
                let bh = b.deadlineAt > 0 ? b.deadlineAt : Int64.max
                if ah != bh { return ah < bh }
                return a.createdAt > b.createdAt
            }
        }
    }

    private var overdueMissingReason: [TodoItem] {
        items.filter { $0.isOverdue(now: now) && $0.failReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !failPromptDismissed.contains($0.id) }
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                if selecting {
                    selectionBar
                } else {
                    filterBar
                }
                if filtered.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(filtered) { item in
                                TodoRowView(
                                    item: item,
                                    now: now,
                                    priorityColor: priorityColors[min(max(item.priority, 0), 4)],
                                    overdue: item.isOverdue(now: now),
                                    selecting: selecting,
                                    selected: selectedIds.contains(item.id),
                                    swiped: swipedId == item.id,
                                    onSwipeOpen: { swipedId = item.id },
                                    onSwipeClose: { if swipedId == item.id { swipedId = nil } },
                                    onToggleCircle: {
                                        if selecting {
                                            toggleSelect(item.id)
                                        } else {
                                            toggleDone(item)
                                        }
                                    },
                                    onLongPress: {
                                        if !selecting {
                                            selecting = true
                                            selectedIds = [item.id]
                                        }
                                    },
                                    onRowTap: {
                                        if selecting {
                                            toggleSelect(item.id)
                                        } else {
                                            openEditor(item)
                                        }
                                    },
                                    onEdit: {
                                        swipedId = nil
                                        openEditor(item)
                                    },
                                    onDelete: {
                                        swipedId = nil
                                        deletingItem = item
                                    },
                                    onFailedClick: {
                                        failPromptItem = item
                                    }
                                )
                            }
                            Spacer().frame(height: 100)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                    }
                }
            }

            // 右下角添加按钮
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        openEditor(nil)
                    } label: {
                        MaterialIcon(name: "ic_add", size: 26)
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(theme.palette.primary, in: Circle())
                            .shadow(color: Color.black.opacity(0.22), radius: 6, x: 0, y: 3)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 20)
                    .padding(.bottom, 28)
                }
            }

            overlays
        }
        .task {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
            }
            if !appliedDemo {
                appliedDemo = true
                switch AppEnvironment.demoMode {
                case "todo-editor":
                    openEditor(nil)
                case "todo-reminder":
                    showReminderInfo = true
                default:
                    break
                }
            }
            promptOverdueIfNeeded()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                now = ChatStore.nowMs()
                promptOverdueIfNeeded()
            }
        }
    }

    // MARK: - 顶栏 / 筛选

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
                HStack(spacing: 6) {
                    if !selecting {
                        TodoHeaderButton(text: "多选", icon: "ic_check_circle_outline") {
                            selecting = true
                            selectedIds = []
                            swipedId = nil
                        }
                    }
                    TodoHeaderButton(text: "提醒字卡", icon: "ic_event") {
                        showReminderInfo = true
                    }
                }
            }
            Text("待办")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .padding(.horizontal, 4)
        .frame(height: 52)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var selectionBar: some View {
        let inFilterIds = filtered.map { $0.id }
        let allSelected = !inFilterIds.isEmpty && inFilterIds.allSatisfy { selectedIds.contains($0) }
        return HStack(spacing: 6) {
            Text("已选 \(selectedIds.count)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.palette.text)
            Spacer()
            TodoSelectAction(text: "全选", active: true, danger: false) {
                selectedIds = allSelected ? [] : Set(inFilterIds)
            }
            TodoSelectAction(text: "删除", active: !selectedIds.isEmpty, danger: true) {
                confirmBatchDelete = true
            }
            TodoSelectAction(text: "清空全部", active: !items.isEmpty, danger: true) {
                confirmClearAll = true
            }
            TodoSelectAction(text: "取消", active: true, danger: false) {
                selecting = false
                selectedIds = []
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(theme.palette.surface)
    }

    private var filterBar: some View {
        HStack(spacing: 0) {
            TodoFilterTab(label: "全部", selected: filter == "all") { filter = "all" }
            TodoFilterTab(label: "未完成", selected: filter == "pending") { filter = "pending" }
            TodoFilterTab(label: "已完成", selected: filter == "done") { filter = "done" }
            TodoFilterTab(label: "失败", selected: filter == "failed") { filter = "failed" }
        }
        .padding(.horizontal, 12)
        .background(theme.palette.surface)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Text("✓")
                .font(.system(size: 42, weight: .regular))
                .foregroundStyle(theme.palette.primary.opacity(0.35))
            Text(emptyText)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.muted)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyText: String {
        switch filter {
        case "pending": return "没有未完成的待办"
        case "done": return "还没有完成的待办"
        case "failed": return "没有过期未完成的待办"
        default: return "暂无待办事项"
        }
    }

    // MARK: - 弹窗

    @ViewBuilder
    private var overlays: some View {
        if editorOpen {
            CardDialogContainer(onDismiss: { closeEditor() }) {
                TodoEditorCard(
                    item: editingItem,
                    deadlineAt: $editorDeadline,
                    contactName: $editorContact,
                    onPickDeadline: { showDeadlinePicker = true },
                    onPickContact: { showContactPicker = true },
                    onSave: { updated in
                        saveFromEditor(updated)
                    },
                    onDismiss: { closeEditor() }
                )
            }
            .zIndex(3)
        }

        if showDeadlinePicker {
            CardDialogContainer(onDismiss: { showDeadlinePicker = false }) {
                TodoDeadlineCard(initialDeadline: editorDeadline) { value in
                    editorDeadline = value
                    showDeadlinePicker = false
                } onDismiss: {
                    showDeadlinePicker = false
                }
            }
            .zIndex(5)
        }

        if showContactPicker {
            CardDialogContainer(maxHeight: 460, onDismiss: { showContactPicker = false }) {
                TodoContactCard(
                    contacts: pickableContacts,
                    selectedName: editorContact,
                    onSelect: { contact in
                        editorContact = contact?.name ?? ""
                        showContactPicker = false
                    },
                    onDismiss: { showContactPicker = false }
                )
            }
            .zIndex(5)
        }

        if let target = deletingItem {
            CardDialogContainer(onDismiss: { deletingItem = nil }) {
                ConfirmCardView(
                    title: "删除待办",
                    text: "确定要删除「\(target.text)」吗？",
                    confirmText: "删除",
                    danger: true,
                    onConfirm: {
                        store.saveAll(items.filter { $0.id != target.id })
                        selectedIds.remove(target.id)
                        swipedId = nil
                        deletingItem = nil
                    },
                    onDismiss: { deletingItem = nil }
                )
            }
            .zIndex(4)
        }

        if confirmBatchDelete {
            CardDialogContainer(onDismiss: { confirmBatchDelete = false }) {
                ConfirmCardView(
                    title: "删除选中的待办",
                    text: "确定删除选中的 \(selectedIds.count) 条待办吗？删除后无法恢复。",
                    confirmText: "删除",
                    danger: true,
                    onConfirm: {
                        let ids = selectedIds
                        store.saveAll(items.filter { !ids.contains($0.id) })
                        selectedIds = []
                        selecting = false
                        swipedId = nil
                        confirmBatchDelete = false
                    },
                    onDismiss: { confirmBatchDelete = false }
                )
            }
            .zIndex(6)
        }

        if confirmClearAll {
            CardDialogContainer(onDismiss: { confirmClearAll = false }) {
                ConfirmCardView(
                    title: "清空全部待办",
                    text: "会删除所有待办（共 \(items.count) 条），无法恢复。",
                    confirmText: "清空",
                    danger: true,
                    onConfirm: {
                        store.saveAll([])
                        selectedIds = []
                        selecting = false
                        swipedId = nil
                        confirmClearAll = false
                    },
                    onDismiss: { confirmClearAll = false }
                )
            }
            .zIndex(6)
        }

        if let item = completingItem {
            CardDialogContainer(onDismiss: { completingItem = nil }) {
                TodoCompleteCard(
                    item: item,
                    celebration: completionCelebration,
                    onSave: { note in
                        let trimmed = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
                        store.saveAll(items.map { current in
                            if current.id == item.id {
                                var copy = current
                                copy.completeNote = trimmed
                                return copy
                            }
                            return current
                        })
                        completingItem = nil
                    },
                    onDismiss: { completingItem = nil }
                )
            }
            .zIndex(4)
        }

        if let target = failPromptItem {
            CardDialogContainer(onDismiss: { dismissFailPromptLater(target) }) {
                TodoFailReasonCard(
                    item: target,
                    onDismissLater: { dismissFailPromptLater(target) },
                    onSave: { reason in
                        let trimmed = String(reason.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
                        store.saveAll(items.map { current in
                            if current.id == target.id {
                                var copy = current
                                copy.failReason = trimmed
                                return copy
                            }
                            return current
                        })
                        failPromptItem = nil
                        promptOverdueIfNeeded()
                    }
                )
            }
            .zIndex(4)
        }

        if showReminderInfo {
            ReminderCardsPage(contacts: pickableContacts, onDismiss: { showReminderInfo = false })
                .zIndex(7)
        }
    }

    // MARK: - 逻辑

    private func openEditor(_ item: TodoItem?) {
        editingItem = item
        editorDeadline = item?.deadlineAt ?? 0
        editorContact = item?.contactName ?? ""
        editorOpen = true
    }

    private func closeEditor() {
        editorOpen = false
        editingItem = nil
        showDeadlinePicker = false
        showContactPicker = false
    }

    private func saveFromEditor(_ updated: TodoItem) {
        if editingItem == nil {
            store.saveAll([updated] + items)
        } else {
            store.saveAll(items.map { $0.id == updated.id ? updated : $0 })
        }
        closeEditor()
        promptOverdueIfNeeded()
    }

    private func toggleSelect(_ id: Int64) {
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
    }

    private func toggleDone(_ item: TodoItem) {
        if item.done {
            store.saveAll(items.map { current in
                if current.id == item.id {
                    var copy = current
                    copy.done = false
                    copy.completedAt = 0
                    copy.completeNote = ""
                    return copy
                }
                return current
            })
        } else {
            let completedAt = ChatStore.nowMs()
            var copy = item
            copy.done = true
            copy.completedAt = completedAt
            store.saveAll(items.map { $0.id == item.id ? copy : $0 })
            completionCelebration = reminderStore.randomCelebration(item.contactName.isEmpty ? nil : item.contactName) ?? "又完成一件事，真棒～"
            completingItem = copy
        }
    }

    private func promptOverdueIfNeeded() {
        guard failPromptItem == nil, let target = overdueMissingReason.first else { return }
        failPromptItem = target
    }

    private func dismissFailPromptLater(_ target: TodoItem) {
        failPromptDismissed.formUnion(overdueMissingReason.map { $0.id })
        failPromptDismissed.insert(target.id)
        failPromptItem = nil
        promptOverdueIfNeeded()
    }
}

// MARK: - 小按钮 / 标签

private struct TodoHeaderButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                MaterialIcon(name: icon, size: 12)
                Text(text).font(.system(size: 11))
            }
            .foregroundStyle(theme.palette.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct TodoSelectAction: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let active: Bool
    let danger: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(!active ? theme.palette.muted : (danger ? Color(hex: 0xE05555) : theme.palette.deep))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    !active ? Color(hex: 0xF3F3F3) : (danger ? Color(hex: 0xFDECEC) : theme.palette.soft),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .disabled(!active)
    }
}

private struct TodoFilterTab: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(label)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? theme.palette.primary : theme.palette.muted)
                Rectangle()
                    .fill(selected ? theme.palette.primary : Color.clear)
                    .frame(width: 20, height: 2)
                    .clipShape(RoundedRectangle(cornerRadius: 1))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 待办行（左滑 编辑 / 删除）

private struct TodoRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let item: TodoItem
    let now: Int64
    let priorityColor: Color
    let overdue: Bool
    let selecting: Bool
    let selected: Bool
    let swiped: Bool
    let onSwipeOpen: () -> Void
    let onSwipeClose: () -> Void
    let onToggleCircle: () -> Void
    let onLongPress: () -> Void
    let onRowTap: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onFailedClick: () -> Void

    @State private var offset: CGFloat = 0
    private let actionWidth: CGFloat = 72
    private var maxOffset: CGFloat { -actionWidth * 2 }

    var body: some View {
        rowContent
            .background(alignment: .trailing) {
                HStack(spacing: 0) {
                    Button(action: onEdit) {
                        Text("编辑")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: actionWidth)
                            .frame(maxHeight: .infinity)
                            .background(theme.palette.primary)
                    }
                    .buttonStyle(.plain)
                    Button(action: onDelete) {
                        Text("删除")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: actionWidth)
                            .frame(maxHeight: .infinity)
                            .background(Color(hex: 0xE05555))
                    }
                    .buttonStyle(.plain)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .offset(x: offset)
            .contentShape(Rectangle())
            .onTapGesture {
                if swiped || offset != 0 {
                    onSwipeClose()
                } else {
                    onRowTap()
                }
            }
            .onLongPressGesture(perform: onLongPress)
            .gesture(
                DragGesture(minimumDistance: 14)
                    .onChanged { value in
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        let base: CGFloat = swiped ? maxOffset : 0
                        offset = min(0, max(maxOffset, base + value.translation.width))
                    }
                    .onEnded { value in
                        let base: CGFloat = swiped ? maxOffset : 0
                        let projected = base + value.translation.width
                        if projected < maxOffset / 2 {
                            withAnimation(.easeOut(duration: 0.2)) { offset = maxOffset }
                            onSwipeOpen()
                        } else {
                            withAnimation(.easeOut(duration: 0.2)) { offset = 0 }
                            onSwipeClose()
                        }
                    }
            )
            .onAppear { offset = swiped ? maxOffset : 0 }
            .onChange(of: swiped) { _, newValue in
                withAnimation(.easeOut(duration: 0.2)) {
                    offset = newValue ? maxOffset : 0
                }
            }
    }

    private var circleDone: Bool { selecting ? selected : item.done }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 0) {
            Button(action: onToggleCircle) {
                ZStack {
                    Circle()
                        .fill(circleDone ? theme.palette.primary : Color.clear)
                    Circle()
                        .stroke(
                            circleDone ? theme.palette.primary : (overdue ? Color(hex: 0xE06060) : theme.palette.purpleMuted),
                            lineWidth: 2
                        )
                    if circleDone {
                        Text("✓")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 20, height: 20)
                .frame(width: 30, height: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.text)
                    .font(.system(size: 14))
                    .foregroundStyle(item.done ? Color(hex: 0xBBBBBB) : theme.palette.text)
                    .strikethrough(item.done, color: Color(hex: 0xBBBBBB))
                    .lineSpacing(3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 5) {
                    statusTag
                    if !item.contactName.isEmpty {
                        Text(item.contactName)
                            .font(.system(size: 10))
                            .foregroundStyle(theme.palette.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }

                if !item.notes.isEmpty {
                    Text("备注：\(item.notes)")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                if item.done && !item.completeNote.isEmpty {
                    Text("完成感想：\(item.completeNote)")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.deep)
                        .lineSpacing(3)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
                if overdue {
                    Button(action: onFailedClick) {
                        Text(item.failReason.isEmpty ? "还没有填写未完成的原因，点这里填写" : "未完成原因：\(item.failReason)")
                            .font(.system(size: 11))
                            .foregroundStyle(item.failReason.isEmpty ? Color(hex: 0xD9534F) : Color(hex: 0x8A6A4A))
                            .lineSpacing(3)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .padding(.vertical, 1)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.leading, 10)

            Spacer().frame(width: 6)
            Circle()
                .fill(priorityColor)
                .frame(width: 10, height: 10)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(selecting && selected ? theme.palette.soft.opacity(0.6) : Color.white)
    }

    @ViewBuilder
    private var statusTag: some View {
        if overdue {
            TodoTagView(text: "已过期", background: Color(hex: 0xFDECEC), contentColor: Color(hex: 0xD9534F))
        } else if item.done {
            TodoTagView(
                text: item.completedOnTime ? "按时完成" : "延迟完成",
                background: item.completedOnTime ? Color(hex: 0xEAF5EC) : Color(hex: 0xF3F0F8),
                contentColor: item.completedOnTime ? Color(hex: 0x3F8F6B) : theme.palette.muted
            )
        } else if item.hasDeadline {
            let left = item.deadlineAt - now
            let soon = left >= 0 && left <= 3_600_000
            TodoTagView(
                text: "截止 \(TodoDeadlines.formatShort(item.deadlineAt, now: now))",
                background: soon ? Color(hex: 0xFFF4E5) : theme.palette.soft,
                contentColor: soon ? Color(hex: 0xC77A1E) : theme.palette.deep
            )
        } else {
            TodoTagView(text: "不限时间", background: theme.palette.bg, contentColor: theme.palette.muted)
        }
    }
}

private struct TodoTagView: View {
    let text: String
    let background: Color
    let contentColor: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9.5, weight: .medium))
            .foregroundStyle(contentColor)
            .lineLimit(1)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(background, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

// MARK: - 添加 / 编辑待办

private struct TodoEditorCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let item: TodoItem?
    @Binding var deadlineAt: Int64
    @Binding var contactName: String
    let onPickDeadline: () -> Void
    let onPickContact: () -> Void
    let onSave: (TodoItem) -> Void
    let onDismiss: () -> Void

    @State private var text: String
    @State private var notes: String
    @State private var priority: Int

    init(
        item: TodoItem?,
        deadlineAt: Binding<Int64>,
        contactName: Binding<String>,
        onPickDeadline: @escaping () -> Void,
        onPickContact: @escaping () -> Void,
        onSave: @escaping (TodoItem) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.item = item
        _deadlineAt = deadlineAt
        _contactName = contactName
        self.onPickDeadline = onPickDeadline
        self.onPickContact = onPickContact
        self.onSave = onSave
        self.onDismiss = onDismiss
        _text = State(initialValue: item?.text ?? "")
        _notes = State(initialValue: item?.notes ?? "")
        _priority = State(initialValue: item?.priority ?? 0)
    }

    private var priorityColors: [Color] {
        [theme.palette.purpleMuted, Color(hex: 0x5CB85C), Color(hex: 0xF0A030), Color(hex: 0xE55A5A), Color(hex: 0x7B5EA7)]
    }

    private var canSubmit: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item == nil ? "添加待办" : "编辑待办")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 12)

            Text("待办内容")
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 4)
            TodoInputField(text: $text, placeholder: "要做什么？", minHeight: 38)
                .onChange(of: text) { _, newValue in
                    if newValue.count > 80 { text = String(newValue.prefix(80)) }
                }

            Spacer().frame(height: 12)
            Text("重要等级")
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 6)
            HStack(spacing: 6) {
                ForEach(todoPriorityLabels.indices, id: \.self) { index in
                    let selected = priority == index
                    Button {
                        priority = index
                    } label: {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(priorityColors[index])
                                .frame(width: 8, height: 8)
                            Text(todoPriorityLabels[index])
                                .font(.system(size: 10))
                                .foregroundStyle(selected ? theme.palette.deep : theme.palette.muted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(selected ? theme.palette.soft : Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(selected ? theme.palette.primary : theme.palette.line, lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer().frame(height: 12)
            Text("截止时间")
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 4)
            EditorRowButton(
                icon: "ic_schedule",
                text: deadlineAt > 0 ? TodoDeadlines.format(deadlineAt) : "不限时间",
                placeholder: deadlineAt <= 0,
                onClick: onPickDeadline
            )
            if deadlineAt > 0, let item, item.deadlineAt == deadlineAt, deadlineAt <= ChatStore.nowMs(), !item.done {
                Spacer().frame(height: 4)
                Text("已超过截止时间，保存后仍会保留过期记录")
                    .font(.system(size: 10))
                    .foregroundStyle(Color(hex: 0xD9534F))
            }

            Spacer().frame(height: 10)
            EditorRowButton(
                icon: "ic_person",
                text: contactName.isEmpty ? "选择联系人（可选）" : contactName,
                placeholder: contactName.isEmpty,
                onClick: onPickContact
            )

            Spacer().frame(height: 12)
            Text("备注")
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 4)
            TodoInputField(text: $notes, placeholder: "添加备注...", minHeight: 70)
                .onChange(of: notes) { _, newValue in
                    if newValue.count > 200 { notes = String(newValue.prefix(200)) }
                }

            Spacer().frame(height: 16)
            HStack(spacing: 10) {
                TodoDialogButton(text: "取消", filled: false, enabled: true, action: onDismiss)
                TodoDialogButton(text: item == nil ? "添加" : "保存", filled: true, enabled: canSubmit) {
                    let nowMs = ChatStore.nowMs()
                    let updated = TodoItem(
                        id: item?.id ?? nowMs,
                        text: text.trimmingCharacters(in: .whitespacesAndNewlines),
                        notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                        priority: priority,
                        contactName: contactName,
                        dateText: deadlineAt > 0 ? TodoDeadlines.dateText(deadlineAt) : "",
                        timeText: deadlineAt > 0 ? TodoDeadlines.timeText(deadlineAt) : "",
                        deadlineAt: deadlineAt,
                        done: item?.done ?? false,
                        createdAt: item?.createdAt ?? nowMs,
                        completedAt: item?.completedAt ?? 0,
                        completeNote: item?.completeNote ?? "",
                        failReason: item?.failReason ?? ""
                    )
                    onSave(updated)
                }
            }
            Spacer().frame(height: 6)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TodoInputField: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var text: String
    let placeholder: String
    let minHeight: CGFloat

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .font(.system(size: 13))
            .foregroundStyle(theme.palette.text)
            .lineSpacing(3)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: minHeight, alignment: .topLeading)
            .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 0.8)
            )
    }
}

private struct EditorRowButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let icon: String
    let text: String
    let placeholder: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            HStack(spacing: 8) {
                MaterialIcon(name: icon, size: 15)
                    .foregroundStyle(theme.palette.primary)
                Text(text)
                    .font(.system(size: 13))
                    .foregroundStyle(placeholder ? theme.palette.muted : theme.palette.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("›")
                    .font(.system(size: 16))
                    .foregroundStyle(theme.palette.muted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 0.8)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct TodoDialogButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let filled: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 13, weight: filled ? .medium : .regular))
                .foregroundStyle(filled ? .white : theme.palette.deep)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    filled
                        ? (enabled ? theme.palette.primary : theme.palette.primary.opacity(0.35))
                        : theme.palette.soft,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

// MARK: - 截止时间选择

private struct TodoDeadlineCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let onConfirm: (Int64) -> Void
    let onDismiss: () -> Void

    @State private var unlimited: Bool
    @State private var selection: Date

    init(initialDeadline: Int64, onConfirm: @escaping (Int64) -> Void, onDismiss: @escaping () -> Void) {
        self.onConfirm = onConfirm
        self.onDismiss = onDismiss
        if initialDeadline > 0 {
            _unlimited = State(initialValue: false)
            _selection = State(initialValue: Date(timeIntervalSince1970: Double(initialDeadline) / 1000))
        } else {
            _unlimited = State(initialValue: true)
            _selection = State(initialValue: Date().addingTimeInterval(3600))
        }
    }

    private var quickOptions: [(String, Date)] {
        let calendar = Calendar.current
        let base = Date()
        var result: [(String, Date)] = []
        result.append(("1 小时后", base.addingTimeInterval(3600)))
        if let tonight = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: base), tonight > base {
            result.append(("今晚 20:00", tonight))
        }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: base) {
            if let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) {
                result.append(("明天 09:00", morning))
            }
            if let evening = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: tomorrow) {
                result.append(("明天 20:00", evening))
            }
        }
        if let threeDays = calendar.date(byAdding: .day, value: 3, to: base),
           let evening = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: threeDays) {
            result.append(("3 天后", evening))
        }
        return result
    }

    private var isPast: Bool {
        !unlimited && selection <= Date()
    }

    private var canConfirm: Bool {
        unlimited || !isPast
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("设置截止时间")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 12)
            HStack(spacing: 8) {
                DeadlineModeChip(text: "不限时间", selected: unlimited) { unlimited = true }
                DeadlineModeChip(text: "设置截止时间", selected: !unlimited) { unlimited = false }
            }

            if !unlimited {
                Spacer().frame(height: 12)
                Text("快捷选择")
                    .font(.system(size: 10.5))
                    .foregroundStyle(theme.palette.muted)
                Spacer().frame(height: 6)
                let options = quickOptions
                let rows: [[(String, Date)]] = stride(from: 0, to: options.count, by: 3).map { start in
                    Array(options[start..<min(start + 3, options.count)])
                }
                VStack(spacing: 6) {
                    ForEach(rows.indices, id: \.self) { rowIndex in
                        HStack(spacing: 6) {
                            ForEach(Array(rows[rowIndex].enumerated()), id: \.offset) { _, option in
                                let selected = abs(option.1.timeIntervalSince(selection)) < 1
                                Button {
                                    unlimited = false
                                    selection = option.1
                                } label: {
                                    Text(option.0)
                                        .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                        .foregroundStyle(selected ? theme.palette.deep : theme.palette.text)
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(selected ? theme.palette.soft : Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .stroke(selected ? theme.palette.primary : theme.palette.line, lineWidth: 0.8)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                            if rows[rowIndex].count < 3 {
                                ForEach(0..<(3 - rows[rowIndex].count), id: \.self) { _ in
                                    Color.clear.frame(maxWidth: .infinity)
                                }
                            }
                        }
                    }
                }
                Spacer().frame(height: 12)
                HStack(spacing: 8) {
                    DatePicker("", selection: $selection, displayedComponents: .date)
                        .labelsHidden()
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                    DatePicker("", selection: $selection, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.line, lineWidth: 0.8)
                )
                Spacer().frame(height: 8)
                Text(isPast ? "截止时间需要晚于现在" : "到期前 5 分钟和到期时都会提醒你")
                    .font(.system(size: 10.5))
                    .foregroundStyle(isPast ? Color(hex: 0xD9534F) : theme.palette.muted)
                    .frame(maxWidth: .infinity)
            }

            Spacer().frame(height: 14)
            HStack(spacing: 10) {
                TodoDialogButton(text: "取消", filled: false, enabled: true, action: onDismiss)
                TodoDialogButton(text: "确定", filled: true, enabled: canConfirm) {
                    onConfirm(unlimited ? 0 : Int64(selection.timeIntervalSince1970 * 1000))
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DeadlineModeChip: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let selected: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 12, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? theme.palette.deep : theme.palette.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(selected ? theme.palette.soft : Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(selected ? theme.palette.primary : theme.palette.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 选择联系人

private struct TodoContactCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let contacts: [Contact]
    let selectedName: String
    let onSelect: (Contact?) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("选择联系人")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 8)
            Button {
                onSelect(nil)
            } label: {
                HStack {
                    Text("不关联联系人")
                        .font(.system(size: 14, weight: selectedName.isEmpty ? .semibold : .regular))
                        .foregroundStyle(selectedName.isEmpty ? theme.palette.primary : theme.palette.muted)
                    Spacer()
                    if selectedName.isEmpty {
                        Text("✓").font(.system(size: 14, weight: .bold)).foregroundStyle(theme.palette.primary)
                    }
                }
                .padding(.vertical, 9)
                .padding(.horizontal, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if contacts.isEmpty {
                Text("还没有可选择的联系人")
                    .font(.system(size: 12.5))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                ForEach(contacts) { contact in
                    Button {
                        onSelect(contact)
                    } label: {
                        HStack {
                            Text(contact.name)
                                .font(.system(size: 14, weight: contact.name == selectedName ? .semibold : .regular))
                                .foregroundStyle(contact.name == selectedName ? theme.palette.primary : theme.palette.text)
                            Spacer()
                            if contact.name == selectedName {
                                Text("✓").font(.system(size: 14, weight: .bold)).foregroundStyle(theme.palette.primary)
                            }
                        }
                        .padding(.vertical, 9)
                        .padding(.horizontal, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 完成 / 过期原因弹窗

private struct TodoCompleteCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let item: TodoItem
    let celebration: String
    let onSave: (String) -> Void
    let onDismiss: () -> Void

    @State private var note: String

    init(item: TodoItem, celebration: String, onSave: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
        self.item = item
        self.celebration = celebration
        self.onSave = onSave
        self.onDismiss = onDismiss
        _note = State(initialValue: item.completeNote)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("完成啦")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(theme.palette.primary)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 8)
            Text("「\(item.text)」")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.palette.text)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 6)
            Text(celebration)
                .font(.system(size: 12))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(4)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            if item.hasDeadline {
                Spacer().frame(height: 6)
                Text(item.completedOnTime ? "在截止时间前完成，按时打卡～" : "已超过截止时间，下次争取按时完成呀")
                    .font(.system(size: 11))
                    .foregroundStyle(item.completedOnTime ? Color(hex: 0x3F8F6B) : theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            Spacer().frame(height: 12)
            Text("完成感想（可选）")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 4)
            TodoInputField(text: $note, placeholder: "写下完成后的心情或收获…", minHeight: 70)
                .onChange(of: note) { _, newValue in
                    if newValue.count > 200 { note = String(newValue.prefix(200)) }
                }
            Spacer().frame(height: 14)
            HStack(spacing: 10) {
                TodoDialogButton(text: "跳过", filled: false, enabled: true, action: onDismiss)
                TodoDialogButton(text: "保存", filled: true, enabled: true) { onSave(note) }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TodoFailReasonCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let item: TodoItem
    let onDismissLater: () -> Void
    let onSave: (String) -> Void

    @State private var reason: String

    init(item: TodoItem, onDismissLater: @escaping () -> Void, onSave: @escaping (String) -> Void) {
        self.item = item
        self.onDismissLater = onDismissLater
        self.onSave = onSave
        _reason = State(initialValue: item.failReason)
    }

    private var canSave: Bool {
        !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("这条待办已经过期了")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color(hex: 0xD9534F))
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 8)
            Text("「\(item.text)」")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.palette.text)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            if item.hasDeadline {
                Spacer().frame(height: 4)
                Text("截止时间：\(TodoDeadlines.format(item.deadlineAt))")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
            }
            Spacer().frame(height: 12)
            Text("没有完成的原因")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 4)
            TodoInputField(text: $reason, placeholder: "写一下为什么没有完成…", minHeight: 70)
                .onChange(of: reason) { _, newValue in
                    if newValue.count > 200 { reason = String(newValue.prefix(200)) }
                }
            Spacer().frame(height: 14)
            HStack(spacing: 10) {
                TodoDialogButton(text: "稍后再说", filled: false, enabled: true, action: onDismissLater)
                TodoDialogButton(text: "保存", filled: true, enabled: canSave) { onSave(reason) }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 提醒字卡管理页（全屏）

private struct ReminderBatchRequest: Equatable {
    let title: String
    let contactName: String?
    let priority: Int
    let celebration: Bool
}

private struct ReminderCardsPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = ReminderCardStore.shared

    let contacts: [Contact]
    let onDismiss: () -> Void

    @State private var celebrationExpanded = false
    @State private var prioExpanded: [Int: Bool] = [:]
    @State private var contactExpanded: [String: Bool] = [:]
    @State private var batchRequest: ReminderBatchRequest?

    private var priorityColors: [Color] {
        [theme.palette.purpleMuted, Color(hex: 0x5CB85C), Color(hex: 0xF0A030), Color(hex: 0xE55A5A), Color(hex: 0x7B5EA7)]
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // 完成卡片（通用）
                        celebrationBlock(
                            title: "完成卡片",
                            cards: store.celebration(),
                            expanded: celebrationExpanded,
                            toggle: { celebrationExpanded.toggle() },
                            onAdd: { store.addCelebration($0) },
                            onBatch: { batchRequest = ReminderBatchRequest(title: "完成卡片", contactName: nil, priority: 0, celebration: true) },
                            onDelete: { store.removeCelebration($0) }
                        )

                        Spacer().frame(height: 18)
                        sectionTitle("通用字卡", icon: "ic_event")
                        Spacer().frame(height: 8)
                        ForEach(Array(todoPriorityLabels.enumerated()), id: \.offset) { p, label in
                            let expanded = prioExpanded[p] ?? false
                            prioGroup(
                                label: label,
                                dotColor: priorityColors[p],
                                cards: store.cards(p),
                                collapsible: true,
                                expanded: expanded,
                                toggle: { prioExpanded[p] = !expanded },
                                onAdd: { store.add(p, $0) },
                                onBatch: { batchRequest = ReminderBatchRequest(title: "通用字卡 · \(label)", contactName: nil, priority: p, celebration: false) },
                                onDelete: { store.remove(p, $0) }
                            )
                        }

                        Spacer().frame(height: 18)
                        sectionTitle("联系人字卡", icon: "ic_person")
                        Spacer().frame(height: 8)
                        ForEach(contacts) { contact in
                            let expanded = contactExpanded[contact.name] ?? false
                            contactCard(contact: contact, expanded: expanded, toggle: { contactExpanded[contact.name] = !expanded })
                        }
                        Spacer().frame(height: 30)
                    }
                    .padding(14)
                }
            }

            if let request = batchRequest {
                CardDialogContainer(onDismiss: { batchRequest = nil }) {
                    ReminderBatchCard(
                        title: request.title,
                        onConfirm: { lines in
                            for line in lines {
                                if request.celebration {
                                    store.addCelebration(line, contactName: request.contactName)
                                } else {
                                    store.add(request.priority, line, contactName: request.contactName)
                                }
                            }
                            batchRequest = nil
                        },
                        onDismiss: { batchRequest = nil }
                    )
                }
                .zIndex(2)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button(action: onDismiss) {
                MaterialIcon(name: "ic_chevron_left", size: 20)
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.white.opacity(0.2), in: Circle())
            }
            .buttonStyle(.plain)
            Text("提醒字卡")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            LinearGradient(colors: [theme.palette.primary, theme.palette.deep], startPoint: .leading, endPoint: .trailing)
                .ignoresSafeArea(edges: .top)
        )
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            MaterialIcon(name: icon, size: 16)
                .foregroundStyle(theme.palette.primary)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(hex: 0x5A4A78))
        }
    }

    @ViewBuilder
    private func celebrationBlock(
        title: String,
        cards: [String],
        expanded: Bool,
        toggle: (() -> Void)?,
        onAdd: @escaping (String) -> Void,
        onBatch: @escaping () -> Void,
        onDelete: @escaping (Int) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                toggle?()
            } label: {
                HStack(spacing: 6) {
                    Text("✓")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(hex: 0x6D8F52))
                    Text("\(title) (\(cards.count))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x5A4A78))
                    Spacer()
                    if toggle != nil {
                        Text(expanded ? "▾" : "▸")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(toggle == nil)

            if expanded {
                Spacer().frame(height: 6)
                ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                    ReminderCardRowView(text: card) { onDelete(index) }
                }
                ReminderAddRowView(placeholder: "添加一张完成卡片…", onAdd: onAdd, onBatch: onBatch)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(theme.palette.line, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func prioGroup(
        label: String,
        dotColor: Color,
        cards: [String],
        collapsible: Bool,
        expanded: Bool,
        toggle: (() -> Void)?,
        onAdd: @escaping (String) -> Void,
        onBatch: @escaping () -> Void,
        onDelete: @escaping (Int) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                toggle?()
            } label: {
                HStack(spacing: 6) {
                    Circle().fill(dotColor).frame(width: 10, height: 10)
                    Text("\(label) (\(cards.count))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x5A4A78))
                    Spacer()
                    if collapsible {
                        Text(expanded ? "▾" : "▸")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!collapsible)

            if !collapsible || expanded {
                Spacer().frame(height: 6)
                if cards.isEmpty {
                    Text("还没有字卡")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted.opacity(0.6))
                    Spacer().frame(height: 4)
                } else {
                    ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                        ReminderCardRowView(text: card) { onDelete(index) }
                    }
                }
                ReminderAddRowView(placeholder: "添加一张字卡…", onAdd: onAdd, onBatch: onBatch)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(theme.palette.line, lineWidth: 1)
        )
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func contactCard(contact: Contact, expanded: Bool, toggle: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: 6) {
                    MaterialIcon(name: "ic_person", size: 14)
                        .foregroundStyle(theme.palette.primary)
                    Text(contact.name)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x5A4A78))
                    Spacer()
                    Text(expanded ? "▾" : "▸")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.palette.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Spacer().frame(height: 8)
                ForEach(Array(todoPriorityLabels.enumerated()), id: \.offset) { p, label in
                    prioGroup(
                        label: label,
                        dotColor: priorityColors[p],
                        cards: store.cards(p, contactName: contact.name),
                        collapsible: false,
                        expanded: true,
                        toggle: nil,
                        onAdd: { store.add(p, $0, contactName: contact.name) },
                        onBatch: {
                            batchRequest = ReminderBatchRequest(
                                title: "\(contact.name) · \(label)",
                                contactName: contact.name,
                                priority: p,
                                celebration: false
                            )
                        },
                        onDelete: { store.remove(p, $0, contactName: contact.name) }
                    )
                }
                Rectangle()
                    .fill(theme.palette.soft)
                    .frame(height: 1)
                    .padding(.vertical, 6)
                celebrationBlock(
                    title: "完成卡片",
                    cards: store.celebration(contactName: contact.name),
                    expanded: true,
                    toggle: nil,
                    onAdd: { store.addCelebration($0, contactName: contact.name) },
                    onBatch: {
                        batchRequest = ReminderBatchRequest(
                            title: "\(contact.name) · 完成卡片",
                            contactName: contact.name,
                            priority: 0,
                            celebration: true
                        )
                    },
                    onDelete: { store.removeCelebration($0, contactName: contact.name) }
                )
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(theme.palette.line, lineWidth: 1)
        )
        .padding(.bottom, 8)
    }
}

private struct ReminderCardRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(Color(hex: 0x444444))
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDelete) {
                Text("×")
                    .font(.system(size: 15))
                    .foregroundStyle(theme.palette.muted)
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(.bottom, 5)
    }
}

private struct ReminderAddRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let placeholder: String
    let onAdd: (String) -> Void
    let onBatch: () -> Void

    @State private var text = ""

    var body: some View {
        HStack(spacing: 6) {
            TextField(placeholder, text: $text)
                .font(.system(size: 12))
                .padding(.horizontal, 8)
                .padding(.vertical, 7)
                .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(theme.palette.line, lineWidth: 0.8)
                )
            Button {
                let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty {
                    onAdd(clean)
                    text = ""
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
            Button(action: onBatch) {
                Text("批量")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.palette.deep)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 2)
    }
}

private struct ReminderBatchCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let onConfirm: ([String]) -> Void
    let onDismiss: () -> Void

    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("批量添加 · \(title)")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 4)
            Text("每行一条，可以直接粘贴多条字卡")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 10)
            TextField("第一行一条字卡\n第二行一条字卡…", text: $text, axis: .vertical)
                .font(.system(size: 12.5))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(4)
                .padding(10)
                .frame(minHeight: 150, alignment: .topLeading)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.purpleMuted, lineWidth: 1)
                )
            Spacer().frame(height: 10)
            HStack(spacing: 10) {
                TodoDialogButton(text: "取消", filled: false, enabled: true, action: onDismiss)
                TodoDialogButton(text: "添加", filled: true, enabled: true) {
                    let lines = text.components(separatedBy: "\n")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    if !lines.isEmpty { onConfirm(lines) } else { onDismiss() }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
