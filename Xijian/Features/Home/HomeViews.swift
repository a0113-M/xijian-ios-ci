import SwiftUI

/// 侧边栏 / 发现 / 我的 里的模块入口。顺序与 Android 版 StandardMode.kt 的 sidebarEntries 一致。
struct ModuleEntry: Identifiable {
    let title: String
    let icon: String
    var id: String { title }
}

enum AzikaModules {
    static let discover: [ModuleEntry] = [
        ModuleEntry(title: "信件", icon: "envelope"),
        ModuleEntry(title: "日记", icon: "book"),
        ModuleEntry(title: "潮汐", icon: "drop"),
        ModuleEntry(title: "字卡", icon: "square.stack.3d.up"),
        ModuleEntry(title: "纸条", icon: "note.text"),
        ModuleEntry(title: "一起", icon: "heart"),
        ModuleEntry(title: "互动", icon: "hand.tap"),
        ModuleEntry(title: "待办", icon: "checkmark.circle"),
        ModuleEntry(title: "活动", icon: "calendar"),
        ModuleEntry(title: "记账", icon: "yensign.circle"),
        ModuleEntry(title: "占卜", icon: "sparkles"),
        ModuleEntry(title: "秘密", icon: "lock")
    ]

    static let settings: [ModuleEntry] = [
        ModuleEntry(title: "设置", icon: "gearshape"),
        ModuleEntry(title: "装扮", icon: "paintpalette"),
        ModuleEntry(title: "数据", icon: "externaldrive"),
        ModuleEntry(title: "会员", icon: "crown")
    ]
}

/// 阶段 1 实现：聊天列表（联系人 / 搜索 / 添加联系人 / 创建群聊）。
struct ChatListHomeView: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        VStack(spacing: 0) {
            ModuleHeader(title: "汐笺", subtitle: "聊天 · 阶段 1 移植中")
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.system(size: 40))
                    .foregroundStyle(theme.palette.purpleMuted)
                Text("聊天列表将在阶段 1 实现")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.muted)
            }
            Spacer()
        }
        .background(theme.palette.bg)
    }
}

/// 阶段 2 实现：朋友圈。
struct MomentsHomeView: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        VStack(spacing: 0) {
            ModuleHeader(title: "朋友圈", subtitle: "阶段 2 移植中")
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 40))
                    .foregroundStyle(theme.palette.purpleMuted)
                Text("朋友圈将在阶段 2 实现")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.muted)
            }
            Spacer()
        }
        .background(theme.palette.bg)
    }
}

/// 发现：信件 / 日记 / 潮汐 / 字卡 / 纸条 / 一起 / 互动 / 待办 / 活动 / 记账 / 占卜 / 秘密。
struct DiscoverHomeView: View {
    @EnvironmentObject private var theme: ThemeStore
    let onOpen: (String) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    var body: some View {
        VStack(spacing: 0) {
            ModuleHeader(title: "发现", subtitle: "记录与陪伴")
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(AzikaModules.discover) { entry in
                        Button {
                            onOpen(entry.title)
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: entry.icon)
                                    .font(.system(size: 22))
                                    .foregroundStyle(theme.palette.primary)
                                    .frame(width: 52, height: 52)
                                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                Text(entry.title)
                                    .font(.system(size: 12))
                                    .foregroundStyle(theme.palette.text)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 24)
            }
        }
        .background(theme.palette.bg)
    }
}

/// 我的：个人资料入口 + 设置 / 装扮 / 数据 / 会员。
struct MeHomeView: View {
    @EnvironmentObject private var theme: ThemeStore
    let onOpen: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModuleHeader(title: "我的", subtitle: "阶段 4 移植中")
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(AzikaModules.settings) { entry in
                        Button {
                            onOpen(entry.title)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: entry.icon)
                                    .font(.system(size: 17))
                                    .foregroundStyle(theme.palette.primary)
                                    .frame(width: 36, height: 36)
                                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                Text(entry.title)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(theme.palette.text)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(theme.palette.muted)
                            }
                            .padding(14)
                            .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .background(theme.palette.bg)
    }
}

/// 尚未移植的模块占位页。
struct ModulePlaceholderView: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(
                    colors: [theme.palette.primary, theme.palette.deep],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea(edges: .top)

                HStack {
                    Button(action: close) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)

                    Spacer()

                    Color.clear.frame(width: 40, height: 40)
                }
                .padding(.horizontal, 8)
            }
            .frame(height: 52)

            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "hammer")
                    .font(.system(size: 36))
                    .foregroundStyle(theme.palette.purpleMuted)
                Text("「\(title)」将在后续阶段移植")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.muted)
            }
            Spacer()
        }
        .background(theme.palette.bg.ignoresSafeArea())
    }
}
