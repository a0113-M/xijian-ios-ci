import SwiftUI

/// 根视图：底部四个主入口（聊天 / 朋友圈 / 发现 / 我的），对应 Android 版标准模式的底部导航。
/// 聊天页通过 openContactId 以全屏覆盖的方式打开（后续模块多了再换成统一路由表）。
struct RootView: View {
    @EnvironmentObject private var theme: ThemeStore
    @State private var tab: Int = 0
    @State private var openModule: String?
    @State private var openContactId: Int64?

    var body: some View {
        ZStack {
            theme.palette.bg
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case 0:
                        ChatListScreen(onOpenChat: { contact in
                            openContactId = contact.id
                        })
                    case 1:
                        MomentsHomeView()
                    case 2:
                        DiscoverHomeView(onOpen: { openModule = $0 })
                    default:
                        MeHomeView(onOpen: { openModule = $0 })
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                AzikaTabBar(selected: $tab)
            }

            if let module = openModule {
                ModulePlaceholderView(title: module) {
                    openModule = nil
                }
                .zIndex(1)
            }

            if let contactId = openContactId {
                ChatScreen(contactId: contactId) {
                    openContactId = nil
                }
                .transition(.move(edge: .trailing))
                .zIndex(2)
            }
        }
        .onAppear {
            // 演示 / 截图：`-demo chat` 直接进入与「小汐」的聊天页
            if AppEnvironment.demoMode == "chat", openContactId == nil {
                tab = 0
                openContactId = 1
            }
        }
    }
}

struct AzikaTabBar: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var selected: Int

    private let items: [(title: String, icon: String)] = [
        ("聊天", "bubble.left.and.bubble.right"),
        ("朋友圈", "photo.on.rectangle.angled"),
        ("发现", "square.grid.2x2"),
        ("我的", "person")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                Button {
                    selected = index
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: items[index].icon)
                            .font(.system(size: 20, weight: selected == index ? .semibold : .regular))
                        Text(items[index].title)
                            .font(.system(size: 11, weight: selected == index ? .semibold : .regular))
                    }
                    .foregroundStyle(selected == index ? theme.palette.primary : theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .background {
            theme.palette.surface
                .overlay(alignment: .top) {
                    theme.palette.line.frame(height: 0.5)
                }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

/// 渐变头部的通用模块标题。
struct ModuleHeader: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    var subtitle: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(.white)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.88))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .background {
            LinearGradient(
                colors: [theme.palette.primary, theme.palette.deep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea(edges: .top)
        }
    }
}
