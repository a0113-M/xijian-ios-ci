import SwiftUI

private let letterPaper = Color(hex: 0xFFFDF8)
private let letterPaperLine = Color(hex: 0xF0EADF)
private let letterTimeColor = Color(hex: 0xB0B0B0)

// MARK: - 信件模块入口（移植自 ui/screens/LetterScreen.kt）

struct LetterScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = LetterStore.shared
    @ObservedObject private var chat = ChatStore.shared

    let onBack: () -> Void

    @State private var loaded = false
    @State private var appliedDemo = false
    @State private var route: LetterRoute = .list
    @State private var filter = "inbox"
    @State private var search = ""
    @State private var newestFirst = true
    @State private var toastText: String?

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            switch route {
            case .list:
                LetterListPage(
                    filter: $filter,
                    search: $search,
                    newestFirst: $newestFirst,
                    onBack: onBack,
                    onWrite: { route = .compose },
                    onOpen: { letter in
                        if !letter.read {
                            var updated = letter
                            updated.read = true
                            store.update(updated)
                        }
                        route = .detail(letter.id)
                    },
                    onStats: { route = .stats },
                    onToast: { showToast($0) }
                )
            case .compose:
                LetterComposePage(
                    contacts: chat.contacts,
                    onCancel: { route = .list },
                    onSend: { name, content in
                        store.addOutgoing(to: name, content: content)
                        filter = "outbox"
                        route = .list
                    }
                )
            case .detail(let id):
                LetterDetailPage(
                    letterId: id,
                    onBack: { route = .list }
                )
            case .stats:
                LetterStatsPage(letters: store.letters, onBack: { route = .list })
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
                        .padding(.bottom, 60)
                }
                .zIndex(6)
            }
        }
        .onAppear {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
            }
            store.processDueReplies()
            if !appliedDemo {
                appliedDemo = true
                switch AppEnvironment.demoMode {
                case "letter-compose":
                    route = .compose
                case "letter-stats":
                    route = .stats
                case "letter-detail":
                    let sorted = store.letters.sorted { $0.timestamp > $1.timestamp }
                    if let target = sorted.first(where: { !$0.annotations.isEmpty }) ?? sorted.first(where: { !$0.words.isEmpty }) ?? sorted.first {
                        var updated = target
                        if !updated.read {
                            updated.read = true
                            store.update(updated)
                        }
                        route = .detail(target.id)
                    }
                default:
                    break
                }
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 10_000_000_000)
                store.processDueReplies()
                store.autoTick(contacts: chat.contacts)
            }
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

enum LetterRoute: Equatable {
    case list
    case compose
    case detail(Int64)
    case stats
}

// MARK: - 列表页

private struct LetterListPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = LetterStore.shared

    @Binding var filter: String
    @Binding var search: String
    @Binding var newestFirst: Bool
    let onBack: () -> Void
    let onWrite: () -> Void
    let onOpen: (Letter) -> Void
    let onStats: () -> Void
    let onToast: (String) -> Void

    @State private var selection: Set<Int64> = []
    @State private var showDeleteConfirm = false

    private var selectionMode: Bool { !selection.isEmpty }

    private var filtered: [Letter] {
        let keyword = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = store.letters.filter { letter in
            switch filter {
            case "inbox": return !letter.outgoing
            case "outbox": return letter.outgoing
            case "pending": return letter.replies.isEmpty
            case "fav": return letter.favorite
            default: return true
            }
        }.filter { letter in
            keyword.isEmpty ||
                letter.from.localizedCaseInsensitiveContains(keyword) ||
                letter.content.localizedCaseInsensitiveContains(keyword)
        }
        let sorted = base.sorted { newestFirst ? $0.timestamp > $1.timestamp : $0.timestamp < $1.timestamp }
        return sorted.filter { $0.pinned } + sorted.filter { !$0.pinned }
    }

    private var inboxCount: Int { store.letters.filter { !$0.outgoing }.count }
    private var outboxCount: Int { store.letters.filter { $0.outgoing }.count }
    private var pendingCount: Int { store.letters.filter { $0.replies.isEmpty }.count }
    private var favCount: Int { store.letters.filter { $0.favorite }.count }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                if selectionMode {
                    selectionTopBar
                    batchBar
                } else {
                    topBar
                    filterRow
                    searchRow
                }

                if filtered.isEmpty {
                    LetterEmptyView(onWrite: onWrite)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(filtered.enumerated()), id: \.offset) { _, letter in
                                LetterRowView(
                                    letter: letter,
                                    contact: storeContact(named: letter.from),
                                    selectionMode: selectionMode,
                                    selected: selection.contains(letter.id),
                                    onTap: {
                                        if selectionMode {
                                            if selection.contains(letter.id) {
                                                selection.remove(letter.id)
                                            } else {
                                                selection.insert(letter.id)
                                            }
                                        } else {
                                            onOpen(letter)
                                        }
                                    },
                                    onLongPress: {
                                        selection.insert(letter.id)
                                    },
                                    onToggleFavorite: {
                                        var updated = letter
                                        updated.favorite.toggle()
                                        store.update(updated)
                                    }
                                )
                            }
                            Spacer().frame(height: 24)
                        }
                    }
                }
            }

            if showDeleteConfirm {
                CardDialogContainer(onDismiss: { showDeleteConfirm = false }) {
                    ConfirmCardView(
                        title: "删除选中的 \(selection.count) 封信件？",
                        text: "删除后将无法恢复",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            let ids = selection
                            ids.forEach { store.removePendingReply($0) }
                            store.saveAll(store.letters.filter { !ids.contains($0.id) })
                            selection = []
                            showDeleteConfirm = false
                        },
                        onDismiss: { showDeleteConfirm = false }
                    )
                }
                .zIndex(5)
            }
        }
        .onChange(of: store.letters) { _, letters in
            let valid = Set(letters.map { $0.id })
            if selection.contains(where: { !valid.contains($0) }) {
                selection = Set(selection.filter { valid.contains($0) })
            }
        }
    }

    private func storeContact(named name: String) -> Contact? {
        ChatStore.shared.contacts.first { $0.name == name }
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
                HStack(spacing: 6) {
                    Button {
                        onToast("署名管理将在后续移植")
                    } label: {
                        HStack(spacing: 4) {
                            MaterialIcon(name: "ic_person", size: 16)
                            Text("署名").font(.system(size: 13))
                        }
                        .foregroundStyle(theme.palette.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    Button(action: onWrite) {
                        HStack(spacing: 4) {
                            MaterialIcon(name: "ic_edit", size: 16)
                            Text("写信").font(.system(size: 13))
                        }
                        .foregroundStyle(theme.palette.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
            Text("信件")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .padding(.horizontal, 4)
        .frame(height: 52)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var selectionTopBar: some View {
        HStack(spacing: 12) {
            Button {
                selection = []
            } label: {
                Text("取消")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.primary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            Text("已选 \(selection.count) 项")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
            Spacer()
            Button {
                if filtered.allSatisfy({ selection.contains($0.id) }) {
                    selection = []
                } else {
                    selection = Set(filtered.map { $0.id })
                }
            } label: {
                Text(!filtered.isEmpty && filtered.allSatisfy { selection.contains($0.id) } ? "取消全选" : "全选")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.primary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var batchBar: some View {
        let selectedLetters = store.letters.filter { selection.contains($0.id) }
        let allFavorite = !selectedLetters.isEmpty && selectedLetters.allSatisfy { $0.favorite }
        let allPinned = !selectedLetters.isEmpty && selectedLetters.allSatisfy { $0.pinned }
        return HStack(spacing: 8) {
            LetterBatchButton(text: allFavorite ? "取消收藏" : "收藏", danger: false) {
                let ids = selection
                store.saveAll(store.letters.map { letter in
                    var copy = letter
                    if ids.contains(copy.id) { copy.favorite = !allFavorite }
                    return copy
                })
                selection = []
            }
            LetterBatchButton(text: allPinned ? "取消置顶" : "置顶", danger: false) {
                let ids = selection
                store.saveAll(store.letters.map { letter in
                    var copy = letter
                    if ids.contains(copy.id) { copy.pinned = !allPinned }
                    return copy
                })
                selection = []
            }
            LetterBatchButton(text: "删除", danger: true) {
                showDeleteConfirm = true
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(theme.palette.soft.opacity(0.55))
    }

    private var filterRow: some View {
        HStack(spacing: 6) {
            LetterFilterTab(label: "收到", count: inboxCount > 0 ? inboxCount : nil, selected: filter == "inbox") { filter = "inbox" }
            LetterFilterTab(label: "寄出", count: outboxCount > 0 ? outboxCount : nil, selected: filter == "outbox") { filter = "outbox" }
            LetterFilterTab(label: "待回复", count: pendingCount > 0 ? pendingCount : nil, selected: filter == "pending") { filter = "pending" }
            LetterFilterTab(label: "收藏", count: favCount > 0 ? favCount : nil, selected: filter == "fav") { filter = "fav" }
            Button(action: onStats) {
                MaterialIcon(name: "ic_bar_chart", size: 16)
                    .foregroundStyle(Color(hex: 0x666666))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            Button {
                newestFirst.toggle()
            } label: {
                MaterialIcon(name: "ic_swap_vert", size: 16)
                    .foregroundStyle(newestFirst ? theme.palette.primary : Color(hex: 0x999999))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(hex: 0xFAFAFA))
    }

    private var searchRow: some View {
        HStack(spacing: 6) {
            MaterialIcon(name: "ic_search", size: 14)
                .foregroundStyle(Color(hex: 0xBBBBBB))
            TextField("输入关键词搜索...", text: $search)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.text)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    MaterialIcon(name: "ic_close", size: 14)
                        .foregroundStyle(Color(hex: 0xBBBBBB))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 14)
        .padding(.bottom, 8)
        .background(Color(hex: 0xFAFAFA))
    }
}

private struct LetterBatchButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let danger: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(danger ? Color(hex: 0xC75B6E) : theme.palette.deep)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(danger ? Color(hex: 0xFBE3E7) : Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct LetterFilterTab: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    let count: Int?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 2) {
                Text(label)
                    .font(.system(size: 11))
                    .foregroundStyle(selected ? .white : Color(hex: 0x666666))
                    .lineLimit(1)
                if let count {
                    Text("\(count)")
                        .font(.system(size: 10))
                        .foregroundStyle(selected ? Color.white.opacity(0.75) : Color(hex: 0x999999))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(selected ? theme.palette.primary : Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(selected ? theme.palette.primary : Color(hex: 0xDDDDDD), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct LetterRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let letter: Letter
    let contact: Contact?
    let selectionMode: Bool
    let selected: Bool
    let onTap: () -> Void
    let onLongPress: () -> Void
    let onToggleFavorite: () -> Void

    private var preview: String {
        let status: String
        if letter.outgoing && !letter.replies.isEmpty {
            status = " · 已回信"
        } else if letter.outgoing {
            status = " · 已寄出"
        } else if !letter.replies.isEmpty {
            status = " · 已回复"
        } else {
            status = ""
        }
        if !letter.words.isEmpty {
            let names = letter.words.prefix(5).map { $0.name }.joined(separator: " ")
            let more = letter.words.count > 5 ? "..." : ""
            return "\(names)\(more) (\(letter.words.count)张字卡)\(status)"
        }
        let flat = letter.content.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return String(flat.prefix(40)) + status
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if selectionMode {
                    ZStack {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(selected ? theme.palette.primary : Color.clear)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(selected ? theme.palette.primary : Color(hex: 0xCCCCCC), lineWidth: 1.5)
                        if selected {
                            Text("✓").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        }
                    }
                    .frame(width: 22, height: 22)
                    Spacer().frame(width: 10)
                }
                avatarBox
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(letter.outgoing ? "寄给 \(letter.from)" : letter.from)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(theme.palette.text)
                            .lineLimit(1)
                        if letter.pinned {
                            MaterialIcon(name: "ic_push_pin", size: 12)
                                .foregroundStyle(theme.palette.primary)
                        }
                    }
                    Text(preview)
                        .font(.system(size: 13))
                        .foregroundStyle(Color(hex: 0x999999))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(formatLetterTime(letter.timestamp))
                    .font(.system(size: 12))
                    .foregroundStyle(letterTimeColor)
                    .lineLimit(1)
                if !selectionMode {
                    Spacer().frame(width: 8)
                    Button(action: onToggleFavorite) {
                        MaterialIcon(name: letter.favorite ? "ic_star_filled" : "ic_star_border", size: 20)
                            .foregroundStyle(letter.favorite ? Color(hex: 0xF9A825) : Color(hex: 0xDDDDDD))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(selectionMode && selected ? theme.palette.soft.opacity(0.45) : Color.white)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .onLongPressGesture(perform: onLongPress)

            Rectangle()
                .fill(Color(hex: 0xF0F0F0))
                .frame(height: 0.5)
                .padding(.leading, 76)
        }
    }

    @ViewBuilder
    private var avatarBox: some View {
        ZStack(alignment: .topLeading) {
            if letter.outgoing {
                MaterialIcon(name: "ic_chevron_right", size: 18)
                    .foregroundStyle(Color(hex: 0x999999))
                    .frame(width: 48, height: 48)
                    .background(Color(hex: 0xE0E0E0), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            } else {
                ContactAvatar(
                    avatarText: contact?.avatar ?? String(letter.from.prefix(1)),
                    imagePath: contact?.avatarImage ?? "",
                    size: 48,
                    corner: 6,
                    backgroundColor: contact?.isGroup == true ? Color(hex: 0x9B9B9B) : theme.palette.primary,
                    fontSize: 20
                )
            }
            if !letter.read && !letter.outgoing {
                Circle()
                    .fill(Color(hex: 0xFF5A5A))
                    .frame(width: 8, height: 8)
                    .offset(x: -2, y: -2)
            }
        }
        .frame(width: 48, height: 48)
    }
}

private struct LetterEmptyView: View {
    @EnvironmentObject private var theme: ThemeStore
    let onWrite: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            MaterialIcon(name: "ic_mail_outline", size: 40)
                .foregroundStyle(theme.palette.primary)
                .frame(width: 84, height: 84)
                .background(
                    LinearGradient(colors: [theme.palette.soft, theme.palette.bg], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: Circle()
                )
            Spacer().frame(height: 16)
            Text("信箱还是空的")
                .font(.system(size: 15))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 4)
            Text("写一封信，让想念有地方落脚")
                .font(.system(size: 12))
                .foregroundStyle(theme.palette.muted.opacity(0.7))
            Spacer().frame(height: 16)
            Button(action: onWrite) {
                Text("写一封信")
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 9)
                    .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 写信页

private struct LetterComposePage: View {
    @EnvironmentObject private var theme: ThemeStore
    let contacts: [Contact]
    let onCancel: () -> Void
    let onSend: (String, String) -> Void

    @State private var selectedContact: Contact?
    @State private var content = ""
    @State private var showPicker = false

    private var canSend: Bool {
        selectedContact != nil && !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                ZStack {
                    HStack {
                        Button(action: onCancel) {
                            Text("取消")
                                .font(.system(size: 14))
                                .foregroundStyle(Color(hex: 0x999999))
                                .frame(height: 44)
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        Button {
                            if let contact = selectedContact {
                                onSend(contact.name, content.trimmingCharacters(in: .whitespacesAndNewlines))
                            }
                        } label: {
                            Text("寄出")
                                .font(.system(size: 14))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 7)
                                .background(
                                    canSend ? theme.palette.primary : theme.palette.primary.opacity(0.4),
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSend)
                    }
                    Text("写一封信")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color(hex: 0x333333))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)

                Rectangle().fill(Color(hex: 0xF0F0F0)).frame(height: 0.5)

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            showPicker = true
                        } label: {
                            HStack(spacing: 10) {
                                Text("致")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Color(hex: 0x666666))
                                if let contact = selectedContact {
                                    ContactAvatar(
                                        avatarText: contact.avatar,
                                        imagePath: contact.avatarImage,
                                        size: 28,
                                        corner: 14,
                                        backgroundColor: theme.palette.primary,
                                        fontSize: 13
                                    )
                                    Text(contact.name)
                                        .font(.system(size: 15))
                                        .foregroundStyle(theme.palette.text)
                                        .lineLimit(1)
                                } else {
                                    Text("选择联系人")
                                        .font(.system(size: 15))
                                        .foregroundStyle(theme.palette.muted)
                                }
                                Spacer()
                                Text("▾")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color(hex: 0xBBBBBB))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Spacer().frame(height: 14)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("亲爱的 \(selectedContact?.name ?? "你")：")
                                .font(.system(size: 14))
                                .foregroundStyle(Color(hex: 0x333333))
                            Spacer().frame(height: 10)
                            TextField("输入你想说的话...", text: $content, axis: .vertical)
                                .font(.system(size: 14))
                                .foregroundStyle(Color(hex: 0x333333))
                                .lineSpacing(8)
                                .frame(minHeight: 220, alignment: .topLeading)
                            Spacer().frame(height: 16)
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("我")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color(hex: 0x999999))
                                Text(Self.todayText())
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color(hex: 0x999999))
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(letterPaper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(letterPaperLine, lineWidth: 0.8)
                        )
                    }
                    .padding(16)
                }
            }

            if showPicker {
                CardDialogContainer(maxHeight: 520, horizontalPadding: 20, onDismiss: { showPicker = false }) {
                    ContactPickerCard(
                        contacts: contacts,
                        onSelect: { contact in
                            selectedContact = contact
                            showPicker = false
                        },
                        onDismiss: { showPicker = false }
                    )
                }
                .zIndex(3)
            }
        }
        .background(Color.white.ignoresSafeArea())
    }

    private static func todayText() -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(comps.year ?? 0).\(comps.month ?? 0).\(comps.day ?? 0)"
    }
}

private struct ContactPickerCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let contacts: [Contact]
    let onSelect: (Contact) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("选择收信人")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 10)
            if contacts.isEmpty {
                Text("还没有联系人，先去聊天列表添加一位吧")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                ForEach(contacts) { contact in
                    Button {
                        onSelect(contact)
                    } label: {
                        HStack(spacing: 10) {
                            ContactAvatar(
                                avatarText: contact.avatar,
                                imagePath: contact.avatarImage,
                                size: 36,
                                corner: 18,
                                backgroundColor: contact.isGroup ? Color(hex: 0x9B9B9B) : theme.palette.primary,
                                fontSize: 15
                            )
                            Text(contact.name)
                                .font(.system(size: 14))
                                .foregroundStyle(theme.palette.text)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 8)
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

// MARK: - 信件详情页

private struct AnnotationTarget: Equatable {
    var paragraph: Int = -1
    var wordIndex: Int = -1
    var preview: String = ""
}

private struct LetterDetailPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = LetterStore.shared
    @ObservedObject private var profileStore = UserProfileStore.shared

    let letterId: Int64
    let onBack: () -> Void

    @State private var showReply = false
    @State private var annotationMode = false
    @State private var annotationTarget: AnnotationTarget?
    @State private var selectedWords: Set<Int> = []
    @State private var expandedAnnotations: Set<Int> = []
    @State private var wordAnnotationOpen = false
    @State private var deletingAnnotation: Int?
    @State private var editingAnnotation: Int?

    private var myName: String {
        let name = profileStore.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "我" : name
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            if let letter = store.letter(letterId) {
                main(letter)
                overlays(letter)
            } else {
                Color.clear.onAppear(perform: onBack)
            }
        }
    }

    @ViewBuilder
    private func main(_ letter: Letter) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onBack) {
                    MaterialIcon(name: "ic_chevron_left", size: 22)
                        .foregroundStyle(Color(hex: 0x333333))
                        .frame(width: 34, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Text("信件内容")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(theme.palette.surface.ignoresSafeArea(edges: .top))

            HStack(spacing: 8) {
                DetailActionButton(
                    icon: letter.favorite ? "ic_star_filled" : "ic_star_border",
                    label: "收藏",
                    active: letter.favorite
                ) {
                    var copy = letter
                    copy.favorite.toggle()
                    store.update(copy)
                }
                DetailActionButton(icon: "ic_push_pin", label: "置顶", active: letter.pinned) {
                    var copy = letter
                    copy.pinned.toggle()
                    store.update(copy)
                }
                DetailActionButton(
                    icon: "ic_edit",
                    label: letter.annotations.isEmpty ? "批注" : "批注 \(letter.annotations.count)",
                    active: annotationMode
                ) {
                    annotationMode.toggle()
                    if !annotationMode { selectedWords = [] }
                }
                Spacer()
                Button {
                    showReply = true
                } label: {
                    Text("回信")
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(hex: 0xFAFAFA))

            if annotationMode {
                VStack(alignment: .leading, spacing: 0) {
                    Text(letter.words.isEmpty ? "点击正文段落添加批注" : "点击字卡可以多选，选好后为这组字卡添加批注")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(hex: 0xB7862B))
                    if !letter.words.isEmpty && !selectedWords.isEmpty {
                        Spacer().frame(height: 5)
                        Button {
                            wordAnnotationOpen = true
                        } label: {
                            Text("为选中的 \(selectedWords.count) 张字卡添加批注")
                                .font(.system(size: 11))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color(hex: 0xE0B050), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Color(hex: 0xFFF8E1))
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    paperCard(letter)
                    repliesSection(letter)
                    Spacer().frame(height: 24)
                }
                .padding(16)
            }
        }
    }

    @ViewBuilder
    private func paperCard(_ letter: Letter) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(letter.outgoing ? "寄给 \(letter.from)" : letter.from)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                Text(formatLetterTime(letter.timestamp))
                    .font(.system(size: 11))
                    .foregroundStyle(letterTimeColor)
            }
            Spacer().frame(height: 10)
            Rectangle().fill(letterPaperLine).frame(height: 0.5)
            Spacer().frame(height: 14)
            Text("亲爱的 \(letter.outgoing ? letter.from : myName)：")
                .font(.system(size: 15))
                .foregroundStyle(Color(hex: 0x333333))
                .lineSpacing(6)
            Spacer().frame(height: 10)

            if !letter.words.isEmpty {
                FlowLayout(spacing: 4, lineSpacing: 4) {
                    ForEach(Array(letter.words.enumerated()), id: \.offset) { index, word in
                        let selected = selectedWords.contains(index)
                        let underlined = expandedAnnotations.contains { noteIndex in
                            letter.annotations.indices.contains(noteIndex) &&
                                letterAnnotationCovers(letter.annotations[noteIndex], index: index)
                        }
                        Text(word.name)
                            .font(.system(size: 15))
                            .foregroundStyle(underlined ? theme.palette.deep : Color(hex: 0x333333))
                            .underline(underlined, color: theme.palette.deep)
                            .padding(.horizontal, 2)
                            .padding(.vertical, 1)
                            .background(selected ? theme.palette.soft : Color.clear, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if annotationMode {
                                    if selected {
                                        selectedWords.remove(index)
                                    } else {
                                        selectedWords.insert(index)
                                    }
                                }
                            }
                        ForEach(Array(letter.annotations.enumerated()), id: \.offset) { noteIndex, annotation in
                            if annotation.paragraph == -1 && annotation.wordIndex == index {
                                InlineLetterAnnotationView(
                                    number: noteIndex + 1,
                                    text: annotation.text,
                                    expanded: expandedAnnotations.contains(noteIndex),
                                    onToggle: { toggleExpanded(noteIndex) },
                                    onEdit: { editingAnnotation = noteIndex },
                                    onDelete: { deletingAnnotation = noteIndex }
                                )
                            }
                        }
                    }
                }
            } else {
                let paragraphs = letter.content.components(separatedBy: "\n")
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, paragraph in
                    if !paragraph.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(paragraph)
                            .font(.system(size: 15))
                            .foregroundStyle(Color(hex: 0x333333))
                            .lineSpacing(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 3)
                            .background(annotationMode ? Color(hex: 0xFFF9E8) : Color.clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if annotationMode {
                                    annotationTarget = AnnotationTarget(paragraph: index, wordIndex: -1, preview: paragraph)
                                }
                            }
                    }
                    ForEach(Array(letter.annotations.enumerated()), id: \.offset) { noteIndex, annotation in
                        if annotation.paragraph == index {
                            AnnotationNoteView(
                                text: annotation.text,
                                onEdit: { editingAnnotation = noteIndex },
                                onDelete: { deletingAnnotation = noteIndex }
                            )
                            .padding(.top, 4)
                        }
                    }
                    if !paragraph.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Spacer().frame(height: 8)
                    }
                }
            }

            Spacer().frame(height: 18)
            VStack(alignment: .trailing, spacing: 2) {
                Text(letter.outgoing ? myName : letter.from)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color(hex: 0x666666))
                Text(formatLetterDate(letter.timestamp))
                    .font(.system(size: 11))
                    .foregroundStyle(Color(hex: 0x999999))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(letterPaper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(letterPaperLine, lineWidth: 0.8)
        )
    }

    @ViewBuilder
    private func repliesSection(_ letter: Letter) -> some View {
        if !letter.replies.isEmpty {
            Spacer().frame(height: 14)
            Text("回信")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 6)
            ForEach(Array(letter.replies.enumerated()), id: \.offset) { _, reply in
                Text(reply)
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.text)
                    .lineSpacing(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer().frame(height: 8)
            }
        } else if letter.outgoing {
            Spacer().frame(height: 12)
            Text("等待回信")
                .font(.system(size: 12))
                .italic()
                .foregroundStyle(theme.palette.muted)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func overlays(_ letter: Letter) -> some View {
        if let index = editingAnnotation, letter.annotations.indices.contains(index) {
            let annotation = letter.annotations[index]
            CardDialogContainer(onDismiss: { editingAnnotation = nil }) {
                AnnotationEditCard(
                    paragraphText: annotationPreview(letter, annotation),
                    initial: annotation.text,
                    onSave: { updated in
                        var copy = letter
                        copy.annotations[index].text = updated
                        copy.annotations[index].timestamp = ChatStore.nowMs()
                        store.update(copy)
                        editingAnnotation = nil
                    },
                    onDismiss: { editingAnnotation = nil }
                )
            }
            .zIndex(3)
        }
        if let target = annotationTarget {
            CardDialogContainer(onDismiss: { annotationTarget = nil }) {
                AnnotationEditCard(
                    paragraphText: target.preview,
                    initial: "",
                    onSave: { text in
                        var copy = letter
                        copy.annotations.append(LetterAnnotation(
                            paragraph: target.paragraph,
                            text: text,
                            wordIndex: target.wordIndex
                        ))
                        store.update(copy)
                        annotationTarget = nil
                    },
                    onDismiss: { annotationTarget = nil }
                )
            }
            .zIndex(3)
        }
        if wordAnnotationOpen {
            let preview = selectedWords.sorted().compactMap { letter.words.indices.contains($0) ? letter.words[$0].name : nil }.joined(separator: " ")
            CardDialogContainer(onDismiss: { wordAnnotationOpen = false }) {
                AnnotationEditCard(
                    paragraphText: preview.isEmpty ? "已选字卡" : preview,
                    initial: "",
                    onSave: { text in
                        let indices = selectedWords.sorted()
                        guard let anchor = selectedWords.max() else { return }
                        var copy = letter
                        copy.annotations.append(LetterAnnotation(
                            paragraph: -1,
                            text: text,
                            wordIndex: anchor,
                            wordStart: indices.first ?? anchor,
                            wordEnd: indices.last ?? anchor,
                            wordIndices: indices
                        ))
                        store.update(copy)
                        selectedWords = []
                        wordAnnotationOpen = false
                    },
                    onDismiss: { wordAnnotationOpen = false }
                )
            }
            .zIndex(3)
        }
        if let index = deletingAnnotation {
            CardDialogContainer(onDismiss: { deletingAnnotation = nil }) {
                ConfirmCardView(
                    title: "删除批注",
                    text: "删除后这条批注将不再显示。",
                    confirmText: "删除",
                    danger: true,
                    onConfirm: {
                        if letter.annotations.indices.contains(index) {
                            var copy = letter
                            copy.annotations.remove(at: index)
                            store.update(copy)
                        }
                        deletingAnnotation = nil
                    },
                    onDismiss: { deletingAnnotation = nil }
                )
            }
            .zIndex(4)
        }
        if showReply {
            CardDialogContainer(horizontalPadding: 14, onDismiss: { showReply = false }) {
                LetterReplyCard(
                    original: letter,
                    userName: myName,
                    onSend: { text in
                        var copy = letter
                        copy.replies.append(text)
                        copy.read = true
                        store.update(copy)
                        showReply = false
                    },
                    onDismiss: { showReply = false }
                )
            }
            .zIndex(3)
        }
    }

    private func toggleExpanded(_ index: Int) {
        if expandedAnnotations.contains(index) {
            expandedAnnotations.remove(index)
        } else {
            expandedAnnotations.insert(index)
        }
    }

    private func annotationPreview(_ letter: Letter, _ annotation: LetterAnnotation) -> String {
        if annotation.paragraph >= 0 {
            let lines = letter.content.components(separatedBy: "\n")
            return lines.indices.contains(annotation.paragraph) ? lines[annotation.paragraph] : ""
        }
        if !annotation.wordIndices.isEmpty {
            return annotation.wordIndices.compactMap { letter.words.indices.contains($0) ? letter.words[$0].name : nil }.joined(separator: " ")
        }
        if annotation.wordIndex >= 0, letter.words.indices.contains(annotation.wordIndex) {
            return letter.words[annotation.wordIndex].name
        }
        return ""
    }
}

private struct DetailActionButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let icon: String
    let label: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                MaterialIcon(name: icon, size: 14)
                Text(label).font(.system(size: 12))
            }
            .foregroundStyle(active ? theme.palette.primary : Color(hex: 0x999999))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct InlineLetterAnnotationView: View {
    let number: Int
    let text: String
    let expanded: Bool
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        if !expanded {
            Button(action: onToggle) {
                Text("〔注\(number)〕")
                    .font(.system(size: 10))
                    .foregroundStyle(Color(hex: 0xB7862B))
                    .padding(.horizontal, 2)
                    .padding(.vertical, 1)
            }
            .buttonStyle(.plain)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text("批注 \(number)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color(hex: 0xB7862B))
                Spacer().frame(height: 2)
                Text(text)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0x7A5F1F))
                    .lineSpacing(4)
                HStack(spacing: 8) {
                    Spacer()
                    annotationAction("收起", onToggle)
                    annotationAction("编辑", onEdit)
                    annotationAction("删除批注", onDelete)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: 260, alignment: .leading)
            .background(Color(hex: 0xFFF8E1), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }

    private func annotationAction(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 9.5))
                .foregroundStyle(Color(hex: 0xB7862B))
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
    }
}

private struct AnnotationNoteView: View {
    let text: String
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Rectangle()
                .fill(Color(hex: 0xE0B050))
                .frame(width: 2)
                .frame(minHeight: 18)
            VStack(alignment: .leading, spacing: 0) {
                Text(text)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0x7A5F1F))
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    Spacer()
                    Button(action: onEdit) {
                        Text("编辑").font(.system(size: 9.5)).foregroundStyle(Color(hex: 0xB7862B)).padding(.horizontal, 4).padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                    Button(action: onDelete) {
                        Text("删除批注").font(.system(size: 9.5)).foregroundStyle(Color(hex: 0xB7862B)).padding(.horizontal, 4).padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xFFF8E1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct AnnotationEditCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let paragraphText: String
    let onSave: (String) -> Void
    let onDismiss: () -> Void

    @State private var text: String
    private let isEditing: Bool

    init(paragraphText: String, initial: String, onSave: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
        self.paragraphText = paragraphText
        self.onSave = onSave
        self.onDismiss = onDismiss
        self.isEditing = !initial.isEmpty
        _text = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isEditing ? "编辑批注" : "添加批注")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 10)
            Text(String(paragraphText.prefix(90)))
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            Spacer().frame(height: 10)
            TextField("写下你的批注...", text: $text, axis: .vertical)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(4)
                .padding(10)
                .frame(minHeight: 100, alignment: .topLeading)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.line, lineWidth: 0.8)
                )
            Spacer().frame(height: 12)
            HStack(spacing: 10) {
                LetterDialogButton(text: "取消", filled: false, action: onDismiss)
                LetterDialogButton(text: "保存", filled: true) {
                    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty { onSave(clean) }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct LetterDialogButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let filled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(filled ? .white : theme.palette.deep)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(filled ? theme.palette.primary : theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 回信弹窗

private struct LetterReplyCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let original: Letter
    let userName: String
    let onSend: (String) -> Void
    let onDismiss: () -> Void

    @State private var text = ""

    private var salutation: String {
        original.outgoing ? original.from : userName
    }

    private var signature: String {
        original.outgoing ? userName : original.from
    }

    private var bodyText: String {
        original.words.isEmpty ? original.content : original.words.map { $0.name }.joined(separator: " ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("写回信")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 10)
            Text("原信件")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 5)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("亲爱的 \(salutation)：")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(hex: 0x333333))
                    Spacer().frame(height: 6)
                    Text(bodyText)
                        .font(.system(size: 13))
                        .foregroundStyle(Color(hex: 0x333333))
                        .lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer().frame(height: 12)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(signature)
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0x666666))
                        Text(formatLetterDate(original.timestamp))
                            .font(.system(size: 10.5))
                            .foregroundStyle(Color(hex: 0x999999))
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .frame(maxHeight: 220)
            .background(letterPaper, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(letterPaperLine, lineWidth: 0.8)
            )
            Spacer().frame(height: 10)
            Text("回信内容")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 5)
            TextField("输入你想说的话...", text: $text, axis: .vertical)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(4)
                .padding(10)
                .frame(minHeight: 120, alignment: .topLeading)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.line, lineWidth: 0.8)
                )
            Spacer().frame(height: 12)
            HStack(spacing: 10) {
                LetterDialogButton(text: "取消", filled: false, action: onDismiss)
                LetterDialogButton(text: "发送", filled: true) {
                    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty { onSend(clean) }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 信件统计页

private struct LetterStatsPage: View {
    @EnvironmentObject private var theme: ThemeStore
    let letters: [Letter]
    let onBack: () -> Void

    private func monthKey(_ timestamp: Int64) -> (year: Int, month: Int) {
        let date = Date(timeIntervalSince1970: Double(timestamp) / 1000)
        let calendar = Calendar.current
        return (calendar.component(.year, from: date), calendar.component(.month, from: date))
    }

    private var topContacts: [(String, Int)] {
        var counts: [String: Int] = [:]
        for letter in letters { counts[letter.from, default: 0] += 1 }
        return counts.sorted { $0.value > $1.value }.prefix(5).map { ($0.key, $0.value) }
    }

    private var topCards: [(String, Int)] {
        var counts: [String: Int] = [:]
        for letter in letters {
            for word in letter.words {
                let name = word.name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { counts[name, default: 0] += 1 }
            }
        }
        return counts.sorted { $0.value > $1.value }.prefix(10).map { ($0.key, $0.value) }
    }

    var body: some View {
        let inbox = letters.filter { !$0.outgoing }.count
        let outbox = letters.filter { $0.outgoing }.count
        let favorite = letters.filter { $0.favorite }.count
        let pending = letters.filter { $0.replies.isEmpty }.count
        let unread = letters.filter { !$0.read && !$0.outgoing }.count
        let read = letters.filter { $0.read && !$0.outgoing }.count
        let pinned = letters.filter { $0.pinned }.count
        let maxStatus = max(max(inbox, unread), max(read, max(favorite, pinned)), 1)

        let calendar = Calendar.current
        let now = Date()
        let months: [(year: Int, month: Int)] = (0..<6).reversed().map { offset in
            let date = calendar.date(byAdding: .month, value: -offset, to: now) ?? now
            return (calendar.component(.year, from: date), calendar.component(.month, from: date))
        }
        let monthlyInbox = months.map { m in letters.filter { !$0.outgoing && monthKey($0.timestamp) == m }.count }
        let monthlyOutbox = months.map { m in letters.filter { $0.outgoing && monthKey($0.timestamp) == m }.count }
        let maxMonthly = max((monthlyInbox + monthlyOutbox).max() ?? 1, 1)

        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Button(action: onBack) {
                        MaterialIcon(name: "ic_chevron_left", size: 22)
                            .foregroundStyle(Color(hex: 0x333333))
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                Text("信件统计")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(theme.palette.surface.ignoresSafeArea(edges: .top))

            ScrollView {
                VStack(spacing: 14) {
                    LetterStatsCard(title: "总览") {
                        HStack(spacing: 0) {
                            LetterOverviewItem(label: "总收到", value: inbox)
                            LetterOverviewItem(label: "总寄出", value: outbox)
                        }
                        Spacer().frame(height: 12)
                        HStack(spacing: 0) {
                            LetterOverviewItem(label: "总收藏", value: favorite)
                            LetterOverviewItem(label: "待回复", value: pending)
                        }
                    }

                    LetterStatsCard(title: "最活跃联系人 Top 5") {
                        if topContacts.isEmpty {
                            Text("还没有联系人记录")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.muted)
                        } else {
                            let entries = topContacts
                            let maxCount = max(entries[0].1, 1)
                            ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                                HStack(spacing: 0) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(theme.palette.muted)
                                        .frame(width: 18, alignment: .leading)
                                    Text(entry.0)
                                        .font(.system(size: 12))
                                        .foregroundStyle(theme.palette.text)
                                        .lineLimit(1)
                                        .frame(width: 74, alignment: .leading)
                                    LetterBar(fraction: CGFloat(entry.1) / CGFloat(maxCount), color: theme.palette.primary, track: theme.palette.soft)
                                    Text("\(entry.1)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(theme.palette.muted)
                                        .frame(width: 28, alignment: .trailing)
                                }
                                .padding(.vertical, 5)
                            }
                        }
                    }

                    LetterStatsCard(title: "最常用字卡 Top 10") {
                        if topCards.isEmpty {
                            Text("还没有字卡使用记录")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.muted)
                        } else {
                            let entries = topCards
                            let maxCount = max(entries[0].1, 1)
                            ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                                HStack(spacing: 0) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 11, weight: index < 3 ? .bold : .regular))
                                        .foregroundStyle(index < 3 ? theme.palette.primary : theme.palette.muted)
                                        .frame(width: 18, alignment: .leading)
                                    Text(entry.0)
                                        .font(.system(size: 12))
                                        .foregroundStyle(theme.palette.text)
                                        .lineLimit(1)
                                        .frame(width: 92, alignment: .leading)
                                    LetterBar(
                                        fraction: CGFloat(entry.1) / CGFloat(maxCount),
                                        color: index == 0 ? theme.palette.primary : theme.palette.primary.opacity(0.62),
                                        track: theme.palette.soft
                                    )
                                    Text("\(entry.1) 次")
                                        .font(.system(size: 10))
                                        .foregroundStyle(theme.palette.muted)
                                        .frame(width: 40, alignment: .trailing)
                                }
                                .padding(.vertical, 5)
                            }
                        }
                    }

                    LetterStatsCard(title: "月度趋势（近 6 个月）") {
                        HStack(alignment: .bottom, spacing: 0) {
                            ForEach(Array(months.enumerated()), id: \.offset) { index, month in
                                VStack(spacing: 0) {
                                    HStack(alignment: .bottom, spacing: 4) {
                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(theme.palette.primary)
                                            .frame(width: 9, height: max(88 * CGFloat(monthlyInbox[index]) / CGFloat(maxMonthly), 2))
                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(Color(hex: 0xA8E6CF))
                                            .frame(width: 9, height: max(88 * CGFloat(monthlyOutbox[index]) / CGFloat(maxMonthly), 2))
                                    }
                                    .frame(height: 96, alignment: .bottom)
                                    Spacer().frame(height: 4)
                                    Text("\(month.month)月")
                                        .font(.system(size: 10))
                                        .foregroundStyle(theme.palette.muted)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        Spacer().frame(height: 8)
                        HStack(spacing: 14) {
                            LetterLegendDot(color: theme.palette.primary, label: "收到")
                            LetterLegendDot(color: Color(hex: 0xA8E6CF), label: "寄出")
                        }
                        .frame(maxWidth: .infinity)
                    }

                    LetterStatsCard(title: "信件状态分布") {
                        LetterStatusBar(label: "总收到", value: inbox, maxValue: maxStatus, color: theme.palette.primary, track: theme.palette.soft)
                        LetterStatusBar(label: "未读", value: unread, maxValue: maxStatus, color: Color(hex: 0xFF8A80), track: theme.palette.soft)
                        LetterStatusBar(label: "已读", value: read, maxValue: maxStatus, color: Color(hex: 0xA8E6CF), track: theme.palette.soft)
                        LetterStatusBar(label: "收藏", value: favorite, maxValue: maxStatus, color: Color(hex: 0xF9C74F), track: theme.palette.soft)
                        LetterStatusBar(label: "置顶", value: pinned, maxValue: maxStatus, color: theme.palette.light, track: theme.palette.soft)
                    }
                }
                .padding(16)
            }
        }
        .background(Color(hex: 0xF7F7F8).ignoresSafeArea())
    }
}

private struct LetterStatsCard<Content: View>: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 12)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(theme.palette.line, lineWidth: 0.8)
        )
    }
}

private struct LetterOverviewItem: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    let value: Int

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(theme.palette.primary)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct LetterBar: View {
    let fraction: CGFloat
    let color: Color
    let track: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(color)
                    .frame(width: max(geo.size.width * min(max(fraction, 0), 1), 2))
            }
        }
        .frame(height: 6)
        .padding(.horizontal, 6)
    }
}

private struct LetterLegendDot: View {
    @EnvironmentObject private var theme: ThemeStore
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
        }
    }
}

private struct LetterStatusBar: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    let value: Int
    let maxValue: Int
    let color: Color
    let track: Color

    var body: some View {
        HStack(spacing: 0) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(theme.palette.text)
                .frame(width: 52, alignment: .leading)
            LetterBar(fraction: CGFloat(value) / CGFloat(max(maxValue, 1)), color: color, track: track)
                .padding(.horizontal, 0)
            Text("\(value)")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
                .frame(width: 28, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 工具函数

func letterAnnotationCovers(_ annotation: LetterAnnotation, index: Int) -> Bool {
    if annotation.paragraph != -1 || annotation.wordIndex < 0 { return false }
    if !annotation.wordIndices.isEmpty { return annotation.wordIndices.contains(index) }
    let start: Int
    if annotation.wordStart >= 0 {
        start = min(annotation.wordStart, annotation.wordEnd >= 0 ? annotation.wordEnd : annotation.wordStart)
    } else {
        start = annotation.wordIndex
    }
    let end: Int
    if annotation.wordEnd >= 0 {
        end = max(annotation.wordStart >= 0 ? annotation.wordStart : annotation.wordEnd, annotation.wordEnd)
    } else {
        end = annotation.wordIndex
    }
    return index >= start && index <= end
}

func formatLetterTime(_ ts: Int64) -> String {
    if ts <= 0 { return "" }
    let date = Date(timeIntervalSince1970: Double(ts) / 1000)
    let calendar = Calendar.current
    let hm = String(format: "%02d:%02d", calendar.component(.hour, from: date), calendar.component(.minute, from: date))
    return "\(calendar.component(.month, from: date))/\(calendar.component(.day, from: date)) \(hm)"
}

func formatLetterDate(_ ts: Int64) -> String {
    if ts <= 0 { return "" }
    let date = Date(timeIntervalSince1970: Double(ts) / 1000)
    let calendar = Calendar.current
    return "\(calendar.component(.year, from: date)).\(calendar.component(.month, from: date)).\(calendar.component(.day, from: date))"
}
