import SwiftUI

/// 根视图：对应 Android 版「标准模式」——底部两个纯文字标签（聊天 / 朋友圈），
/// 左上角头像打开侧边栏（16 个模块入口）。聊天页全屏覆盖打开。
struct RootView: View {
    @EnvironmentObject private var theme: ThemeStore
    @State private var tab: Int = 0
    @State private var openModule: String?
    @State private var openContactId: Int64?
    @State private var drawerOpen = false
    @State private var hideTabBar = false

    var body: some View {
        ZStack {
            theme.palette.bg
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case 0:
                        ChatListScreen(
                            onOpenChat: { contact in
                                openContactId = contact.id
                            },
                            onAvatarClick: {
                                withAnimation(.easeOut(duration: 0.22)) { drawerOpen = true }
                            }
                        )
                    default:
                        MomentsScreen(tabBarHidden: $hideTabBar)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if !hideTabBar {
                    AzikaStandardBottomBar(selected: $tab)
                }
            }

            if let module = openModule {
                ModuleHostView(title: module, onClose: { openModule = nil })
                    .zIndex(1)
            }

            if let contactId = openContactId {
                ChatScreen(
                    contactId: contactId,
                    onBack: {
                        openContactId = nil
                    },
                    startWithSettings: AppEnvironment.demoMode == "settings" || AppEnvironment.demoMode == "speed",
                    startWithToolbar: AppEnvironment.demoMode == "toolbar"
                )
                .transition(.move(edge: .trailing))
                .zIndex(2)
            }

            if drawerOpen {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Color.black.opacity(0.35)
                            .ignoresSafeArea()
                            .onTapGesture {
                                withAnimation(.easeOut(duration: 0.22)) { drawerOpen = false }
                            }
                        SidebarView(
                            onProfileClick: {
                                // 个人信息编辑在阶段 4 的「我的」页面里移植
                            },
                            onOpenModule: { title in
                                drawerOpen = false
                                openModule = title
                            }
                        )
                        .frame(width: geo.size.width * 0.6)
                        .transition(.move(edge: .leading))
                    }
                }
                .zIndex(3)
            }
        }
        .onAppear {
            // 演示 / 截图：chat 进入与小汐的聊天页；sidebar 打开侧边栏；settings / toolbar 进入聊天并打开对应界面；
            // pat / stats / decision / ask 进入群聊并自动弹出对应弹窗；speed 进入设置并弹出回复速度。
            switch AppEnvironment.demoMode {
            case "chat", "settings", "toolbar", "speed":
                tab = 0
                if openContactId == nil { openContactId = 1 }
            case "pat", "stats", "decision", "ask":
                tab = 0
                if openContactId == nil { openContactId = 3 }
            case "sidebar":
                tab = 0
                drawerOpen = true
            case "moments", "moments-editor":
                tab = 1
                openContactId = nil
            case "diary", "diary-editor", "diary-detail", "diary-favorites":
                tab = 0
                openContactId = nil
                openModule = "日记"
            case "persona", "letter", "letter-detail", "letter-compose", "letter-stats":
                tab = 0
                openContactId = nil
                openModule = AppEnvironment.demoMode == "persona" ? "日记" : "信件"
            case "todo", "todo-editor", "todo-reminder":
                tab = 0
                openContactId = nil
                openModule = "待办"
            case "activity", "activity-library":
                tab = 0
                openContactId = nil
                openModule = "活动"
            case "ledger", "ledger-entry", "ledger-budget", "ledger-books",
                 "ledger-shop", "ledger-shop-cart", "ledger-shop-gift", "ledger-shop-gifts",
                 "ledger-shop-add", "ledger-shop-receive":
                tab = 0
                openContactId = nil
                openModule = "记账"
            case "divine", "divine-draw", "divine-shuffle", "divine-result", "divine-cross", "divine-daily",
                 "divine-history", "divine-detail", "divine-followup", "divine-deck", "divine-course":
                tab = 0
                openContactId = nil
                openModule = "占卜"
            case "interaction", "interaction-stats", "interaction-editor", "interaction-edit", "interaction-search":
                tab = 0
                openContactId = nil
                openModule = "互动"
            case "tide", "tide-note":
                tab = 0
                openContactId = nil
                openModule = "潮汐"
            default:
                break
            }
        }
    }
}

/// 侧边栏打开的模块宿主：已移植的模块走真实页面，其余先显示占位页。
struct ModuleHostView: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let onClose: () -> Void

    var body: some View {
        switch title {
        case "日记":
            DiaryScreen(onBack: onClose)
        case "信件":
            LetterScreen(onBack: onClose)
        case "待办":
            TodoScreen(contacts: ChatStore.shared.contacts, onBack: onClose)
        case "活动":
            ActivityScreen(onBack: onClose)
        case "记账":
            LedgerScreen(contacts: ChatStore.shared.contacts, onBack: onClose)
        case "占卜":
            DivinationScreen(contacts: ChatStore.shared.contacts, onBack: onClose)
        case "互动":
            InteractionScreen(onBack: onClose)
        case "潮汐":
            TideScreen(onBack: onClose)
        default:
            ModulePlaceholderView(title: title, close: onClose)
        }
    }
}

/// 标准模式底部栏（移植自 BottomTextTab）：白底 + 顶部分隔线，纯文字「聊天 / 朋友圈」。
struct AzikaStandardBottomBar: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var selected: Int

    private let labels = ["聊天", "朋友圈"]

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(theme.palette.line)
                .frame(height: 0.5)
            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { index in
                    Button {
                        selected = index
                    } label: {
                        Text(labels[index])
                            .font(.system(size: 14, weight: selected == index ? .semibold : .regular))
                            .foregroundStyle(selected == index ? theme.palette.primary : theme.palette.muted)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(height: 56)
        }
        .background(theme.palette.surface.ignoresSafeArea(edges: .bottom))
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
