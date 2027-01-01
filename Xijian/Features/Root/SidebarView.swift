import SwiftUI

/// 侧边栏（移植自 Android 版 StandardMode.kt 的 SidebarContent）：
/// 左上角头像点击后从左侧滑出，宽 60%，纵向渐变底色，含个人信息头部 + 16 个模块入口。
struct SidebarView: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var profileStore = UserProfileStore.shared

    let onProfileClick: () -> Void
    let onOpenModule: (String) -> Void

    private var entries: [ModuleEntry] {
        AzikaModules.discover + AzikaModules.settings
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 13) {
                ContactAvatar(
                    avatarText: profileStore.profile.avatar,
                    imagePath: profileStore.profile.avatarImage,
                    size: 58,
                    corner: 29,
                    backgroundColor: Color.white.opacity(0.9),
                    textColor: theme.palette.deep,
                    fontSize: 23
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(profileStore.profile.name)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("点击设置个人信息 · 标准模式")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.58))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 18)
            .padding(.trailing, 16)
            .padding(.top, 18)
            .padding(.bottom, 14)
            .contentShape(Rectangle())
            .onTapGesture(perform: onProfileClick)

            Rectangle()
                .fill(Color.white.opacity(0.14))
                .frame(height: 0.5)
                .padding(.horizontal, 18)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(entries) { entry in
                        Button {
                            onOpenModule(entry.title)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: entry.icon)
                                    .font(.system(size: 15))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .frame(width: 32, height: 32)
                                    .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                Text(entry.title)
                                    .font(.system(size: 15))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.3))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            LinearGradient(
                colors: [theme.palette.sidebarTop, theme.palette.sidebarMid, theme.palette.sidebarBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }
}
