import SwiftUI
import UIKit

// 移植自 Android 版 ui/theme/Color.kt 与 data/AppearanceStore.kt。
// 色板、主题 id、默认主题（blue）保持一致，后续装扮模块直接复用这一套。

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }

    /// 支持 3 位 / 6 位色值，可带 #。
    init?(hexString raw: String) {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        if value.count == 3 {
            value = value.map { "\($0)\($0)" }.joined()
        }
        guard value.count == 6, let number = UInt32(value, radix: 16) else { return nil }
        self.init(hex: 0xFF000000 | number)
    }

    /// 按比例混合两种颜色（对应 Android 版 Color.kt 里的 mix）。
    static func mix(_ a: Color, _ b: Color, _ t: CGFloat) -> Color {
        let x = UIColor(a).rgba
        let y = UIColor(b).rgba
        return Color(
            .sRGB,
            red: Double(x.r + (y.r - x.r) * t),
            green: Double(x.g + (y.g - x.g) * t),
            blue: Double(x.b + (y.b - x.b) * t),
            opacity: 1.0
        )
    }
}

private extension UIColor {
    var rgba: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }
}

struct AzikaPalette {
    let primary: Color
    let light: Color
    let deep: Color
    let soft: Color
    let bg: Color
    let line: Color
    let accent: Color

    // 跟随主题派生的辅助色
    var surface: Color { Color(hex: 0xFFFFFF) }
    var text: Color { Color(hex: 0x2D2A32) }
    var muted: Color { Color(hex: 0x8F8899) }
    var pink: Color { Color(hex: 0xE8B4C8) }
    var sidebarTop: Color { Color.mix(primary, .black, 0.36) }
    var sidebarMid: Color { Color.mix(primary, .black, 0.24) }
    var sidebarBottom: Color { Color.mix(primary, .black, 0.40) }
    var tint: Color { Color.mix(primary, .white, 0.88) }
    var tintSoft: Color { Color.mix(primary, .white, 0.95) }
    var purpleMuted: Color { Color.mix(primary, .white, 0.52) }

    static func palette(for themeId: String, customHex: String) -> AzikaPalette {
        switch themeId {
        case "pink":
            return AzikaPalette(
                primary: Color(hex: 0xE08BA8),
                light: Color(hex: 0xF0B0C4),
                deep: Color(hex: 0xA04F70),
                soft: Color(hex: 0xFDE8EF),
                bg: Color(hex: 0xFFF2F6),
                line: Color(hex: 0xF8D8E4),
                accent: Color(hex: 0xD46B9C)
            )
        case "blue":
            return AzikaPalette(
                primary: Color(hex: 0x7BA8D4),
                light: Color(hex: 0xA0C4E4),
                deep: Color(hex: 0x3F6A96),
                soft: Color(hex: 0xE4EEF8),
                bg: Color(hex: 0xF0F6FF),
                line: Color(hex: 0xD0E4F4),
                accent: Color(hex: 0x5A96C8)
            )
        case "mint":
            return AzikaPalette(
                primary: Color(hex: 0x6DBF9C),
                light: Color(hex: 0x98D4B8),
                deep: Color(hex: 0x35806A),
                soft: Color(hex: 0xE0F2EA),
                bg: Color(hex: 0xF0FAF6),
                line: Color(hex: 0xC8E8D8),
                accent: Color(hex: 0x4AAA80)
            )
        case "orange":
            return AzikaPalette(
                primary: Color(hex: 0xD49A6A),
                light: Color(hex: 0xE4B890),
                deep: Color(hex: 0x9A5F38),
                soft: Color(hex: 0xF8ECD8),
                bg: Color(hex: 0xFFF8F0),
                line: Color(hex: 0xF0D8C0),
                accent: Color(hex: 0xC47A42)
            )
        case "custom":
            let primary = Color(hexString: customHex) ?? Color(hex: 0x9B8EC4)
            return AzikaPalette(
                primary: primary,
                light: Color.mix(primary, .white, 0.28),
                deep: Color.mix(primary, .black, 0.40),
                soft: Color.mix(primary, .white, 0.86),
                bg: Color.mix(primary, .white, 0.92),
                line: Color.mix(primary, .white, 0.78),
                accent: Color.mix(primary, Color(hex: 0xE88EC4), 0.42)
            )
        default: // purple（柔雾紫）
            return AzikaPalette(
                primary: Color(hex: 0x9B8EC4),
                light: Color(hex: 0xB8A5D8),
                deep: Color(hex: 0x6F5FA8),
                soft: Color(hex: 0xE9E3F6),
                bg: Color(hex: 0xF5F0FF),
                line: Color(hex: 0xEDE8F5),
                accent: Color(hex: 0xE88EC4)
            )
        }
    }
}

struct ThemeOption: Identifiable {
    let id: String
    let name: String
    let color: Color
}

@MainActor
final class ThemeStore: ObservableObject {
    static let themeOptions: [ThemeOption] = [
        ThemeOption(id: "purple", name: "柔雾紫", color: Color(hex: 0x9B8EC4)),
        ThemeOption(id: "pink", name: "樱花粉", color: Color(hex: 0xE08BA8)),
        ThemeOption(id: "blue", name: "天空蓝", color: Color(hex: 0x7BA8D4)),
        ThemeOption(id: "mint", name: "薄荷绿", color: Color(hex: 0x6DBF9C)),
        ThemeOption(id: "orange", name: "暖阳橘", color: Color(hex: 0xD49A6A))
    ]

    private static let themeKey = "xijian.theme"
    private static let customHexKey = "xijian.customHex"

    @Published var themeId: String {
        didSet { UserDefaults.standard.set(themeId, forKey: Self.themeKey) }
    }

    @Published var customHex: String {
        didSet { UserDefaults.standard.set(customHex, forKey: Self.customHexKey) }
    }

    init() {
        themeId = UserDefaults.standard.string(forKey: Self.themeKey) ?? "blue"
        customHex = UserDefaults.standard.string(forKey: Self.customHexKey) ?? "#9B8EC4"
    }

    var palette: AzikaPalette {
        AzikaPalette.palette(for: themeId, customHex: customHex)
    }
}
