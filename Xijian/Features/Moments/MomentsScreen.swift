import SwiftUI
import PhotosUI
import UIKit

/// 朋友圈（移植自 Android 版 ui/screens/MomentsScreen.kt + data/MomentStore.kt）。
/// 渐变封面 + 我 头像入口、动态卡片、点赞 / 评论面板、右下角发布按钮、编辑 / 删除 / 清空、
/// 最多 9 张图片九宫格与大图查看、联系人动态页。
struct MomentsScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = MomentStore.shared
    @ObservedObject private var chat = ChatStore.shared
    @ObservedObject private var profileStore = UserProfileStore.shared
    /// 全屏覆盖层（编辑面板 / 大图 / 联系人朋友圈页等）打开时，让根视图暂时收起底部「聊天 / 朋友圈」标签栏
    @Binding var tabBarHidden: Bool

    @State private var loaded = false
    @State private var showCompose = false
    @State private var composeText = ""
    @State private var composeImages: [String] = []

    @State private var editingId: Int64?
    @State private var editText = ""
    @State private var editImages: [String] = []
    @State private var editOriginalImages: [String] = []

    @State private var deletingId: Int64?
    @State private var clearAuthor: String?
    @State private var viewingImage: String?
    @State private var commentingId: Int64?
    @State private var commentText = ""
    @State private var replyTo: String?
    @State private var contactAuthor: String?
    @State private var showCoverPicker = false
    @State private var openMenuId: Int64?
    @State private var clock = ChatStore.nowMs()
    @State private var toastText: String?

    private var myName: String {
        let name = profileStore.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "我" : name
    }

    private var hasFullscreenOverlay: Bool {
        showCompose || editingId != nil || showCoverPicker || viewingImage != nil ||
            contactAuthor != nil || deletingId != nil || clearAuthor != nil
    }

    var body: some View {
        ZStack {
            // 封面视觉层：全出血铺到状态栏下方（图片或渐变 + 点阵）
            GeometryReader { proxy in
                VStack(spacing: 0) {
                    MomentsCoverVisual(coverPath: store.coverBg)
                        .frame(height: 180 + proxy.safeAreaInsets.top)
                    Spacer(minLength: 0)
                }
                .ignoresSafeArea()
            }
            VStack(spacing: 0) {
                MomentsCoverHeader(
                    profile: profileStore.profile,
                    onCoverClick: { showCoverPicker = true },
                    onProfileClick: { showToast("个人资料编辑将在阶段 4 移植") }
                )
                if store.moments.isEmpty {
                    MomentsEmptyView()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(store.sortedMoments()) { moment in
                                let isOwn = MomentStore.isMine(moment, myName: myName)
                                MomentRowView(
                                    moment: moment,
                                    contact: contact(for: moment),
                                    userProfile: profileStore.profile,
                                    isOwn: isOwn,
                                    myName: myName,
                                    commenting: commentingId == moment.id,
                                    commentText: commentingId == moment.id ? commentText : "",
                                    replyToName: commentingId == moment.id ? replyTo : nil,
                                    nowMillis: clock,
                                    menuOpen: openMenuId == moment.id,
                                    onMenuOpenChange: { open in openMenuId = open ? moment.id : nil },
                                    onCommentTextChange: { value in
                                        commentText = String(value.prefix(120))
                                    },
                                    onOpenComment: { author in
                                        commentingId = moment.id
                                        replyTo = author
                                        commentText = ""
                                    },
                                    onSendComment: { sendComment() },
                                    onToggleLike: { store.toggleLike(moment.id, myName: myName) },
                                    onEdit: { openEdit(moment) },
                                    onDelete: { deletingId = moment.id },
                                    onOpenContact: {
                                        if !isOwn { contactAuthor = moment.name }
                                    },
                                    onImageClick: { viewingImage = $0 }
                                )
                                Rectangle()
                                    .fill(theme.palette.line)
                                    .frame(height: 0.5)
                            }
                            Spacer().frame(height: 110)
                        }
                    }
                    .simultaneousGesture(
                        TapGesture().onEnded {
                            if openMenuId != nil { openMenuId = nil }
                        }
                    )
                }
            }

            // 右下角发布按钮
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        openCompose()
                    } label: {
                        MaterialIcon(name: "ic_edit", size: 23)
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(theme.palette.primary, in: Circle())
                            .shadow(color: Color.black.opacity(0.22), radius: 6, x: 0, y: 3)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 20)
                    .padding(.bottom, 28)
                }
            }

            if let author = contactAuthor {
                ContactMomentsOverlayView(
                    author: author,
                    myName: myName,
                    onBack: { contactAuthor = nil },
                    onDelete: { deletingId = $0 },
                    onClear: { clearAuthor = author },
                    onImageClick: { viewingImage = $0 },
                    onToggleLike: { id in store.toggleLike(id, myName: myName) }
                )
                .zIndex(2)
            }

            if showCompose {
                BottomSheetContainer(maxHeight: 560, onDismiss: { cancelCompose() }) {
                    MomentEditorContent(
                        title: "发朋友圈",
                        text: $composeText,
                        images: composeImages,
                        onAddImages: { paths in
                            composeImages = Array((composeImages + paths).prefix(9))
                        },
                        onRemoveImage: { path in
                            composeImages.removeAll { $0 == path }
                            ImageFiles.delete(path)
                        },
                        onCancel: { cancelCompose() },
                        onSave: { publishMoment() },
                        saveEnabled: !composeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !composeImages.isEmpty,
                        saveLabel: "发布"
                    )
                }
                .zIndex(3)
            }

            if editingId != nil, let editingMoment = editingId.flatMap({ store.moment($0) }) {
                BottomSheetContainer(maxHeight: 560, onDismiss: { cancelEdit() }) {
                    MomentEditorContent(
                        title: "编辑朋友圈",
                        text: $editText,
                        images: editImages,
                        onAddImages: { paths in
                            editImages = Array((editImages + paths).prefix(9))
                        },
                        onRemoveImage: { path in
                            editImages.removeAll { $0 == path }
                            if !editOriginalImages.contains(path) { ImageFiles.delete(path) }
                        },
                        onCancel: { cancelEdit() },
                        onSave: { saveEdit() },
                        saveEnabled: !editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !editImages.isEmpty,
                        saveLabel: "保存"
                    )
                }
                .zIndex(3)
                .id(editingMoment.id)
            }

            if showCoverPicker {
                BottomSheetContainer(maxHeight: 340, onDismiss: { showCoverPicker = false }) {
                    CoverPickerContent(
                        onPickImage: { path in
                            store.setCover(path)
                            showCoverPicker = false
                        },
                        onReset: {
                            store.resetCover()
                            showCoverPicker = false
                        },
                        onCancel: { showCoverPicker = false }
                    )
                }
                .zIndex(3)
            }

            if let deletingId, let moment = store.moment(deletingId) {
                CardDialogContainer(onDismiss: { self.deletingId = nil }) {
                    ConfirmMomentCard(
                        title: "删除这条朋友圈？",
                        text: "删除后无法恢复。",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            store.delete(moment.id)
                            self.deletingId = nil
                        },
                        onDismiss: { self.deletingId = nil }
                    )
                }
                .zIndex(4)
            }

            if let clearTarget = clearAuthor {
                CardDialogContainer(onDismiss: { clearAuthor = nil }) {
                    ConfirmMomentCard(
                        title: "清空「\(clearTarget)」的朋友圈？",
                        text: "TA 发布的所有朋友圈都会被删除。",
                        confirmText: "清空",
                        danger: true,
                        onConfirm: {
                            store.clearAuthor(clearTarget, myName: myName)
                            clearAuthor = nil
                        },
                        onDismiss: { clearAuthor = nil }
                    )
                }
                .zIndex(4)
            }

            if let viewingImage {
                ZoomableImageOverlay(path: viewingImage, onDismiss: { self.viewingImage = nil })
                    .zIndex(5)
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
                        .padding(.bottom, 96)
                }
                .zIndex(6)
            }
        }
        .background(theme.palette.bg.ignoresSafeArea())
        .onChange(of: hasFullscreenOverlay) { _, hidden in
            tabBarHidden = hidden
        }
        .onDisappear {
            tabBarHidden = false
        }
        .task {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
            }
            if AppEnvironment.demoMode == "moments-editor" {
                openCompose()
            }
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                clock = ChatStore.nowMs()
                tick += 1
                if tick % 2 == 0 {
                    store.autoTick(contacts: chat.contacts)
                }
            }
        }
    }

    // MARK: - 逻辑

    private func contact(for moment: Moment) -> Contact? {
        chat.contacts.first { $0.name == moment.name && !$0.isGroup }
    }

    private func openCompose() {
        composeText = ""
        composeImages = []
        showCompose = true
    }

    private func cancelCompose() {
        composeImages.forEach { ImageFiles.delete($0) }
        composeImages = []
        composeText = ""
        showCompose = false
    }

    private func publishMoment() {
        let text = composeText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty && composeImages.isEmpty {
            showToast("请输入内容或添加图片")
            return
        }
        guard let moment = store.publish(text: text, images: composeImages, profile: profileStore.profile) else {
            showToast("发布失败，请重试")
            return
        }
        showToast("发布成功")
        composeText = ""
        composeImages = []
        showCompose = false
        store.scheduleReactions(momentId: moment.id, contacts: chat.contacts)
    }

    private func openEdit(_ moment: Moment) {
        editingId = moment.id
        editText = moment.text
        editImages = moment.images
        editOriginalImages = moment.images
    }

    private func resetEditState() {
        editingId = nil
        editText = ""
        editImages = []
        editOriginalImages = []
    }

    private func cancelEdit() {
        editImages.filter { !editOriginalImages.contains($0) }.forEach { ImageFiles.delete($0) }
        resetEditState()
    }

    private func saveEdit() {
        guard let id = editingId else { return }
        editOriginalImages.filter { !editImages.contains($0) }.forEach { ImageFiles.delete($0) }
        let newText = editText.trimmingCharacters(in: .whitespacesAndNewlines)
        let newImages = editImages
        store.update(id) { moment in
            moment.text = newText
            moment.images = newImages
            moment.chatCard = moment.chatCard && newImages.count == 1 && newText.isEmpty
        }
        resetEditState()
        showToast("已保存")
    }

    private func sendComment() {
        guard let id = commentingId else { return }
        let text = commentText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return }
        guard let moment = store.moment(id) else { return }
        let replyTarget = replyTo
        store.addComment(id, author: myName, text: text, replyTo: replyTarget ?? "")
        commentingId = nil
        commentText = ""
        replyTo = nil

        let contact: Contact?
        if let replyTarget, !replyTarget.isEmpty {
            contact = chat.contacts.first { $0.name == replyTarget && !$0.isGroup }
        } else if moment.isContactPost {
            contact = chat.contacts.first { $0.name == moment.name && !$0.isGroup }
        } else {
            contact = nil
        }
        guard let contact, !contact.isGroup else { return }
        let probability = ProbabilityStore.shared.contact(contact.id)
        Task {
            let delayMs = Int64.random(in: 1800...4600)
            try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
            if Double.random(in: 0..<100) < Double(probability.replyMomentProb) {
                let reply = CardStore.shared.randomCardText(contactName: contact.name, messageCardProb: probability.messageCardProb)
                if !reply.isEmpty {
                    store.addComment(id, author: contact.name, text: reply, replyTo: myName)
                }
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

// MARK: - 封面视觉与头部

/// 封面视觉：自定义封面图或主题渐变 + 白色点阵（全出血，铺到状态栏下方）。
private struct MomentsCoverVisual: View {
    @EnvironmentObject private var theme: ThemeStore
    let coverPath: String

    var body: some View {
        ZStack {
            if !coverPath.isEmpty, let image = ImageFiles.load(coverPath) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [theme.palette.light, theme.palette.primary, theme.palette.deep],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .overlay(
            Canvas { context, size in
                let color = Color.white.opacity(0.09)
                let step: CGFloat = 54
                var y: CGFloat = step / 2
                while y < size.height {
                    var x: CGFloat = step / 2
                    while x < size.width {
                        context.fill(Path(ellipseIn: CGRect(x: x - 1.6, y: y - 1.6, width: 3.2, height: 3.2)), with: .color(color))
                        x += step
                    }
                    y += step
                }
            }
            .allowsHitTesting(false)
        )
    }
}

private struct MomentsCoverHeader: View {
    @EnvironmentObject private var theme: ThemeStore
    let profile: UserProfile
    let onCoverClick: () -> Void
    let onProfileClick: () -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear

            Button(action: onProfileClick) {
                ContactAvatar(
                    avatarText: profile.avatar,
                    imagePath: profile.avatarImage,
                    size: 54,
                    corner: 13,
                    backgroundColor: .clear,
                    fontSize: 20
                )
                .frame(width: 58, height: 58)
                .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.5), lineWidth: 2)
                )
            }
            .buttonStyle(.plain)
            .padding(.trailing, 18)
            .padding(.bottom, 16)
        }
        .frame(height: 180)
        .contentShape(Rectangle())
        .onTapGesture(perform: onCoverClick)
    }
}

private struct MomentsEmptyView: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        VStack(spacing: 12) {
            MaterialIcon(name: "ic_edit", size: 48)
                .foregroundStyle(theme.palette.purpleMuted)
            Text("还没有动态，发一条吧")
                .font(.system(size: 14))
                .foregroundStyle(theme.palette.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 70)
        .background(theme.palette.bg)
    }
}

// MARK: - 单条动态

private struct MomentRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    let moment: Moment
    let contact: Contact?
    let userProfile: UserProfile
    let isOwn: Bool
    let myName: String
    let commenting: Bool
    let commentText: String
    let replyToName: String?
    let nowMillis: Int64
    let menuOpen: Bool
    let onMenuOpenChange: (Bool) -> Void
    let onCommentTextChange: (String) -> Void
    let onOpenComment: (String?) -> Void
    let onSendComment: () -> Void
    let onToggleLike: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onOpenContact: () -> Void
    let onImageClick: (String) -> Void

    private var displayName: String {
        moment.name.isEmpty ? "我" : moment.name
    }

    private var avatarText: String {
        contact?.avatar ?? moment.avatar
    }

    private var avatarImagePath: String {
        if let contact, !contact.avatarImage.isEmpty { return contact.avatarImage }
        return moment.avatarImage
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button(action: onOpenContact) {
                ContactAvatar(
                    avatarText: avatarText,
                    imagePath: avatarImagePath,
                    size: 40,
                    corner: 10,
                    backgroundColor: theme.palette.primary,
                    fontSize: 15
                )
            }
            .buttonStyle(.plain)
            .disabled(isOwn)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Button(action: onOpenContact) {
                        Text(displayName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.palette.primary)
                    }
                    .buttonStyle(.plain)
                    .disabled(isOwn)
                    if moment.isDiary {
                        Text("日记")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(theme.palette.deep)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
                Spacer().frame(height: 4)

                if !moment.lines.isEmpty {
                    MomentLinesCardView(moment: moment)
                } else if !moment.text.isEmpty {
                    Text(moment.text)
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0x333333))
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer().frame(height: 6)
                }

                if !moment.images.isEmpty {
                    Spacer().frame(height: 2)
                    MomentImageGrid(moment: moment, onImageClick: onImageClick)
                    Spacer().frame(height: 8)
                }

                HStack(spacing: 0) {
                    Text(formatMomentTime(createdAt: moment.createdAt, fallback: moment.time, now: nowMillis))
                        .font(.system(size: 12))
                        .foregroundStyle(theme.palette.muted)
                    Spacer()
                    Button {
                        onMenuOpenChange(true)
                    } label: {
                        MaterialIcon(name: "ic_more_horiz", size: 18)
                            .foregroundStyle(theme.palette.primary)
                            .frame(width: 30, height: 30)
                            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .topTrailing) {
                        if menuOpen {
                            MomentMenuRow(
                                isOwn: isOwn,
                                isDiary: moment.isDiary,
                                onLike: {
                                    onMenuOpenChange(false)
                                    onToggleLike()
                                },
                                onComment: {
                                    onMenuOpenChange(false)
                                    onOpenComment(nil)
                                },
                                onEdit: {
                                    onMenuOpenChange(false)
                                    onEdit()
                                },
                                onDelete: {
                                    onMenuOpenChange(false)
                                    onDelete()
                                }
                            )
                            .fixedSize()
                            .offset(y: -36)
                        }
                    }
                }

                let likesLabel = Self.likesLabel(moment)
                if !likesLabel.isEmpty || !moment.comments.isEmpty {
                    Spacer().frame(height: 6)
                    VStack(alignment: .leading, spacing: 0) {
                        if !likesLabel.isEmpty {
                            HStack(alignment: .top, spacing: 4) {
                                MaterialIcon(name: "ic_favorite_border", size: 13)
                                    .foregroundStyle(theme.palette.primary)
                                    .padding(.top, 2)
                                Text(likesLabel)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(theme.palette.primary)
                                    .lineSpacing(3)
                                Spacer(minLength: 0)
                            }
                        }
                        if !moment.comments.isEmpty {
                            if !likesLabel.isEmpty {
                                Rectangle()
                                    .fill(theme.palette.line)
                                    .frame(height: 0.5)
                                    .padding(.vertical, 4)
                            }
                            ForEach(Array(moment.comments.enumerated()), id: \.offset) { _, comment in
                                VStack(alignment: .leading, spacing: 1) {
                                    Button {
                                        onOpenComment(comment.author)
                                    } label: {
                                        (
                                            Text(Self.commentLabel(comment))
                                                .foregroundStyle(theme.palette.primary)
                                                .fontWeight(.medium)
                                            + Text("：" + comment.text).foregroundStyle(Color(hex: 0x555555))
                                        )
                                        .font(.system(size: 12.5))
                                        .lineSpacing(3)
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                    let replyAt = comment.createdAt > 0 ? comment.createdAt : moment.createdAt
                                    if replyAt > 0 {
                                        Text(formatReplyTime(createdAt: replyAt, now: nowMillis))
                                            .font(.system(size: 10))
                                            .foregroundStyle(theme.palette.muted.opacity(0.8))
                                            .frame(maxWidth: .infinity, alignment: .trailing)
                                    }
                                }
                                .padding(.vertical, 1)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                if commenting {
                    Spacer().frame(height: 8)
                    HStack(spacing: 6) {
                        TextField(
                            replyToName?.isEmpty == false ? "回复 \(replyToName ?? "")：" : "写评论...",
                            text: Binding(get: { commentText }, set: { onCommentTextChange($0) })
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.text)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(theme.palette.purpleMuted, lineWidth: 1)
                        )
                        Button(action: onSendComment) {
                            Text("发送")
                                .font(.system(size: 13))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
    }

    static func likesLabel(_ moment: Moment) -> String {
        if !moment.likeNames.isEmpty {
            let names = moment.likeNames.joined(separator: "、")
            return moment.likes > moment.likeNames.count ? "\(names) 等 \(moment.likes) 人" : names
        }
        return moment.likes > 0 ? "\(moment.likes) 人赞" : ""
    }

    static func commentLabel(_ comment: MomentComment) -> String {
        comment.replyTo.isEmpty ? comment.author : "\(comment.author) 回复 \(comment.replyTo)"
    }
}

private struct MomentMenuRow: View {
    let isOwn: Bool
    let isDiary: Bool
    let onLike: () -> Void
    let onComment: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            MomentMenuItemView(icon: "ic_thumb_up", label: "点赞", danger: false, action: onLike)
            MomentMenuItemView(icon: "ic_chat_bubble_outline", label: "评论", danger: false, action: onComment)
            if isOwn && !isDiary {
                MomentMenuItemView(icon: "ic_edit", label: "编辑", danger: false, action: onEdit)
                MomentMenuItemView(icon: "ic_delete_outline", label: "删除", danger: true, action: onDelete)
            }
        }
        .padding(3)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: Color.black.opacity(0.16), radius: 8, x: 0, y: 3)
    }
}

private struct MomentMenuItemView: View {
    let icon: String
    let label: String
    let danger: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                MaterialIcon(name: icon, size: 13)
                Text(label)
                    .font(.system(size: 11))
                    .lineLimit(1)
            }
            .foregroundStyle(danger ? Color(hex: 0xE74C3C) : Color(hex: 0x555555))
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 图片九宫格

private struct MomentImageGrid: View {
    let moment: Moment
    let onImageClick: (String) -> Void

    var body: some View {
        let images = Array(moment.images.prefix(9))
        if !images.isEmpty {
            let isChatCard = moment.chatCard || (moment.isContactPost && images.count == 1 && moment.text.isEmpty)
            if isChatCard {
                let ratio = MomentImageRatio.ratio(of: images[0])
                MomentImageView(path: images[0], contentMode: .fit)
                    .frame(width: 220, height: 220 / max(ratio, 0.3))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color(hex: 0x8B7AB8).opacity(0.25), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { onImageClick(images[0]) }
            } else {
                let columns = images.count == 1 ? 1 : ((images.count == 2 || images.count == 4) ? 2 : 3)
                let cell: CGFloat = columns == 1 ? 200 : (columns == 2 ? 96 : 86)
                let rows: [[String]] = stride(from: 0, to: images.count, by: columns).map { start in
                    Array(images[start..<min(start + columns, images.count)])
                }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(rows.indices, id: \.self) { rowIndex in
                        HStack(spacing: 4) {
                            ForEach(rows[rowIndex], id: \.self) { path in
                                MomentImageView(path: path, contentMode: .fill)
                                    .frame(width: cell, height: cell)
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    .contentShape(Rectangle())
                                    .onTapGesture { onImageClick(path) }
                            }
                        }
                    }
                }
            }
        }
    }
}

enum MomentImageRatio {
    private static var cache: [String: CGFloat] = [:]

    static func ratio(of path: String) -> CGFloat {
        if let cached = cache[path] { return cached }
        var value: CGFloat = 0.75
        if let image = ImageFiles.load(path), image.size.height > 0 {
            value = image.size.width / image.size.height
        }
        cache[path] = value
        return value
    }
}

private struct MomentImageView: View {
    @EnvironmentObject private var theme: ThemeStore
    let path: String
    var contentMode: ContentMode = .fill

    var body: some View {
        if let image = ImageFiles.load(path) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: contentMode)
        } else {
            ZStack {
                theme.palette.line
                Text("图片")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.palette.muted)
            }
        }
    }
}

// MARK: - 编辑器（发 / 编辑朋友圈，贴底面板）

private struct MomentEditorContent: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    @Binding var text: String
    let images: [String]
    let onAddImages: ([String]) -> Void
    let onRemoveImage: (String) -> Void
    let onCancel: () -> Void
    let onSave: () -> Void
    let saveEnabled: Bool
    let saveLabel: String

    @State private var pickerItems: [PhotosPickerItem] = []

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color(hex: 0x333333))
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
            Spacer().frame(height: 14)

            TextField("这一刻的想法...", text: $text, axis: .vertical)
                .font(.system(size: 14))
                .foregroundStyle(Color(hex: 0x333333))
                .lineSpacing(4)
                .padding(12)
                .frame(minHeight: 130, alignment: .topLeading)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(theme.palette.purpleMuted, lineWidth: 1)
                )
                .onChange(of: text) { _, newValue in
                    if newValue.count > 500 { text = String(newValue.prefix(500)) }
                }

            Spacer().frame(height: 12)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(images.prefix(9).enumerated()), id: \.offset) { _, path in
                    ZStack(alignment: .topTrailing) {
                        MomentImageView(path: path, contentMode: .fill)
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(theme.palette.line, lineWidth: 1)
                            )
                        Button {
                            onRemoveImage(path)
                        } label: {
                            MaterialIcon(name: "ic_close", size: 12)
                                .foregroundStyle(.white)
                                .frame(width: 20, height: 20)
                                .background(Color.black.opacity(0.5), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .offset(x: -3, y: 3)
                    }
                    .frame(width: 72, height: 72)
                }
                if images.count < 9 {
                    PhotosPicker(
                        selection: $pickerItems,
                        maxSelectionCount: max(1, 9 - images.count),
                        matching: .images
                    ) {
                        MaterialIcon(name: "ic_add", size: 24)
                            .foregroundStyle(theme.palette.primary)
                            .frame(width: 72, height: 72)
                            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(theme.palette.purpleMuted, lineWidth: 1.5)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .onChange(of: pickerItems) { _, items in
                guard !items.isEmpty else { return }
                let picked = items
                Task {
                    var saved: [String] = []
                    for (index, item) in picked.enumerated() {
                        if let data = try? await item.loadTransferable(type: Data.self),
                           let image = UIImage(data: data),
                           let path = ImageFiles.saveImage(
                            image,
                            prefix: "moment_\(Int(Date().timeIntervalSince1970 * 1000))_\(index)",
                            maxWidth: 1440
                           ) {
                            saved.append(path)
                        }
                    }
                    pickerItems = []
                    if !saved.isEmpty { onAddImages(saved) }
                }
            }

            Spacer().frame(height: 16)
            HStack(spacing: 10) {
                Button(action: onCancel) {
                    Text("取消")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0x666666))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Color(hex: 0xF2F0F6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                Button(action: onSave) {
                    Text(saveLabel)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            saveEnabled ? theme.palette.primary : theme.palette.purpleMuted,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!saveEnabled)
            }
            Spacer().frame(height: 6)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 20)
    }
}

// MARK: - 更换封面（贴底面板）

private struct CoverPickerContent: View {
    @EnvironmentObject private var theme: ThemeStore
    let onPickImage: (String) -> Void
    let onReset: () -> Void
    let onCancel: () -> Void

    @State private var coverItem: PhotosPickerItem?

    var body: some View {
        VStack(spacing: 0) {
            Text("更换背景")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color(hex: 0x333333))
                .padding(.bottom, 16)
            PhotosPicker(selection: $coverItem, matching: .images) {
                HStack(spacing: 8) {
                    MaterialIcon(name: "ic_image", size: 19)
                        .foregroundStyle(theme.palette.primary)
                    Text("选择图片")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0x333333))
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            Spacer().frame(height: 8)
            Button(action: onReset) {
                HStack(spacing: 8) {
                    MaterialIcon(name: "ic_restore", size: 19)
                        .foregroundStyle(theme.palette.muted)
                    Text("恢复默认背景")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0x333333))
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            Spacer().frame(height: 12)
            Button(action: onCancel) {
                Text("取消")
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: 0x666666))
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(Color(hex: 0xF2F0F6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 22)
        .onChange(of: coverItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data),
                   let path = ImageFiles.saveImage(image, prefix: "moment_cover", maxWidth: 1440) {
                    coverItem = nil
                    onPickImage(path)
                } else {
                    coverItem = nil
                }
            }
        }
    }
}

// MARK: - 确认弹窗卡片

private struct ConfirmMomentCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let text: String
    let confirmText: String
    let danger: Bool
    let onConfirm: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 8)
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(3)
            Spacer().frame(height: 16)
            HStack(spacing: 10) {
                Button(action: onDismiss) {
                    Text("取消")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(hex: 0x666666))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color(hex: 0xF2F0F6), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
                Button(action: onConfirm) {
                    Text(confirmText)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(danger ? Color(hex: 0xE05555) : theme.palette.primary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 联系人朋友圈页（点头像 / 昵称进入）

private struct ContactMomentsOverlayView: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = MomentStore.shared
    @ObservedObject private var profileStore = UserProfileStore.shared

    let author: String
    let myName: String
    let onBack: () -> Void
    let onDelete: (Int64) -> Void
    let onClear: () -> Void
    let onImageClick: (String) -> Void
    let onToggleLike: (Int64) -> Void

    @State private var clock = ChatStore.nowMs()

    private var authorMoments: [Moment] {
        store.sortedMoments().filter { $0.name == author && !MomentStore.isMine($0, myName: myName) }
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Button(action: onBack) {
                        MaterialIcon(name: "ic_chevron_left", size: 22)
                            .foregroundStyle(theme.palette.deep)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button(action: onClear) {
                        Text("清空")
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: 0xC75B6E))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                Text("\(author) 的朋友圈")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
            }
            .frame(height: 52)
            .padding(.horizontal, 4)
            .background(theme.palette.surface.ignoresSafeArea(edges: .top))

            Rectangle()
                .fill(theme.palette.line)
                .frame(height: 0.5)

            if authorMoments.isEmpty {
                VStack(spacing: 8) {
                    Text("TA 还没有发过朋友圈")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(authorMoments) { moment in
                            MomentRowView(
                                moment: moment,
                                contact: nil,
                                userProfile: profileStore.profile,
                                isOwn: false,
                                myName: myName,
                                commenting: false,
                                commentText: "",
                                replyToName: nil,
                                nowMillis: clock,
                                menuOpen: false,
                                onMenuOpenChange: { _ in },
                                onCommentTextChange: { _ in },
                                onOpenComment: { _ in },
                                onSendComment: {},
                                onToggleLike: { onToggleLike(moment.id) },
                                onEdit: {},
                                onDelete: { onDelete(moment.id) },
                                onOpenContact: {},
                                onImageClick: onImageClick
                            )
                            Rectangle()
                                .fill(theme.palette.line)
                                .frame(height: 0.5)
                        }
                        Spacer().frame(height: 40)
                    }
                }
            }
        }
        .background(theme.palette.bg.ignoresSafeArea())
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                clock = ChatStore.nowMs()
            }
        }
    }
}

// MARK: - 字卡信纸样式（对应 Android MomentLinesCard，日记/信件同步的动态用）

private struct MomentLinesCardView: View {
    @EnvironmentObject private var theme: ThemeStore
    let moment: Moment

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(moment.lines.indices, id: \.self) { index in
                HStack(alignment: .center, spacing: 7) {
                    Text(moment.avatar)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    Text(moment.lines[index])
                        .font(.system(size: 14))
                        .foregroundStyle(theme.palette.text)
                        .lineSpacing(4)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(theme.palette.line, lineWidth: 0.6)
                        )
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(Color(hex: 0xFBFAFD), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.palette.soft, lineWidth: 0.8)
        )
        .padding(.bottom, 6)
    }
}

// MARK: - 时间格式

func formatMomentTime(createdAt: Int64, fallback: String, now: Int64) -> String {
    if createdAt <= 0 { return fallback }
    let diff = max(now - createdAt, 0)
    if diff < 60_000 { return "刚刚" }
    if diff < 3_600_000 { return "\(diff / 60_000)分钟前" }
    if diff < 86_400_000 { return "\(diff / 3_600_000)小时前" }
    if diff < 604_800_000 { return "\(diff / 86_400_000)天前" }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateFormat = "M月d日"
    return formatter.string(from: Date(timeIntervalSince1970: Double(createdAt) / 1000))
}

func formatReplyTime(createdAt: Int64, now: Int64) -> String {
    if createdAt <= 0 { return "" }
    let diff = max(now - createdAt, 0)
    if diff < 60_000 { return "刚刚" }
    if diff < 3_600_000 { return "\(diff / 60_000)分钟前" }
    if diff < 86_400_000 { return "\(diff / 3_600_000)小时前" }
    return "\(diff / 86_400_000)天前"
}
