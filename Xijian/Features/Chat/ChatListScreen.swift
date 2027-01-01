import SwiftUI

/// 聊天列表（移植自 Android 版 ui/screens/ChatListScreen.kt）。
/// 头像 / 搜索 / ＋（添加联系人 / 创建群聊）/ 联系人左滑（置顶、删除）/ 搜索联系人 + 聊天记录。
struct ChatListScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = ChatStore.shared
    @ObservedObject private var settingsStore = ChatSettingsStore.shared
    @ObservedObject private var profileStore = UserProfileStore.shared

    let onOpenChat: (Contact) -> Void
    var onAvatarClick: () -> Void = {}

    @State private var showAddMenu = false
    @State private var searchMode = false
    @State private var query = ""
    @State private var messageHits: [MessageSearchRow] = []
    @State private var swipedId: Int64?
    @State private var showAddContact = false
    @State private var showCreateGroup = false
    @State private var deletingContact: Contact?
    @State private var toastText: String?
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Rectangle()
                .fill(theme.palette.line)
                .frame(height: 0.5)
            ScrollView {
                LazyVStack(spacing: 0) {
                    if trimmedQuery.isEmpty {
                        normalList
                    } else {
                        searchResults
                    }
                    Spacer().frame(height: 80)
                }
            }
            .background(theme.palette.surface)
        }
        .background(theme.palette.surface.ignoresSafeArea())
        .task(id: query) {
            let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if keyword.isEmpty {
                messageHits = []
                return
            }
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            messageHits = store.searchMessages(keyword)
        }
        .onChange(of: searchMode) { _, newValue in
            if newValue {
                DispatchQueue.main.async { searchFocused = true }
            }
        }
        .cardDialog(isPresented: $showAddContact) {
            CardDialogContainer(height: 250, cornerRadius: 20, onDismiss: { showAddContact = false }) {
                AddContactCard(onSave: { name in
                    store.addContact(name: name, isGroup: false)
                }, onDismiss: { showAddContact = false })
            }
        }
        .cardDialog(isPresented: $showCreateGroup) {
            CardDialogContainer(height: 480, cornerRadius: 20, onDismiss: { showCreateGroup = false }) {
                CreateGroupCard(members: groupCandidateContacts, onSave: { name, ids in
                    store.addContact(
                        name: name,
                        isGroup: true,
                        memberCount: ids.count,
                        memberIds: ids
                    )
                }, onDismiss: { showCreateGroup = false })
            }
        }
        .confirmationDialog("添加", isPresented: $showAddMenu, titleVisibility: .hidden) {
            Button("添加联系人") { showAddContact = true }
            Button("创建群聊") { showCreateGroup = true }
            Button("取消", role: .cancel) {}
        }
        .alert(
            "删除联系人",
            isPresented: Binding(
                get: { deletingContact != nil },
                set: { if !$0 { deletingContact = nil } }
            )
        ) {
            Button("取消", role: .cancel) { deletingContact = nil }
            Button("删除", role: .destructive) {
                if let contact = deletingContact { store.deleteContact(contact.id) }
                deletingContact = nil
            }
        } message: {
            Text("将同时删除与「\(deletingContact?.name ?? "")」的全部聊天记录")
        }
        .overlay(alignment: .bottom) {
            if let toastText {
                Text(toastText)
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Color.black.opacity(0.72), in: Capsule())
                    .padding(.bottom, 24)
                    .transition(.opacity)
            }
        }
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var visibleContacts: [Contact] {
        store.contacts.filter { !(!$0.isGroup && ($0.chatType == "ai" || $0.name == "占卜聊天")) }
    }

    private var groupCandidateContacts: [Contact] {
        store.contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" }
    }

    private var orderedContacts: [Contact] {
        visibleContacts.sorted { a, b in
            let pinA = settingsStore.read(a.id).pinned
            let pinB = settingsStore.read(b.id).pinned
            if pinA != pinB { return pinA && !pinB }
            if a.lastAt != b.lastAt { return a.lastAt > b.lastAt }
            return a.id > b.id
        }
    }

    private var nameMatches: [Contact] {
        let keyword = trimmedQuery
        return orderedContacts.filter {
            $0.name.localizedCaseInsensitiveContains(keyword) ||
                $0.lastMessage.localizedCaseInsensitiveContains(keyword)
        }
    }

    // MARK: - 顶部栏

    private var topBar: some View {
        HStack(spacing: 0) {
            if !searchMode {
                Button(action: onAvatarClick) {
                    ContactAvatar(
                        avatarText: profileStore.profile.avatar,
                        imagePath: profileStore.profile.avatarImage,
                        size: 38,
                        corner: 19,
                        backgroundColor: theme.palette.primary,
                        fontSize: 15
                    )
                }
                .buttonStyle(.plain)
                Spacer().frame(width: 10)
            }
            searchField
            Spacer().frame(width: 8)
            if searchMode {
                Button {
                    searchMode = false
                    query = ""
                    messageHits = []
                } label: {
                    Text("取消")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.primary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    showAddMenu = true
                } label: {
                    MaterialIcon(name: "ic_add", size: 20)
                        .foregroundStyle(Color(hex: 0x222222))
                        .frame(width: 36, height: 36)
                        .background(Color(hex: 0xF0F0F0), in: Circle())
                        .overlay(Circle().stroke(Color(hex: 0xD0D0D0), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var searchField: some View {
        HStack(spacing: 0) {
            MaterialIcon(name: "ic_search", size: 17)
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(width: 7)
            if !searchMode {
                Text("搜索")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                    .onTapGesture { searchMode = true }
            } else {
                TextField("搜索联系人、聊天记录", text: $query)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.text)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onChange(of: query) { _, newValue in
                        if newValue.count > 40 { query = String(newValue.prefix(40)) }
                    }
                    .frame(maxWidth: .infinity)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Text("×")
                            .font(.system(size: 15))
                            .foregroundStyle(theme.palette.muted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(Color(hex: 0xF2F0F5), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    // MARK: - 列表

    @ViewBuilder
    private var normalList: some View {
        if orderedContacts.isEmpty {
            VStack(spacing: 6) {
                Text("还没有联系人")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.palette.text)
                Text("点右上角 ＋ 添加联系人，或创建一个群聊")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 110)
            .padding(.horizontal, 24)
        } else {
            ForEach(orderedContacts) { contact in
                let settings = settingsStore.read(contact.id)
                ContactRowView(
                    contact: contact,
                    swiped: swipedId == contact.id,
                    pinned: settings.pinned,
                    divineEntry: settings.divineEntry,
                    onOpen: {
                        if swipedId != nil {
                            swipedId = nil
                        } else {
                            onOpenChat(contact)
                        }
                    },
                    onSwipeOpen: { swipedId = contact.id },
                    onSwipeClose: { if swipedId == contact.id { swipedId = nil } },
                    onDelete: {
                        swipedId = nil
                        deletingContact = contact
                    },
                    onTogglePin: {
                        settingsStore.togglePin(contact.id)
                        swipedId = nil
                    },
                    onOpenDivination: {
                        swipedId = nil
                        showToast("占卜模块将在阶段 3 开放")
                    }
                )
                Rectangle()
                    .fill(theme.palette.line)
                    .frame(height: 0.5)
            }
        }
    }

    @ViewBuilder
    private var searchResults: some View {
        if !nameMatches.isEmpty {
            searchSectionHeader("联系人")
            ForEach(nameMatches) { contact in
                let settings = settingsStore.read(contact.id)
                ContactRowView(
                    contact: contact,
                    swiped: false,
                    pinned: settings.pinned,
                    divineEntry: settings.divineEntry,
                    onOpen: { onOpenChat(contact) },
                    onSwipeOpen: {},
                    onSwipeClose: {},
                    onDelete: {},
                    onTogglePin: {
                        settingsStore.togglePin(contact.id)
                    },
                    onOpenDivination: { showToast("占卜模块将在阶段 3 开放") }
                )
                Rectangle()
                    .fill(theme.palette.line)
                    .frame(height: 0.5)
            }
        }
        if !messageHits.isEmpty {
            searchSectionHeader("聊天记录")
            ForEach(messageHits) { hit in
                SearchMessageRowView(hit: hit) {
                    if let contact = store.contact(hit.contactId) {
                        onOpenChat(contact)
                    }
                }
                Rectangle()
                    .fill(theme.palette.line)
                    .frame(height: 0.5)
            }
        }
        if nameMatches.isEmpty && messageHits.isEmpty {
            Text("没有找到「\(trimmedQuery)」")
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
        }
    }

    private func searchSectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(theme.palette.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(theme.palette.bg)
    }

    private func showToast(_ text: String) {
        toastText = text
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if toastText == text { toastText = nil }
        }
    }
}

// MARK: - 联系人行（含左滑操作）

private struct ContactRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let contact: Contact
    let swiped: Bool
    let pinned: Bool
    let divineEntry: String
    let onOpen: () -> Void
    let onSwipeOpen: () -> Void
    let onSwipeClose: () -> Void
    let onDelete: () -> Void
    let onTogglePin: () -> Void
    let onOpenDivination: () -> Void

    @State private var offset: CGFloat = 0

    private let actionWidth: CGFloat = 76

    private var actionCount: Int { 2 + (divineEntry == "swipe" ? 1 : 0) }
    private var maxOffset: CGFloat { -actionWidth * CGFloat(actionCount) }

    var body: some View {
        rowContent
            .background(alignment: .trailing) {
                actionButtons
            }
            .offset(x: offset)
            .contentShape(Rectangle())
            .onTapGesture {
                if swiped || offset != 0 {
                    onSwipeClose()
                } else {
                    onOpen()
                }
            }
            .gesture(dragGesture)
            .clipped()
            .onAppear { offset = swiped ? maxOffset : 0 }
            .onChange(of: swiped) { _, newValue in
                withAnimation(.easeOut(duration: 0.22)) {
                    offset = newValue ? maxOffset : 0
                }
            }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let base: CGFloat = swiped ? maxOffset : 0
                let proposed = base + value.translation.width
                offset = min(0, max(maxOffset, proposed))
            }
            .onEnded { value in
                let base: CGFloat = swiped ? maxOffset : 0
                let projected = base + value.translation.width
                if projected < maxOffset / 2 {
                    withAnimation(.easeOut(duration: 0.22)) { offset = maxOffset }
                    onSwipeOpen()
                } else {
                    withAnimation(.easeOut(duration: 0.22)) { offset = 0 }
                    onSwipeClose()
                }
            }
    }

    private var actionButtons: some View {
        HStack(spacing: 0) {
            actionButton(
                icon: "ic_push_pin",
                title: pinned ? "取消置顶" : "置顶",
                background: pinned ? theme.palette.deep : Color(hex: 0xF0A030),
                action: onTogglePin
            )
            if divineEntry == "swipe" {
                actionButton(
                    icon: "ic_auto_awesome",
                    title: "占卜",
                    background: theme.palette.primary,
                    action: onOpenDivination
                )
            }
            Button(action: onDelete) {
                Text("删除")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: actionWidth)
                    .frame(maxHeight: .infinity)
                    .background(Color(hex: 0xFF3B30))
            }
            .buttonStyle(.plain)
        }
    }

    private func actionButton(icon: String, title: String, background: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                MaterialIcon(name: icon, size: 16)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(.white)
            .frame(width: actionWidth)
            .frame(maxHeight: .infinity)
            .background(background)
        }
        .buttonStyle(.plain)
    }

    private var rowContent: some View {
        HStack(spacing: 0) {
            ContactAvatar(
                avatarText: contact.avatar,
                imagePath: contact.avatarImage,
                size: 48,
                corner: 8,
                backgroundColor: contact.isGroup ? theme.palette.muted : theme.palette.primary,
                fontSize: 20
            )
            Spacer().frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    if pinned {
                        MaterialIcon(name: "ic_push_pin", size: 13)
                            .foregroundStyle(theme.palette.primary)
                        Spacer().frame(width: 4)
                    }
                    Text(contact.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                        .lineLimit(1)
                    if contact.isGroup {
                        tag("群聊")
                    } else if contact.chatType == "ai" {
                        tag("占卜")
                    }
                    Spacer(minLength: 0)
                }
                Spacer().frame(height: 4)
                Text(Self.listPreview(contact.lastMessage))
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if divineEntry == "right" {
                Button(action: onOpenDivination) {
                    MaterialIcon(name: "ic_auto_awesome", size: 17)
                        .foregroundStyle(theme.palette.primary)
                        .frame(width: 38, height: 28)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                Spacer().frame(width: 8)
            }
            VStack(alignment: .trailing, spacing: 4) {
                Text(contact.time)
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                if contact.unread > 0 {
                    Text(contact.unread > 99 ? "99+" : "\(contact.unread)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(Color(hex: 0xFA5151), in: Capsule())
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(pinned ? theme.palette.bg : Color.white)
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10))
            .foregroundStyle(theme.palette.primary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .padding(.leading, 6)
    }

    static func listPreview(_ lastMessage: String) -> String {
        if lastMessage == "[已撤回]" { return "撤回了一条消息" }
        if lastMessage == "[表情]" || lastMessage.hasPrefix("mood:") || lastMessage.hasPrefix("wcemoji:") {
            return "[表情包]"
        }
        if lastMessage.hasPrefix("img:") { return "[图片]" }
        if lastMessage.hasPrefix("audio:") { return "[语音]" }
        if lastMessage.hasPrefix("hb|") { return "[红包]" }
        if lastMessage.hasPrefix("sys:") { return String(lastMessage.dropFirst(4)) }
        if lastMessage.hasPrefix("sysg:") { return String(lastMessage.dropFirst(5)) }
        if lastMessage.hasPrefix("pat:") {
            let text = String(lastMessage.dropFirst(4))
            return text.isEmpty ? "拍了拍" : text
        }
        if lastMessage.hasPrefix("tginvite|") { return "[陪伴邀请]" }
        return lastMessage.isEmpty ? "暂无消息" : lastMessage
    }
}

// MARK: - 搜索到的聊天记录行

private struct SearchMessageRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let hit: MessageSearchRow
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            HStack(spacing: 0) {
                ContactAvatar(
                    avatarText: String(hit.contactName.prefix(1)),
                    size: 42,
                    corner: 8,
                    backgroundColor: theme.palette.primary,
                    fontSize: 17
                )
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 3) {
                    Text(hit.contactName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                        .lineLimit(1)
                    Text(Self.preview(hit.text))
                        .font(.system(size: 12))
                        .foregroundStyle(theme.palette.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(hit.time)
                    .font(.system(size: 10))
                    .foregroundStyle(theme.palette.muted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(Color.white)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    static func preview(_ text: String) -> String {
        if text.hasPrefix("img:") { return "[图片]" }
        if text.hasPrefix("audio:") {
            let parts = text.dropFirst(6).components(separatedBy: "|")
            let transcript = parts.count > 2 ? parts[2].trimmingCharacters(in: .whitespacesAndNewlines) : ""
            return transcript.isEmpty ? "[语音]" : "[语音] \(transcript)"
        }
        if text.hasPrefix("hb|") { return "[红包]" }
        if text.hasPrefix("sys:") { return String(text.dropFirst(4)) }
        if text.hasPrefix("sysg:") { return String(text.dropFirst(5)) }
        if text.hasPrefix("pat:") {
            let value = String(text.dropFirst(4))
            return value.isEmpty ? "拍了拍" : value
        }
        if text.hasPrefix("tginvite|") { return "[陪伴邀请]" }
        return text.replacingOccurrences(of: "\n", with: " ")
    }
}

// MARK: - 添加联系人 / 创建群聊

private struct AddContactCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let onSave: (String) -> Void
    let onDismiss: () -> Void

    @State private var name = ""
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("添加联系人")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
                .padding(.top, 22)
            Spacer().frame(height: 18)
            Text("昵称")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color(hex: 0x333333))
            Spacer().frame(height: 5)
            TextField("输入昵称", text: $name)
                .font(.system(size: 14))
                .padding(.horizontal, 12)
                .frame(height: 42)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.7), lineWidth: 1)
                )
                .onChange(of: name) { _, _ in error = "" }
            if !error.isEmpty {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0xE74C3C))
                    .padding(.top, 4)
            }
            Spacer().frame(height: 20)
            ModalActionsView(confirmText: "确定", onCancel: { onDismiss() }) {
                let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if clean.isEmpty {
                    error = "请输入昵称"
                } else {
                    onSave(clean)
                    onDismiss()
                }
            }
            Spacer(minLength: 12)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

private struct CreateGroupCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let members: [Contact]
    let onSave: (String, [Int64]) -> Void
    let onDismiss: () -> Void

    @State private var name = ""
    @State private var selected = Set<Int64>()
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("创建群聊")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
                .padding(.top, 22)
            Spacer().frame(height: 16)
            Text("昵称")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color(hex: 0x333333))
            Spacer().frame(height: 5)
            TextField("输入昵称", text: $name)
                .font(.system(size: 14))
                .padding(.horizontal, 12)
                .frame(height: 42)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.7), lineWidth: 1)
                )
                .onChange(of: name) { _, _ in error = "" }

            Spacer().frame(height: 14)
            HStack {
                Text("选择成员")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                Text("已选 \(selected.count) 人")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.primary)
            }
            Spacer().frame(height: 5)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if members.isEmpty {
                        Text("暂无联系人，请先添加联系人")
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: 0x999999))
                            .padding(.vertical, 8)
                    } else {
                        ForEach(members) { member in
                            Button {
                                if selected.contains(member.id) {
                                    selected.remove(member.id)
                                } else {
                                    selected.insert(member.id)
                                }
                                error = ""
                            } label: {
                                HStack(spacing: 0) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(selected.contains(member.id) ? theme.palette.primary : Color.clear)
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .stroke(selected.contains(member.id) ? theme.palette.primary : Color(hex: 0xBDBDBD), lineWidth: 1.5)
                                        if selected.contains(member.id) {
                                            Text("✓").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                        }
                                    }
                                    .frame(width: 22, height: 22)
                                    .frame(width: 32, alignment: .leading)
                                    ContactAvatar(
                                        avatarText: member.avatar,
                                        imagePath: member.avatarImage,
                                        size: 28,
                                        corner: 14,
                                        backgroundColor: theme.palette.primary,
                                        fontSize: 12
                                    )
                                    Spacer().frame(width: 7)
                                    Text(member.name)
                                        .font(.system(size: 14))
                                        .foregroundStyle(theme.palette.text)
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, 5)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .frame(height: 152)
            .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color(hex: 0xE0E0E0), lineWidth: 1)
            )

            if !error.isEmpty {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0xE74C3C))
                    .padding(.top, 4)
            }
            Spacer().frame(height: 16)
            ModalActionsView(confirmText: "确定", onCancel: { onDismiss() }) {
                let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if clean.isEmpty {
                    error = "请输入昵称"
                } else if selected.count < 2 {
                    error = "请至少选择 2 位成员"
                } else {
                    onSave(clean, members.filter { selected.contains($0.id) }.map { $0.id })
                    onDismiss()
                }
            }
            Spacer(minLength: 12)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

private struct ModalActionsView: View {
    @EnvironmentObject private var theme: ThemeStore
    let confirmText: String
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onCancel) {
                Text("取消")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color(hex: 0x333333))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Color(hex: 0xF0F0F0), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            Button(action: onConfirm) {
                Text(confirmText)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}
