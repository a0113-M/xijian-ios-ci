import SwiftUI
import PhotosUI
import UIKit

/// 聊天设置（移植自 Android 版 ChatSettingsScreen.kt）。
/// 联系人 / 群聊资料、聊天背景、回复速度、已读不回、想法情绪开关、输入中提示、回车发送、占卜入口、清空记录、删除联系人。
struct ChatSettingsScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = ChatStore.shared
    @ObservedObject private var settingsStore = ChatSettingsStore.shared

    let contactId: Int64
    let onBack: () -> Void
    let onDeleted: () -> Void

    @State private var settings = ChatSettings()
    @State private var loaded = false
    @State private var groupMemberIds: [Int64] = []

    @State private var showSpeedDialog = false
    @State private var showTypingDialog = false
    @State private var showClearConfirm = false
    @State private var showDeleteConfirm = false
    @State private var showGroupMembers = false
    @State private var showDivineEntry = false
    @State private var showEditContact = false
    @State private var showPhotoPicker = false
    @State private var photoItem: PhotosPickerItem?

    @State private var toastText: String?

    private var contact: Contact? { store.contact(contactId) }

    private static let backgroundOptions: [(value: String, hex: String)] = [
        ("", "#EDEDED"),
        ("#FDEEF0", "#FDEEF0"),
        ("#FDF3E3", "#FDF3E3"),
        ("#E8F4EC", "#E8F4EC"),
        ("#E9F0F9", "#E9F0F9"),
        ("#F1EBF8", "#F1EBF8"),
        ("#FDEEE4", "#FDEEE4")
    ]

    var body: some View {
        VStack(spacing: 0) {
            topBar
            if let contact {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        profileRow(contact)
                        SectionHeaderView(text: contact.isGroup ? "群聊资料" : "联系人")
                        SettingActionRow(
                            icon: "ic_edit",
                            title: contact.isGroup ? "群名和群头像" : "昵称与头像",
                            onClick: { showEditContact = true }
                        )

                        if contact.isGroup {
                            SectionHeaderView(text: "群聊")
                            SettingActionRow(
                                icon: "ic_group",
                                title: "群成员",
                                subtitle: "选择群聊里会出现哪些联系人",
                                value: "\(groupMemberIds.count) 人",
                                onClick: { showGroupMembers = true }
                            )
                        }

                        backgroundRow

                        if !contact.isGroup {
                            SettingActionRow(
                                icon: "ic_auto_awesome",
                                title: "人设 · 世界书",
                                subtitle: "调整 TA 的性格和背景设定",
                                value: "即将支持",
                                onClick: {}
                            )
                        }

                        SectionHeaderView(text: "聊天")
                        SettingActionRow(
                            icon: "ic_schedule",
                            title: "回复速度",
                            value: formatReplySpeed(settings.replyMinSec, settings.replyMaxSec),
                            onClick: { showSpeedDialog = true }
                        )
                        SettingSwitchRow(
                            icon: "ic_mark_chat_read",
                            title: "已读不回",
                            subtitle: "开启后按「已读不回概率」随机不回复；关闭时每条消息都会回复",
                            checked: settings.readOnly,
                            onChange: { settings.readOnly = $0; save() }
                        )
                        SettingSwitchRow(
                            icon: "ic_send",
                            title: "主动发消息",
                            subtitle: "你没发消息时，TA 可能主动找你",
                            checked: settings.proactive,
                            onChange: { settings.proactive = $0; save() }
                        )
                        if contact.isGroup {
                            SettingSwitchRow(
                                icon: "ic_alternate_email",
                                title: "相互 @",
                                subtitle: "允许群成员在回复里 @ 你或其他群成员",
                                checked: settings.allowMention,
                                onChange: { settings.allowMention = $0; save() }
                            )
                            SettingSwitchRow(
                                icon: "ic_format_quote",
                                title: "相互引用",
                                subtitle: "群成员之间可以互相引用消息；引用你的话始终允许",
                                checked: settings.allowQuote,
                                onChange: { settings.allowQuote = $0; save() }
                            )
                        }
                        SettingSwitchRow(
                            icon: "ic_psychology",
                            title: "显示想法",
                            subtitle: "TA 消息下方显示内心想法",
                            checked: settings.showThought,
                            onChange: { settings.showThought = $0; save() }
                        )
                        SettingSwitchRow(
                            icon: "ic_mood",
                            title: "显示情绪",
                            subtitle: "TA 消息下方显示情绪",
                            checked: settings.showMood,
                            onChange: { settings.showMood = $0; save() }
                        )
                        SettingSwitchRow(
                            icon: "ic_auto_awesome",
                            title: "解读悬浮球",
                            subtitle: "聊天右下角显示解读悬浮球入口",
                            checked: settings.interpretBall,
                            onChange: { settings.interpretBall = $0; save() }
                        )
                        SettingSwitchRow(
                            icon: "ic_call",
                            title: "通话内容同步到聊天",
                            subtitle: "通话里的对话默认也显示在聊天界面",
                            checked: settings.callChatToMain,
                            onChange: { settings.callChatToMain = $0; save() }
                        )
                        SettingActionRow(
                            icon: "ic_call",
                            title: "通话记录",
                            subtitle: "查看每次通话的对话内容",
                            onClick: { showToast("通话记录将在后续阶段移植") }
                        )
                        SettingActionRow(
                            icon: "ic_mark_chat_read",
                            title: "输入中提示",
                            value: settings.typingText,
                            onClick: { showTypingDialog = true }
                        )
                        SettingSwitchRow(
                            icon: "ic_send",
                            title: "回车键发送",
                            subtitle: "开启后键盘回车键改为发送；关闭时回车键换行（默认）",
                            checked: settings.enterToSend,
                            onChange: { settings.enterToSend = $0; save() }
                        )

                        SectionHeaderView(text: "占卜")
                        SettingActionRow(
                            icon: "ic_auto_awesome",
                            title: "占卜入口位置",
                            subtitle: contact.isGroup ? "在群聊列表里进入群聊专属占卜界面" : "在联系人列表里进入 TA 的专属占卜界面",
                            value: divineEntryLabel(settings.divineEntry),
                            onClick: { showDivineEntry = true }
                        )

                        SectionHeaderView(text: "其他")
                        SettingActionRow(
                            icon: "ic_delete_sweep",
                            title: "清空聊天记录",
                            subtitle: contact.isGroup ? "删除群聊的全部聊天消息" : "删除和 TA 的全部聊天消息",
                            danger: true,
                            onClick: { showClearConfirm = true }
                        )
                        SettingActionRow(
                            icon: "ic_delete_outline",
                            title: contact.isGroup ? "删除群聊" : "删除联系人",
                            subtitle: contact.isGroup ? "删除后群聊记录会一起清除" : "删除后聊天记录会一起清除",
                            danger: true,
                            onClick: { showDeleteConfirm = true }
                        )
                        Spacer().frame(height: 28)
                    }
                }
            }
        }
        .background(theme.palette.surface.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if let toastText {
                Text(toastText)
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Color.black.opacity(0.72), in: Capsule())
                    .padding(.bottom, 30)
            }
        }
        .onAppear {
            if !loaded {
                loaded = true
                settings = settingsStore.read(contactId)
                groupMemberIds = GroupStore.shared.members(of: contactId)
            }
            if AppEnvironment.demoMode == "speed" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { showSpeedDialog = true }
            }
        }
        .cardDialog(isPresented: $showSpeedDialog) {
            CardDialogContainer(height: 350, onDismiss: { showSpeedDialog = false }) {
                ReplySpeedCard(minSec: settings.replyMinSec, maxSec: settings.replyMaxSec, onSave: { minSec, maxSec in
                    settings.replyMinSec = minSec
                    settings.replyMaxSec = maxSec
                    save()
                }, onDismiss: { showSpeedDialog = false })
            }
        }
        .cardDialog(isPresented: $showTypingDialog) {
            CardDialogContainer(height: 200, onDismiss: { showTypingDialog = false }) {
                TypingTextCard(initial: settings.typingText, onSave: { text in
                    settings.typingText = text
                    save()
                }, onDismiss: { showTypingDialog = false })
            }
        }
        .cardDialog(isPresented: $showGroupMembers) {
            CardDialogContainer(height: 500, onDismiss: { showGroupMembers = false }) {
                GroupMembersCard(
                    members: store.contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" },
                    selectedIds: Set(groupMemberIds),
                    onSave: { ids in
                        groupMemberIds = ids
                        store.updateGroupMembers(groupId: contactId, memberIds: ids)
                    },
                    onDismiss: { showGroupMembers = false }
                )
            }
        }
        .cardDialog(isPresented: $showDivineEntry) {
            CardDialogContainer(height: 290, onDismiss: { showDivineEntry = false }) {
                DivineEntryCard(current: settings.divineEntry, onSelect: { value in
                    settings.divineEntry = value
                    save()
                }, onDismiss: { showDivineEntry = false })
            }
        }
        .cardDialog(isPresented: $showEditContact) {
            if let contact {
                CardDialogContainer(height: 300, onDismiss: { showEditContact = false }) {
                    ContactEditCard(contact: contact, onSave: { name, avatar in
                        store.updateContact(
                            contactId,
                            name: name,
                            avatar: avatar,
                            isGroup: contact.isGroup,
                            avatarImage: contact.avatarImage
                        )
                    }, onDismiss: { showEditContact = false })
                }
            }
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    saveBackgroundImage(image)
                }
                photoItem = nil
            }
        }
        .alert("清空聊天记录", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                store.clearMessages(contactId)
                showToast("已清空聊天记录")
            }
        } message: {
            Text("清空后本机将不再保留与「\(contact?.name ?? "")」的聊天消息，且无法恢复。")
        }
        .alert(
            (contact?.isGroup ?? false) ? "删除群聊" : "删除联系人",
            isPresented: $showDeleteConfirm
        ) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                store.deleteContact(contactId)
                onDeleted()
            }
        } message: {
            let name = contact?.name ?? ""
            Text((contact?.isGroup ?? false)
                ? "删除「\(name)」后，群聊记录会一起删除，且无法恢复。"
                : "删除「\(name)」后，聊天记录会一起删除，且无法恢复。")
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
            Text("聊天设置")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .frame(height: 52)
        .padding(.horizontal, 4)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private func profileRow(_ contact: Contact) -> some View {
        HStack(spacing: 14) {
            ContactAvatar(
                avatarText: contact.avatar,
                imagePath: contact.avatarImage,
                size: 56,
                corner: 8,
                backgroundColor: contact.isGroup ? theme.palette.muted : theme.palette.primary,
                fontSize: 22
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(contact.name)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Text("\(contact.mood) · \(contact.status)")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
    }

    private var backgroundRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                SettingIconBox(icon: "ic_photo_library")
                Text("聊天背景")
                    .font(.system(size: 15))
                    .foregroundStyle(theme.palette.text)
                Spacer()
            }
            Spacer().frame(height: 10)
            HStack(spacing: 10) {
                ForEach(Self.backgroundOptions.indices, id: \.self) { index in
                    let option = Self.backgroundOptions[index]
                    let isSelected = settings.chatBgImage.isEmpty && settings.chatBg == option.value
                    Button {
                        clearBackgroundImageFile()
                        settings.chatBg = option.value
                        settings.chatBgImage = ""
                        save()
                    } label: {
                        Circle()
                            .fill(Color(hexString: option.hex) ?? Color(hex: 0xEDEDED))
                            .frame(width: 28, height: 28)
                            .overlay(
                                Circle().stroke(isSelected ? theme.palette.primary : theme.palette.line, lineWidth: isSelected ? 2 : 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer().frame(height: 12)

            if !settings.chatBgImage.isEmpty, let image = UIImage(contentsOfFile: settings.chatBgImage) {
                HStack(spacing: 10) {
                    Button {
                        showPhotoPicker = true
                    } label: {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(theme.palette.primary, lineWidth: 2)
                            )
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("自定义图片")
                            .font(.system(size: 13))
                            .foregroundStyle(theme.palette.text)
                        Text("点击图片可更换")
                            .font(.system(size: 10))
                            .foregroundStyle(theme.palette.muted)
                    }
                    Spacer()
                    Button {
                        clearBackgroundImageFile()
                        settings.chatBgImage = ""
                        save()
                    } label: {
                        Text("移除")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0xC75B6E))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Button {
                    showPhotoPicker = true
                } label: {
                    HStack(spacing: 10) {
                        MaterialIcon(name: "ic_photo_library", size: 17)
                            .foregroundStyle(theme.palette.primary)
                            .frame(width: 34, height: 34)
                            .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("从相册选择图片")
                            .font(.system(size: 13))
                            .foregroundStyle(theme.palette.primary)
                        Spacer()
                    }
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            RowDividerView()
        }
    }


    private func save() {
        settingsStore.update(contactId, settings)
    }

    private func saveBackgroundImage(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return }
        let url = LocalJSON.directory.appendingPathComponent("chat_bg_\(contactId).jpg")
        do {
            try data.write(to: url, options: .atomic)
            settings.chatBgImage = url.path
            save()
        } catch {
            showToast("背景图片保存失败")
        }
    }

    private func clearBackgroundImageFile() {
        guard !settings.chatBgImage.isEmpty else { return }
        try? FileManager.default.removeItem(atPath: settings.chatBgImage)
        settings.chatBgImage = ""
    }

    private func showToast(_ text: String) {
        toastText = text
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if toastText == text { toastText = nil }
        }
    }
}

// MARK: - 设置页通用组件

private struct SectionHeaderView: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(theme.palette.muted)
            .padding(.leading, 18)
            .padding(.trailing, 18)
            .padding(.top, 12)
            .padding(.bottom, 6)
    }
}

private struct SettingIconBox: View {
    @EnvironmentObject private var theme: ThemeStore
    let icon: String
    var danger = false

    var body: some View {
        MaterialIcon(name: icon, size: 17)
            .foregroundStyle(danger ? Color(hex: 0xC75B6E) : theme.palette.primary)
            .frame(width: 30, height: 30)
            .background(
                danger ? Color(hex: 0xFBEDEF) : theme.palette.soft,
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
    }
}

private struct RowDividerView: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        Rectangle()
            .fill(theme.palette.line)
            .frame(height: 0.5)
            .padding(.leading, 60)
    }
}

private struct SettingActionRow: View {
    @EnvironmentObject private var theme: ThemeStore
    let icon: String
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var danger = false
    let onClick: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onClick) {
                HStack(spacing: 12) {
                    SettingIconBox(icon: icon, danger: danger)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 15))
                            .foregroundStyle(danger ? Color(hex: 0xC75B6E) : theme.palette.text)
                        if let subtitle {
                            Text(subtitle)
                                .font(.system(size: 10))
                                .foregroundStyle(theme.palette.muted)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 8)
                    if let value {
                        Text(value)
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                            .lineLimit(1)
                    }
                    MaterialIcon(name: "ic_chevron_right", size: 16)
                        .foregroundStyle(theme.palette.muted.opacity(0.6))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            RowDividerView()
        }
    }
}

private struct SettingSwitchRow: View {
    @EnvironmentObject private var theme: ThemeStore
    let icon: String
    let title: String
    let subtitle: String
    let checked: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SettingIconBox(icon: icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15))
                        .foregroundStyle(theme.palette.text)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle("", isOn: Binding(get: { checked }, set: { onChange($0) }))
                    .labelsHidden()
                    .tint(theme.palette.primary)
                    .scaleEffect(0.82)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            RowDividerView()
        }
    }
}

private func formatSeconds(_ seconds: Int) -> String {
    if seconds < 60 { return "\(seconds) 秒" }
    let minutes = seconds / 60
    let rest = seconds % 60
    return rest == 0 ? "\(minutes) 分钟" : "\(minutes) 分 \(rest) 秒"
}

private func formatReplySpeed(_ minSec: Int, _ maxSec: Int) -> String {
    "\(formatSeconds(minSec)) - \(formatSeconds(maxSec))"
}

private func divineEntryLabel(_ value: String) -> String {
    switch value {
    case "swipe": return "左滑菜单"
    case "none": return "不显示"
    default: return "右侧按钮"
    }
}

// MARK: - 回复速度弹窗（RangeTrack + 快速预设）

private struct ReplySpeedCard: View {
    @EnvironmentObject private var theme: ThemeStore

    let onSave: (Int, Int) -> Void
    let onDismiss: () -> Void

    @State private var range: ClosedRange<Double>
    private let maxValue = 600.0

    init(minSec: Int, maxSec: Int, onSave: @escaping (Int, Int) -> Void, onDismiss: @escaping () -> Void) {
        self.onSave = onSave
        self.onDismiss = onDismiss
        let lower = Double(min(max(minSec, 1), 600))
        let upper = Double(min(max(maxSec, minSec), 600))
        _range = State(initialValue: lower...max(upper, lower + 1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("回复速度")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 4)
            Text("TA 回复你的时间范围")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 14)
            Text("\(formatSeconds(Int(range.lowerBound.rounded()))) - \(formatSeconds(Int(range.upperBound.rounded())))")
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(theme.palette.primary)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 8)
            RangeTrackView(range: $range, maxValue: maxValue, minGap: 1)
                .frame(height: 36)
            HStack {
                Text("1 秒").font(.system(size: 10)).foregroundStyle(theme.palette.muted)
                Spacer()
                Text("10 分钟").font(.system(size: 10)).foregroundStyle(theme.palette.muted)
            }
            Spacer().frame(height: 14)
            Text("快速选择")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 6)
            HStack(spacing: 8) {
                speedPreset("1 分钟", 1...60)
                speedPreset("3 分钟", 1...180)
                speedPreset("5 分钟", 1...300)
                speedPreset("10 分钟", 1...600)
            }
            Spacer().frame(height: 16)
            HStack(spacing: 10) {
                SettingsDialogButton(text: "取消", filled: false) { onDismiss() }
                SettingsDialogButton(text: "保存", filled: true) {
                    let lower = Int(range.lowerBound.rounded())
                    let upper = Int(range.upperBound.rounded())
                    let minValue = min(max(lower, 1), 600)
                    let maxValue = min(max(upper, minValue), 600)
                    onSave(minValue, maxValue)
                    onDismiss()
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func speedPreset(_ label: String, _ preset: ClosedRange<Int>) -> some View {
        let selected = abs(Double(preset.lowerBound) - range.lowerBound) < 0.5 &&
            abs(Double(preset.upperBound) - range.upperBound) < 0.5
        return Button {
            range = Double(preset.lowerBound)...Double(preset.upperBound)
        } label: {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(selected ? .white : theme.palette.deep)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(selected ? theme.palette.primary : theme.palette.soft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// 双滑块轨道（对应 Android ChatSettingsScreen 的 RangeTrack）。
private struct RangeTrackView: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var range: ClosedRange<Double>
    let maxValue: Double
    let minGap: Double
    @State private var draggingStart: Bool?

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let startX = CGFloat(range.lowerBound / maxValue) * width
            let endX = CGFloat(range.upperBound / maxValue) * width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.palette.soft)
                    .frame(height: 8)
                Capsule()
                    .fill(theme.palette.primary)
                    .frame(width: max(endX - startX, 8), height: 8)
                    .offset(x: startX)
                Circle()
                    .fill(Color.white)
                    .frame(width: 18, height: 18)
                    .overlay(Circle().stroke(theme.palette.primary, lineWidth: 2))
                    .shadow(color: Color.black.opacity(0.08), radius: 1, y: 1)
                    .position(x: startX, y: geo.size.height / 2)
                Circle()
                    .fill(Color.white)
                    .frame(width: 18, height: 18)
                    .overlay(Circle().stroke(theme.palette.primary, lineWidth: 2))
                    .shadow(color: Color.black.opacity(0.08), radius: 1, y: 1)
                    .position(x: endX, y: geo.size.height / 2)
            }
            .frame(width: width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let fraction = min(max(value.location.x / width, 0), 1)
                        let newValue = min(max(fraction * maxValue, 1), maxValue)
                        if draggingStart == nil {
                            let startFraction = range.lowerBound / maxValue
                            let endFraction = range.upperBound / maxValue
                            draggingStart = abs(Double(fraction) - startFraction) <= abs(Double(fraction) - endFraction)
                        }
                        if draggingStart == true {
                            let upper = min(newValue, range.upperBound - minGap)
                            range = min(max(upper, 1), range.upperBound - minGap)...range.upperBound
                            if range.lowerBound > range.upperBound - minGap {
                                range = (range.upperBound - minGap)...range.upperBound
                            }
                        } else {
                            let lower = max(newValue, range.lowerBound + minGap)
                            range = range.lowerBound...max(min(lower, maxValue), range.lowerBound + minGap)
                            if range.upperBound < range.lowerBound + minGap {
                                range = range.lowerBound...(range.lowerBound + minGap)
                            }
                        }
                    }
                    .onEnded { _ in
                        draggingStart = nil
                    }
            )
        }
    }
}

private struct SettingsDialogButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let filled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(filled ? .white : theme.palette.deep)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(filled ? theme.palette.primary : theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 输入中提示弹窗

private struct TypingTextCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let onSave: (String) -> Void
    let onDismiss: () -> Void

    @State private var text: String

    init(initial: String, onSave: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
        self.onSave = onSave
        self.onDismiss = onDismiss
        _text = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("输入中提示")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 12)
            TextField("对方正在输入中", text: $text)
                .font(.system(size: 14))
                .padding(.horizontal, 12)
                .frame(height: 42)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.soft, lineWidth: 1.5)
                )
                .onChange(of: text) { _, newValue in
                    if newValue.count > 30 { text = String(newValue.prefix(30)) }
                }
            Spacer().frame(height: 16)
            HStack(spacing: 10) {
                SettingsDialogButton(text: "取消", filled: false) { onDismiss() }
                SettingsDialogButton(text: "保存", filled: true) {
                    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    onSave(clean.isEmpty ? "对方正在输入中" : clean)
                    onDismiss()
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - 群成员选择

private struct GroupMembersCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let members: [Contact]
    let onSave: ([Int64]) -> Void
    let onDismiss: () -> Void

    @State private var selected: Set<Int64>

    init(members: [Contact], selectedIds: Set<Int64>, onSave: @escaping ([Int64]) -> Void, onDismiss: @escaping () -> Void) {
        self.members = members
        self.onSave = onSave
        self.onDismiss = onDismiss
        _selected = State(initialValue: selectedIds)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("群成员")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                Text("已选 \(selected.count) 人")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.palette.primary)
            }
            Spacer().frame(height: 4)
            Text("选中的联系人会出现在群聊里，并以他们的名字回复")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 10)
            if members.isEmpty {
                Text("还没有其他联系人")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(members) { member in
                            Button {
                                if selected.contains(member.id) {
                                    selected.remove(member.id)
                                } else {
                                    selected.insert(member.id)
                                }
                            } label: {
                                HStack(spacing: 0) {
                                    ZStack {
                                        Circle()
                                            .fill(selected.contains(member.id) ? theme.palette.primary : Color(hex: 0xE6E6E6))
                                        if selected.contains(member.id) {
                                            Text("✓").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                                        }
                                    }
                                    .frame(width: 22, height: 22)
                                    Spacer().frame(width: 8)
                                    ContactAvatar(
                                        avatarText: member.avatar,
                                        imagePath: member.avatarImage,
                                        size: 32,
                                        corner: 16,
                                        backgroundColor: theme.palette.primary,
                                        fontSize: 13
                                    )
                                    Spacer().frame(width: 9)
                                    Text(member.name)
                                        .font(.system(size: 13))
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
                .frame(maxHeight: 330)
            }
            Spacer().frame(height: 14)
            HStack(spacing: 10) {
                SettingsDialogButton(text: "取消", filled: false) { onDismiss() }
                SettingsDialogButton(text: "保存", filled: true) {
                    let ids = members.filter { selected.contains($0.id) }.map { $0.id }
                    onSave(ids)
                    onDismiss()
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - 占卜入口位置

private struct DivineEntryCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let onSelect: (String) -> Void
    let onDismiss: () -> Void

    private let options: [(value: String, title: String, subtitle: String)] = [
        ("right", "右侧按钮", "在联系人列表每一行右侧显示占卜按钮"),
        ("swipe", "左滑菜单", "在联系人列表左滑后显示占卜入口"),
        ("none", "不显示", "不在联系人列表显示占卜入口")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("占卜入口位置")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 4)
            Text("选择占卜聊天在联系人列表里的入口位置")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 12)
            VStack(spacing: 8) {
                ForEach(options.indices, id: \.self) { index in
                    let option = options[index]
                    let selected = option.value == currentValue
                    Button {
                        onSelect(option.value)
                        onDismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.title)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(theme.palette.text)
                                Text(option.subtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(theme.palette.muted)
                            }
                            Spacer()
                            if selected {
                                Text("✓")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(theme.palette.primary)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(selected ? theme.palette.soft : theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(selected ? theme.palette.primary : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 12)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private let currentValue: String

    init(current: String, onSelect: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
        self.currentValue = current
        self.onSelect = onSelect
        self.onDismiss = onDismiss
    }
}

// MARK: - 编辑昵称与头像

private struct ContactEditCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let contact: Contact
    let onSave: (String, String) -> Void
    let onDismiss: () -> Void

    @State private var name: String
    @State private var avatar: String
    @State private var error = ""

    init(contact: Contact, onSave: @escaping (String, String) -> Void, onDismiss: @escaping () -> Void) {
        self.contact = contact
        self.onSave = onSave
        self.onDismiss = onDismiss
        _name = State(initialValue: contact.name)
        _avatar = State(initialValue: contact.avatar)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(contact.isGroup ? "群名和群头像" : "昵称与头像")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 14)
            fieldLabel("昵称")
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
            Spacer().frame(height: 12)
            fieldLabel("头像文字（1 个字，留空自动取昵称首字）")
            TextField("头像文字", text: $avatar)
                .font(.system(size: 14))
                .padding(.horizontal, 12)
                .frame(height: 42)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.7), lineWidth: 1)
                )
                .onChange(of: avatar) { _, newValue in
                    if newValue.count > 1 { avatar = String(newValue.prefix(1)) }
                }
            if !error.isEmpty {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0xE74C3C))
                    .padding(.top, 4)
            }
            Spacer().frame(height: 16)
            HStack(spacing: 10) {
                SettingsDialogButton(text: "取消", filled: false) { onDismiss() }
                SettingsDialogButton(text: "保存", filled: true) {
                    let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if clean.isEmpty {
                        error = "请输入昵称"
                    } else {
                        onSave(clean, avatar.trimmingCharacters(in: .whitespacesAndNewlines))
                        onDismiss()
                    }
                }
            }
            Spacer(minLength: 12)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Color(hex: 0x333333))
            .padding(.bottom, 5)
    }
}
