import SwiftUI

/// 侧边栏 / 发现 / 我的 里的模块入口。顺序与 Android 版 StandardMode.kt 的 sidebarEntries 一致，
/// 图标使用 Android 同款 Material Icons（Outlined）矢量图（Assets 里的 ic_* 图片集）。
struct ModuleEntry: Identifiable {
    let title: String
    let icon: String
    var id: String { title }
}

enum AzikaModules {
    static let discover: [ModuleEntry] = [
        ModuleEntry(title: "信件", icon: "ic_mail_outline"),
        ModuleEntry(title: "日记", icon: "ic_menu_book"),
        ModuleEntry(title: "潮汐", icon: "ic_water_drop"),
        ModuleEntry(title: "字卡", icon: "ic_style"),
        ModuleEntry(title: "纸条", icon: "ic_sticky_note_2"),
        ModuleEntry(title: "一起", icon: "ic_favorite_border"),
        ModuleEntry(title: "互动", icon: "ic_touch_app"),
        ModuleEntry(title: "待办", icon: "ic_check_circle_outline"),
        ModuleEntry(title: "活动", icon: "ic_event"),
        ModuleEntry(title: "记账", icon: "ic_account_balance_wallet"),
        ModuleEntry(title: "占卜", icon: "ic_auto_awesome"),
        ModuleEntry(title: "秘密", icon: "ic_lock")
    ]

    /// 顺序与 Android 侧边栏 sidebarEntries 末尾四个一致：装扮 / 数据 / 会员 / 设置
    static let settings: [ModuleEntry] = [
        ModuleEntry(title: "装扮", icon: "ic_palette"),
        ModuleEntry(title: "数据", icon: "ic_storage"),
        ModuleEntry(title: "会员", icon: "ic_crown"),
        ModuleEntry(title: "设置", icon: "ic_settings")
    ]
}

/// 阶段 2 实现：朋友圈。
struct MomentsHomeView: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        VStack(spacing: 0) {
            ModuleHeader(title: "朋友圈", subtitle: "阶段 2 移植中")
            Spacer()
            VStack(spacing: 8) {
                MaterialIcon(name: "ic_palette", size: 40)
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
/// （Android 标准模式里这些入口在侧边栏；这里保留网格视图，供后续的模式切换使用。）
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
                                MaterialIcon(name: entry.icon, size: 22)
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
                                MaterialIcon(name: entry.icon, size: 17)
                                    .foregroundStyle(theme.palette.primary)
                                    .frame(width: 36, height: 36)
                                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                Text(entry.title)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(theme.palette.text)
                                Spacer()
                                MaterialIcon(name: "ic_chevron_right", size: 16)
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
                        MaterialIcon(name: "ic_chevron_left", size: 22)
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
                MaterialIcon(name: "ic_construction", size: 36)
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
