import SwiftUI

@main
struct XijianApp: App {
    @StateObject private var themeStore = ThemeStore()

    init() {
        // CI 截图 / 演示：启动参数 `-demo chatlist` / `-demo chat`，只使用内存数据，不落盘
        let demo = UserDefaults.standard.string(forKey: "demo") ?? ""
        AppEnvironment.demoMode = demo
        AppEnvironment.isDemo = !demo.isEmpty
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(themeStore)
                .preferredColorScheme(.light)
        }
    }
}
