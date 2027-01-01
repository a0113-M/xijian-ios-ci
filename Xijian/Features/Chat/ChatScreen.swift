import SwiftUI
import UIKit

/// 聊天详情页（移植自 Android 版 ui/screens/ChatScreen.kt 的第一批内容：
/// 三行头部 / 左右气泡 / 引用 / 拍一拍 / 系统提示 / 正在输入 / 输入区 + 抽卡 / 长按菜单 / 发送自动回复）。
struct ChatScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = ChatStore.shared
    @ObservedObject private var settingsStore = ChatSettingsStore.shared
    @ObservedObject private var profileStore = UserProfileStore.shared

    let contactId: Int64
    let onBack: () -> Void

    @State private var input = ""
    @State private var quotedMessage: Message?
    @State private var toastText: String?
    @FocusState private var inputFocused: Bool

    private var contact: Contact? { store.contact(contactId) }
    private var messages: [Message] { store.messages(for: contactId) }
    private var settings: ChatSettings { settingsStore.read(contactId) }
    private var isTyping: Bool { store.typingContacts.contains(contactId) }

    var body: some View {
        Group {
            if let contact {
                content(contact: contact)
            } else {
                EmptyView()
            }
        }
        .onAppear { store.openChat(contactId) }
        .onDisappear { store.closeChat(contactId) }
    }

    private func content(contact: Contact) -> some View {
        VStack(spacing: 0) {
            ChatHeaderBar(
                contact: contact,
                onBack: onBack,
                onSearch: { showToast("聊天内搜索将在后续阶段移植") },
                onSettings: { showToast("聊天设置将在后续阶段移植") }
            )

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(messages) { message in
                            MessageRowView(
                                message: message,
                                contact: contact,
                                memberContact: memberContact(for: message),
                                userProfile: profileStore.profile,
                                showThought: settings.showThought,
                                showMood: settings.showMood,
                                onQuote: {
                                    quotedMessage = message
                                    inputFocused = true
                                },
                                onCopy: {
                                    UIPasteboard.general.string = message.text
                                    showToast("已复制")
                                },
                                onWithdraw: { store.withdrawMessage(message.id) },
                                onDelete: { store.deleteMessage(message.id) }
                            )
                            .id(message.id)
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
                }
                .background(Color(hex: 0xEDEDED).ignoresSafeArea())
                .scrollDismissesKeyboard(.interactively)
                .onAppear {
                    DispatchQueue.main.async {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: messages.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: isTyping) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: inputFocused) { _, focused in
                    if focused {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo("bottom", anchor: .bottom)
                            }
                        }
                    }
                }
            }

            ChatInputBar(
                typing: isTyping,
                typingText: settings.typingText,
                text: $input,
                quotedText: quotedMessage?.text,
                enterToSend: settings.enterToSend,
                onSend: send,
                onDrawCard: {
                    store.drawCard(contactId: contactId)
                },
                onPlus: { showToast("底部工具栏将在下一批移植") },
                onClearQuote: { quotedMessage = nil },
                inputFocused: $inputFocused
            )
        }
        .background(Color(hex: 0xEDEDED).ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if let toastText {
                Text(toastText)
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Color.black.opacity(0.72), in: Capsule())
                    .padding(.bottom, 96)
                    .transition(.opacity)
            }
        }
    }

    private func memberContact(for message: Message) -> Contact? {
        guard !message.senderName.isEmpty else { return nil }
        return store.contacts.first { !$0.isGroup && $0.name == message.senderName }
    }

    private func send() {
        let clean = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var quote: String? = nil
        if let quoted = quotedMessage {
            let sender: String
            if quoted.fromMe {
                sender = "我"
            } else if quoted.senderName.isEmpty {
                sender = contact?.name ?? "TA"
            } else {
                sender = quoted.senderName
            }
            quote = QuoteCodec.encode(fromMe: quoted.fromMe, sticker: quoted.sticker, sender: sender, text: quoted.text)
        }
        store.send(to: contactId, text: clean, quoteText: quote)
        input = ""
        quotedMessage = nil
    }

    private func showToast(_ text: String) {
        toastText = text
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if toastText == text { toastText = nil }
        }
    }
}

// MARK: - 头部（三行：昵称 + 心情表情 / 天气 · 心情 · 在线 / 时间 · 在线）

private struct ChatHeaderBar: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var topBarStore = TopBarStore.shared

    let contact: Contact
    let onBack: () -> Void
    let onSearch: () -> Void
    let onSettings: () -> Void

    @State private var state = TopBarState()
    @State private var groupTime = ChatStore.nowTime()

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: 0) {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 19, weight: .regular))
                            .foregroundStyle(Color(hex: 0x4C4658))
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }

                VStack(spacing: 1) {
                    HStack(spacing: 6) {
                        Text(contact.name)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x1A1A1A))
                            .lineLimit(1)
                        if !contact.isGroup {
                            MoodFaceView(mood: findMood(currentMood) ?? findMood("平静"), size: 20, corner: 6)
                        }
                    }
                    if !line1.isEmpty {
                        Text(line1)
                            .font(.system(size: 10.5))
                            .foregroundStyle(theme.palette.muted)
                            .lineLimit(1)
                    }
                    if !line2.isEmpty {
                        Text(line2)
                            .font(.system(size: 10))
                            .foregroundStyle(theme.palette.muted)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: 210)

                HStack(spacing: 0) {
                    Spacer()
                    Button(action: onSearch) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 17))
                            .foregroundStyle(Color(hex: 0x4C4658))
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button(action: onSettings) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x4C4658))
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(height: 64)
            .padding(.horizontal, 4)

            Rectangle()
                .fill(Color(hex: 0xD9D9D9))
                .frame(height: 0.5)
        }
        .background(Color(hex: 0xEDEDED).ignoresSafeArea(edges: .top))
        .task(id: contact.id) {
            state = topBarStore.ensure(contact)
            groupTime = ChatStore.nowTime()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                state = topBarStore.tick(contact)
                groupTime = ChatStore.nowTime()
            }
        }
    }

    private var currentMood: String {
        state.mood.isEmpty ? contact.mood : state.mood
    }

    private func hasCards(_ label: String) -> Bool {
        !(CardStore.shared.topBarPools()[label] ?? []).isEmpty
    }

    private var line1: String {
        if contact.isGroup {
            return "群聊" + (contact.status.isEmpty ? "" : " · \(contact.status)")
        }
        var parts: [String] = []
        if hasCards("天气") && !state.weather.isEmpty { parts.append(state.weather) }
        if hasCards("心情状态") && !state.mood.isEmpty { parts.append(state.mood) }
        if hasCards("对方状态") && !state.status.isEmpty { parts.append(state.status) }
        return parts.joined(separator: " · ")
    }

    private var line2: String {
        if contact.isGroup {
            return "\(groupTime) · 群聊"
        }
        var parts: [String] = []
        if hasCards("时间") && !state.time.isEmpty { parts.append(state.time) }
        if hasCards("空闲状态") && !state.idle.isEmpty { parts.append(state.idle) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - 输入区（正在输入 / 引用条 / ＋ 输入框 ··· 发送）

private struct ChatInputBar: View {
    @EnvironmentObject private var theme: ThemeStore
    let typing: Bool
    let typingText: String
    @Binding var text: String
    let quotedText: String?
    let enterToSend: Bool
    let onSend: () -> Void
    let onDrawCard: () -> Void
    let onPlus: () -> Void
    let onClearQuote: () -> Void
    @FocusState.Binding var inputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if typing {
                TypingIndicatorView(text: typingText)
            }
            if let quotedText {
                HStack(spacing: 8) {
                    QuotePreviewView(raw: quotedText, maxWidth: 320)
                    Spacer(minLength: 0)
                    Button(action: onClearQuote) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x888888))
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.horizontal, 12)
                .padding(.top, 4)
            }
            HStack(alignment: .bottom, spacing: 8) {
                Button(action: onPlus) {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(theme.palette.primary)
                        .frame(width: 36, height: 36)
                        .background(theme.palette.purpleMuted, in: Circle())
                }
                .buttonStyle(.plain)

                TextField("输入消息，长按说话", text: $text, axis: .vertical)
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: 0x1A1A1A))
                    .lineLimit(1...5)
                    .focused($inputFocused)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .frame(minHeight: 36)
                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .onSubmit {
                        if enterToSend { onSend() }
                    }

                Button(action: onDrawCard) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color(hex: 0x555555))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button(action: onSend) {
                    Text("发送")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 36)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
        }
        .background(Color.white.ignoresSafeArea(edges: .bottom))
    }
}

// MARK: - 单条消息

private struct MessageRowView: View {
    @EnvironmentObject private var theme: ThemeStore

    let message: Message
    let contact: Contact
    let memberContact: Contact?
    let userProfile: UserProfile
    let showThought: Bool
    let showMood: Bool
    let onQuote: () -> Void
    let onCopy: () -> Void
    let onWithdraw: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Group {
            if message.withdrawn {
                Text("\(withdrawnBy)撤回了一条消息")
                    .font(.system(size: 13))
                    .italic()
                    .foregroundStyle(Color(hex: 0x999999))
                    .frame(maxWidth: .infinity)
            } else if message.text.hasPrefix("pat:") {
                Text(String(message.text.dropFirst(4)))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color(hex: 0x888888))
                    .kerning(0.5)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity)
            } else if let system = systemText {
                Text(system)
                    .font(.system(size: 12, weight: (systemGreen || systemUrgent) ? .medium : .regular))
                    .foregroundStyle(systemColor)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 1)
                    .frame(maxWidth: .infinity)
            } else {
                normalRow
            }
        }
    }

    private var withdrawnBy: String {
        if message.fromMe { return "你" }
        if !message.senderName.isEmpty { return message.senderName }
        return contact.name.isEmpty ? "对方" : contact.name
    }

    private var systemText: String? {
        let text = message.text
        if text.hasPrefix("sys:") { return String(text.dropFirst(4)) }
        if text.hasPrefix("sysg:") { return String(text.dropFirst(5)) }
        let plain = ["未接听你的通话", "已拒绝你的通话", "未接听来电", "已拒绝来电", "通话已接通"]
        return plain.contains(text) ? text : nil
    }

    private var systemGreen: Bool {
        message.text.hasPrefix("sysg:")
    }

    private var systemUrgent: Bool {
        guard !systemGreen, let system = systemText else { return false }
        return system.contains("拒绝") || system.contains("未接听") || system.contains("取消")
    }

    private var systemColor: Color {
        if systemGreen { return Color(hex: 0x3AA876) }
        if systemUrgent { return Color(hex: 0xE05555) }
        return Color(hex: 0x9A9A9A)
    }

    private var canWithdraw: Bool {
        message.fromMe && !message.withdrawn && message.sentAt > 0 &&
            ChatStore.nowMs() - message.sentAt <= 2 * 60 * 1000
    }

    private var normalRow: some View {
        HStack(alignment: .top, spacing: 0) {
            if !message.fromMe {
                let sender = memberContact ?? contact
                AvatarColumnView(
                    avatar: sender.avatar,
                    time: message.time,
                    imagePath: sender.avatarImage,
                    muted: contact.isGroup && memberContact == nil
                )
                Spacer().frame(width: 10)
            } else {
                Spacer(minLength: 24)
            }

            VStack(alignment: message.fromMe ? .trailing : .leading, spacing: 0) {
                if !message.fromMe && contact.isGroup && !message.senderName.isEmpty {
                    Text(message.senderName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.palette.deep)
                        .padding(.leading, 2)
                        .padding(.bottom, 3)
                }
                if let quote = message.quoteText, !quote.isEmpty {
                    QuotePreviewView(raw: quote)
                    Spacer().frame(height: 4)
                }

                bubble
                    .contextMenu {
                        Button { onQuote() } label: { Label("引用", systemImage: "arrowshape.turn.up.left") }
                        Button { onCopy() } label: { Label("复制", systemImage: "doc.on.doc") }
                        if canWithdraw {
                            Button { onWithdraw() } label: { Label("撤回", systemImage: "arrow.uturn.backward") }
                        }
                        Button(role: .destructive) { onDelete() } label: { Label("删除", systemImage: "trash") }
                    }

                if !message.fromMe {
                    thoughtAndMood
                }
                if message.fromMe && message.readStatus == "已读不回" {
                    Text("已读不回")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.muted)
                        .padding(.top, 4)
                        .padding(.trailing, 2)
                }
            }

            if !message.fromMe {
                Spacer(minLength: 24)
            } else {
                Spacer().frame(width: 10)
                AvatarColumnView(
                    avatar: userProfile.avatar,
                    time: message.time,
                    imagePath: userProfile.avatarImage
                )
            }
        }
    }

    @ViewBuilder
    private var bubble: some View {
        if message.sticker && !message.text.hasPrefix("img:") {
            Text(displayText)
                .font(.system(size: displayText.count <= 2 ? 34 : 18))
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
        } else {
            textBubble(displayText)
        }
    }

    private var displayText: String {
        let text = message.text
        if text.hasPrefix("img:") { return "[图片]" }
        if text.hasPrefix("audio:") { return "[语音]" }
        if text.hasPrefix("mood:") { return text.replacingOccurrences(of: "mood:", with: "") }
        if text.hasPrefix("wcemoji:") { return "[表情]" }
        return text
    }

    private func textBubble(_ text: String) -> some View {
        let fromMe = message.fromMe
        let style = BubbleMetrics.style
        let fill = BubbleMetrics.color(fromMe: fromMe, palette: theme.palette, style: style)
        let hasTail = BubbleMetrics.isWeChatTail(style)
        return Text(text)
            .font(.system(size: 15))
            .lineSpacing(4)
            .foregroundStyle(Color(hex: 0x1A1A1A))
            .padding(.leading, BubbleMetrics.leadingPadding(fromMe: fromMe, style: style))
            .padding(.trailing, BubbleMetrics.trailingPadding(fromMe: fromMe, style: style))
            .padding(.top, BubbleMetrics.topPadding(style: style))
            .padding(.bottom, BubbleMetrics.bottomPadding(style: style))
            .background(fill, in: BubbleMetrics.shape(fromMe: fromMe, style: style))
            .shadow(color: hasTail ? .clear : Color.black.opacity(0.06), radius: 1, x: 0, y: 1)
            .frame(maxWidth: 280, alignment: fromMe ? .trailing : .leading)
    }

    @ViewBuilder
    private var thoughtAndMood: some View {
        let showThoughtBlock = showThought && !message.thought.isEmpty
        let showMoodBlock = showMood && !message.mood.isEmpty
        if showThoughtBlock || showMoodBlock {
            HStack(spacing: 0) {
                if showThoughtBlock {
                    Text(message.thought)
                        .font(.system(size: 11))
                        .italic()
                        .foregroundStyle(theme.palette.muted)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if showThoughtBlock && showMoodBlock {
                    Text("·")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted.opacity(0.45))
                        .padding(.horizontal, 6)
                }
                if showMoodBlock {
                    Text(message.mood)
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.palette.deep)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(theme.palette.primary.opacity(0.12), in: Capsule())
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 0.5)
            )
            .padding(.top, 5)
            .frame(maxWidth: 280, alignment: .leading)
        }
    }
}
