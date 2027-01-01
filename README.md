# 汐笺 · iOS（SwiftUI 原生版）

照着 `D:\Azika\AzikaCompose`（Android 原生版，Kotlin + Jetpack Compose）1:1 移植的 iOS 版本。

- 包名（Bundle ID）：`com.wuyu.xijian`
- 应用名：汐笺
- 最低系统：iOS 17.0（iPhone）
- 技术栈：Swift + SwiftUI
- 工程文件：由 `project.yml`（XcodeGen）生成，不手写 `.xcodeproj`

## 目录

```text
XijianIOS/
├─ project.yml                  XcodeGen 工程描述
├─ Supporting/Info.plist
├─ .github/workflows/ios.yml    云 Mac 编译 + 模拟器截图
├─ Xijian/
│  ├─ App/XijianApp.swift       入口
│  ├─ Core/Theme.swift          色板 / 主题（移植自 Color.kt + AppearanceStore.kt）
│  ├─ Features/Root/            根视图、底部导航、通用头部
│  ├─ Features/Home/            聊天 / 朋友圈 / 发现 / 我的（占位）
│  └─ Resources/Assets.xcassets 图标、启动背景、强调色
└─ README.md
```

## 在 Windows 上怎么编译验证

本机没有 macOS / Xcode，所有编译验证通过 GitHub Actions 的 macOS 机器完成：

1. 把 `XijianIOS` 目录推到 GitHub 仓库（公开 / 私有均可）。
2. Actions 自动运行 `.github/workflows/ios.yml`：安装 XcodeGen → 生成工程 → 编译模拟器包 → 启动模拟器安装并截图。
3. 在该次运行页面下载产物：
   - `screenshot-01-home.png`：首页截图
   - `Xijian-simulator.zip`：可上传到 Appetize.io 在浏览器里点击体验的模拟器包

本地无法执行 `xcodegen` / `xcodebuild`，没有 Mac 时不要在本机尝试。

## 移植路线

| 阶段 | 内容 | 状态 |
|---|---|---|
| 0 | 工程骨架、主题色板、底部导航、云 Mac 构建链路 | 进行中 |
| 1 | 聊天列表、聊天详情、字卡库、自动回复、抽卡 | 待开始 |
| 2 | 日记、朋友圈、信件、图片存储 | 待开始 |
| 3 | 待办、活动、记账、占卜、一起、互动、潮汐、纸条、秘密 | 待开始 |
| 4 | 数据备份、装扮、设置、会员积分（接口） | 待开始 |

## Android 对应文件速查

| iOS | Android |
|---|---|
| `Core/Theme.swift` | `ui/theme/Color.kt`、`data/AppearanceStore.kt` |
| `Features/Root/RootView.swift` | `ui/mode/StandardMode.kt`（底部导航 + 侧边栏入口） |
| `data/*Store.kt`（后续） | `data/*Store.kt`（SharedPreferences → UserDefaults，filesDir → Documents） |
