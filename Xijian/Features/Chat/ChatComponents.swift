import SwiftUI
import UIKit

// MARK: - 头像

/// 对应 Android 版 ui/components/ContactAvatar.kt：有本地图片显示图片，否则显示首字。
struct ContactAvatar: View {
    let avatarText: String
    var imagePath: String = ""
    var size: CGFloat = 36
    var corner: CGFloat = 11
    var backgroundColor: Color = Color(hex: 0x7BA8D4)
    var textColor: Color = .white
    var fontSize: CGFloat = 14

    var body: some View {
        Group {
            if !imagePath.isEmpty, let image = UIImage(contentsOfFile: imagePath) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(displayText)
                    .font(.system(size: fontSize, weight: .medium))
                    .foregroundStyle(textColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(backgroundColor)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }

    private var displayText: String {
        let trimmed = avatarText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "?" : String(trimmed.prefix(1))
    }
}

/// Material 图标：与 Android 版同一套 Material Icons（Outlined）矢量图，以模板方式渲染，可直接用 foregroundStyle 上色。
struct MaterialIcon: View {
    let name: String
    var size: CGFloat = 20

    var body: some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

/// 对应 Android 版 ChatScreen.kt 的 AvatarColumn：头像 + 下方时间。
struct AvatarColumnView: View {
    @EnvironmentObject private var theme: ThemeStore
    let avatar: String
    let time: String
    var imagePath: String = ""
    var muted: Bool = false

    var body: some View {
        VStack(spacing: 2) {
            ContactAvatar(
                avatarText: avatar,
                imagePath: imagePath,
                size: 36,
                corner: 11,
                backgroundColor: muted ? theme.palette.muted : theme.palette.primary,
                fontSize: 14
            )
            Text(time)
                .font(.system(size: 9.5))
                .foregroundStyle(theme.palette.muted)
                .lineLimit(1)
        }
        .frame(width: 44)
    }
}

// MARK: - 气泡形状（移植自 ui/theme/BubbleShape.kt）

struct WeChatBubbleShape: Shape {
    let fromMe: Bool

    func path(in rect: CGRect) -> Path {
        let tailWidth: CGFloat = 6
        let radius: CGFloat = 5
        let bodyLeft: CGFloat = fromMe ? 0 : tailWidth
        let bodyRight: CGFloat = fromMe ? rect.width - tailWidth : rect.width
        let bodyRect = CGRect(x: bodyLeft, y: 0, width: max(bodyRight - bodyLeft, 0), height: rect.height)
        let body = Path(roundedRect: bodyRect, cornerRadius: radius)

        let tailHalf: CGFloat = 6
        let minY = tailHalf + radius
        let maxY = max(rect.height - radius - tailHalf, minY)
        let centerY = min(max(rect.height * 0.32, minY), maxY)
        let overlap: CGFloat = 2

        var tail = Path()
        if fromMe {
            tail.move(to: CGPoint(x: bodyRight - overlap, y: centerY - tailHalf))
            tail.addLine(to: CGPoint(x: rect.width, y: centerY - tailHalf * 0.05))
            tail.addLine(to: CGPoint(x: bodyRight - overlap, y: centerY + tailHalf * 0.95))
        } else {
            tail.move(to: CGPoint(x: bodyLeft + overlap, y: centerY - tailHalf))
            tail.addLine(to: CGPoint(x: 0, y: centerY - tailHalf * 0.05))
            tail.addLine(to: CGPoint(x: bodyLeft + overlap, y: centerY + tailHalf * 0.95))
        }
        tail.closeSubpath()

        if #available(iOS 17.0, *) {
            return body.union(tail)
        }
        var combined = body
        combined.addPath(tail)
        return combined
    }
}

enum BubbleMetrics {
    /// 默认聊天气泡：微信气泡（与 Android AppearanceStore 默认值一致）
    static let style = "wechat"
    static let weChatGreen = Color(hex: 0x95EC69)

    static func isWeChatTail(_ style: String = BubbleMetrics.style) -> Bool {
        style == "wechat"
    }

    static func shape(fromMe: Bool, style: String = BubbleMetrics.style) -> AnyShape {
        switch style {
        case "wechat":
            return AnyShape(WeChatBubbleShape(fromMe: fromMe))
        case "square":
            return AnyShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        default:
            return AnyShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    static func isStickerOrEmoji(fromMe: Bool, style: String = BubbleMetrics.style) -> Bool {
        isWeChatTail(style) && fromMe
    }

    static func color(fromMe: Bool, palette: AzikaPalette, style: String = BubbleMetrics.style) -> Color {
        if isWeChatTail(style) && fromMe { return weChatGreen }
        return fromMe ? palette.light : .white
    }

    static func topPadding(style: String = BubbleMetrics.style) -> CGFloat { 10 }
    static func bottomPadding(style: String = BubbleMetrics.style) -> CGFloat { 10 }

    static func leadingPadding(fromMe: Bool, style: String = BubbleMetrics.style) -> CGFloat {
        isWeChatTail(style) && !fromMe ? 21 : 14
    }

    static func trailingPadding(fromMe: Bool, style: String = BubbleMetrics.style) -> CGFloat {
        isWeChatTail(style) && fromMe ? 21 : 14
    }
}

// MARK: - 顶部引用预览（QuotePreview）

struct QuotePreviewView: View {
    @EnvironmentObject private var theme: ThemeStore
    let raw: String
    var maxWidth: CGFloat = 240

    var body: some View {
        let quote = QuoteCodec.parse(raw)
        let bodyText = Self.previewBody(quote)
        HStack(alignment: .center, spacing: 5) {
            RoundedRectangle(cornerRadius: 1)
                .fill(theme.palette.primary)
                .frame(width: 2, height: 22)
            (senderText(quote) + Text(bodyText).foregroundStyle(Color(hex: 0x888888)).font(.system(size: 11)))
                .lineSpacing(1)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 4)
        .background(Color(hex: 0xF2F0F5), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        .frame(maxWidth: maxWidth, alignment: .leading)
    }

    private func senderText(_ quote: QuoteCodec.Quote) -> Text {
        guard !quote.sender.isEmpty else { return Text("") }
        return Text(quote.sender + "：")
            .font(.system(size: 10))
            .foregroundStyle(theme.palette.deep)
    }

    static func previewBody(_ quote: QuoteCodec.Quote) -> String {
        let text = quote.text
        if text.hasPrefix("mood:") || text.hasPrefix("wcemoji:") { return "[表情包]" }
        if text.hasPrefix("pat:") { return String(text.dropFirst(4)) }
        if text.hasPrefix("audio:") { return "[语音]" }
        if text.hasPrefix("img:") {
            let path = String(text.dropFirst(4))
            return (quote.sticker || path.contains("sticker_packs")) ? "[表情包]" : "[图片]"
        }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "[消息]" }
        return text
    }
}

// MARK: - 正在输入指示器（TypingIndicator）

struct TypingIndicatorView: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String

    var body: some View {
        HStack {
            HStack(spacing: 6) {
                Text(text.isEmpty ? "对方正在输入中" : text)
                    .font(.system(size: 10.5))
                    .foregroundStyle(theme.palette.muted)
                    .lineLimit(1)
                TimelineView(.animation(minimumInterval: 0.05)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { index in
                            Circle()
                                .fill(theme.palette.primary.opacity(dotAlpha(t, index)))
                                .frame(width: 4, height: 4)
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color(hex: 0xF7F7F7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 2)
    }

    private func dotAlpha(_ t: TimeInterval, _ index: Int) -> Double {
        let period = 0.42
        let raw = (t - Double(index) * 0.14) / period
        let phase = raw - floor(raw / 2) * 2
        let p = phase <= 1 ? phase : 2 - phase
        return 0.28 + 0.72 * p
    }
}

// MARK: - 心情表情（移植自 ui/components/MoodFace.kt）

enum MoodEyes { case arc, heart, line, star, dot, circle, x }
enum MoodBrows { case none, soft, angry }
enum MoodMouth { case smile, smallSmile, flat, frown, open, wavy, smallO }

struct Mood: Identifiable, Equatable {
    let label: String
    let color: Color
    let ink: Color
    var eyes: MoodEyes = .arc
    var brows: MoodBrows = .none
    var mouth: MoodMouth = .smile
    var blush: Bool = false
    var tear: Bool = false

    var id: String { label }
}

let azikaMoods: [Mood] = [
    Mood(label: "开心", color: Color(hex: 0xFFE39B), ink: Color(hex: 0xB7862B), eyes: .arc, mouth: .smile, blush: true),
    Mood(label: "心动", color: Color(hex: 0xFFC2D6), ink: Color(hex: 0xC25A7E), eyes: .heart, mouth: .smile, blush: true),
    Mood(label: "平静", color: Color(hex: 0xBDEBD6), ink: Color(hex: 0x3F9978), eyes: .line, mouth: .smallSmile),
    Mood(label: "期待", color: Color(hex: 0xFFE9A8), ink: Color(hex: 0xB98E1F), eyes: .star, mouth: .smile),
    Mood(label: "害羞", color: Color(hex: 0xFFD1E8), ink: Color(hex: 0xC25C8F), eyes: .arc, mouth: .smallO, blush: true),
    Mood(label: "难过", color: Color(hex: 0xBCD6FF), ink: Color(hex: 0x4C78B8), eyes: .dot, brows: .soft, mouth: .frown, tear: true),
    Mood(label: "委屈", color: Color(hex: 0xD9CCFF), ink: Color(hex: 0x7A5FC2), eyes: .circle, brows: .soft, mouth: .smallO),
    Mood(label: "生气", color: Color(hex: 0xFFC2C2), ink: Color(hex: 0xC05050), eyes: .dot, brows: .angry, mouth: .frown),
    Mood(label: "惊讶", color: Color(hex: 0xFFD6BD), ink: Color(hex: 0xB9743F), eyes: .circle, mouth: .open),
    Mood(label: "疲惫", color: Color(hex: 0xE7D8C9), ink: Color(hex: 0x8C7258), eyes: .line, mouth: .flat),
    Mood(label: "无聊", color: Color(hex: 0xDCDCE4), ink: Color(hex: 0x74748A), eyes: .line, mouth: .flat),
    Mood(label: "不舒服", color: Color(hex: 0xC9E4D8), ink: Color(hex: 0x4C9078), eyes: .x, mouth: .wavy)
]

func findMood(_ label: String) -> Mood? {
    let clean = label.trimmingCharacters(in: .whitespacesAndNewlines)
    if clean.isEmpty { return nil }
    // 「心情状态」字卡池里的词比 12 个基础表情更多，这里统一映射到最接近的表情
    let normalized: String
    switch clean {
    case "想你", "喜欢", "爱": normalized = "心动"
    case "雀跃", "兴奋": normalized = "期待"
    case "困倦", "累了", "困": normalized = "疲惫"
    case "低落", "伤心", "沮丧": normalized = "难过"
    case "高兴", "快乐": normalized = "开心"
    case "不爽", "烦躁": normalized = "生气"
    case "紧张", "害怕": normalized = "惊讶"
    case "有点开心", "满足", "满满的", "骄傲", "柔软", "有点小开心": normalized = "开心"
    case "一般般", "安心", "坚硬", "不想说话", "没什么感觉": normalized = "平静"
    case "不太开心", "失落", "自卑", "空空的": normalized = "难过"
    case "想说话": normalized = "期待"
    case "懵": normalized = "惊讶"
    case "尴尬": normalized = "害羞"
    case "委屈巴巴": normalized = "委屈"
    case "生气气": normalized = "生气"
    default: normalized = clean
    }
    return azikaMoods.first { $0.label == normalized }
}

struct MoodFaceView: View {
    let mood: Mood?
    var size: CGFloat = 20
    var corner: CGFloat = 6

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(mood?.color ?? Color(hex: 0x7BA8D4).opacity(0.10))
            if let mood {
                Canvas { context, canvasSize in
                    Self.draw(mood, in: &context, size: canvasSize)
                }
                .padding(size * 0.08)
            }
        }
        .frame(width: size, height: size)
    }

    private static func draw(_ mood: Mood, in context: inout GraphicsContext, size: CGSize) {
        let unit = min(size.width, size.height) / 24
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * unit, y: y * unit) }
        let ink = mood.ink
        let stroke = StrokeStyle(lineWidth: 1.7 * unit, lineCap: .round, lineJoin: .round)

        func heart(cx: CGFloat, cy: CGFloat, s: CGFloat) -> Path {
            var path = Path()
            path.move(to: pt(cx, cy + s * 0.65))
            path.addCurve(to: pt(cx, cy - s * 0.30), control1: pt(cx - s, cy - s * 0.25), control2: pt(cx - s * 0.55, cy - s))
            path.addCurve(to: pt(cx, cy + s * 0.65), control1: pt(cx + s * 0.55, cy - s), control2: pt(cx + s, cy - s * 0.25))
            return path
        }
        func star(cx: CGFloat, cy: CGFloat, s: CGFloat) -> Path {
            var path = Path()
            for i in 0..<10 {
                let angle = (-90.0 + Double(i) * 36.0) * .pi / 180.0
                let radius = i % 2 == 0 ? s : s * 0.45
                let x = cx + CGFloat(cos(angle)) * radius
                let y = cy + CGFloat(sin(angle)) * radius
                if i == 0 { path.move(to: pt(x, y)) } else { path.addLine(to: pt(x, y)) }
            }
            path.closeSubpath()
            return path
        }

        let eyeXs: [CGFloat] = [8.2, 15.7]

        // 眼睛
        switch mood.eyes {
        case .arc:
            for x in eyeXs {
                var p = Path()
                p.move(to: pt(x - 1.35, 10.3))
                p.addQuadCurve(to: pt(x + 1.35, 10.3), control: pt(x, 8.5))
                context.stroke(p, with: .color(ink), style: stroke)
            }
        case .heart:
            for x in eyeXs { context.fill(heart(cx: x, cy: 9.6, s: 1.55), with: .color(ink)) }
        case .line:
            for x in eyeXs {
                var p = Path()
                p.move(to: pt(x - 1.5, 9.9))
                p.addLine(to: pt(x + 1.5, 9.9))
                context.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: 1.7 * unit, lineCap: .round))
            }
        case .star:
            for x in eyeXs { context.fill(star(cx: x, cy: 9.7, s: 1.7), with: .color(ink)) }
        case .dot:
            for x in eyeXs {
                let rect = CGRect(x: x * unit - 0.95 * unit, y: 10.2 * unit - 0.95 * unit, width: 1.9 * unit, height: 1.9 * unit)
                context.fill(Path(ellipseIn: rect), with: .color(ink))
            }
        case .circle:
            for x in eyeXs {
                let rect = CGRect(x: x * unit - 1.3 * unit, y: 9.9 * unit - 1.3 * unit, width: 2.6 * unit, height: 2.6 * unit)
                context.stroke(Path(ellipseIn: rect), with: .color(ink), style: stroke)
            }
        case .x:
            for x in eyeXs {
                var p1 = Path()
                p1.move(to: pt(x - 1.1, 8.8))
                p1.addLine(to: pt(x + 1.1, 11))
                var p2 = Path()
                p2.move(to: pt(x - 1.1, 11))
                p2.addLine(to: pt(x + 1.1, 8.8))
                let s = StrokeStyle(lineWidth: 1.6 * unit, lineCap: .round)
                context.stroke(p1, with: .color(ink), style: s)
                context.stroke(p2, with: .color(ink), style: s)
            }
        }

        // 眉毛
        switch mood.brows {
        case .none:
            break
        case .soft:
            strokeLine(&context, from: pt(6.8, 7.6), to: pt(9.2, 8.6), width: 1.5 * unit, color: ink)
            strokeLine(&context, from: pt(17.2, 7.6), to: pt(14.8, 8.6), width: 1.5 * unit, color: ink)
        case .angry:
            strokeLine(&context, from: pt(6.8, 7.8), to: pt(9.5, 9.2), width: 1.5 * unit, color: ink)
            strokeLine(&context, from: pt(17.2, 7.8), to: pt(14.5, 9.2), width: 1.5 * unit, color: ink)
        }

        // 嘴巴
        switch mood.mouth {
        case .smile:
            var p = Path()
            p.move(to: pt(7.6, 14.1))
            p.addQuadCurve(to: pt(16.4, 14.1), control: pt(12, 18))
            context.stroke(p, with: .color(ink), style: stroke)
        case .smallSmile:
            var p = Path()
            p.move(to: pt(9, 15.1))
            p.addQuadCurve(to: pt(15, 15.1), control: pt(12, 17.2))
            context.stroke(p, with: .color(ink), style: stroke)
        case .flat:
            strokeLine(&context, from: pt(9.5, 15.5), to: pt(14.5, 15.5), width: 1.6 * unit, color: ink)
        case .frown:
            var p = Path()
            p.move(to: pt(9, 16.3))
            p.addQuadCurve(to: pt(15, 16.3), control: pt(12, 13.4))
            context.stroke(p, with: .color(ink), style: stroke)
        case .open:
            let rect = CGRect(x: 10 * unit, y: 13.5 * unit, width: 4 * unit, height: 4.5 * unit)
            context.stroke(Path(ellipseIn: rect), with: .color(ink), style: stroke)
        case .wavy:
            var p = Path()
            p.move(to: pt(9.2, 15.5))
            p.addQuadCurve(to: pt(12, 15.5), control: pt(10.6, 14.4))
            p.addQuadCurve(to: pt(14.8, 15.5), control: pt(13.4, 16.6))
            context.stroke(p, with: .color(ink), style: stroke)
        case .smallO:
            let rect = CGRect(x: 10.6 * unit, y: 14 * unit, width: 2.8 * unit, height: 2.2 * unit)
            context.stroke(Path(ellipseIn: rect), with: .color(ink), style: stroke)
        }

        // 腮红
        if mood.blush {
            let c = ink.opacity(0.20)
            context.fill(Path(ellipseIn: CGRect(x: 5.2 * unit, y: 11.8 * unit, width: 3 * unit, height: 1.4 * unit)), with: .color(c))
            context.fill(Path(ellipseIn: CGRect(x: 15.8 * unit, y: 11.8 * unit, width: 3 * unit, height: 1.4 * unit)), with: .color(c))
        }
        // 眼泪
        if mood.tear {
            strokeLine(&context, from: pt(17.4, 11.6), to: pt(17.1, 13.6), width: 1.4 * unit, color: ink.opacity(0.8))
        }
    }

    private static func strokeLine(_ context: inout GraphicsContext, from: CGPoint, to: CGPoint, width: CGFloat, color: Color) {
        var p = Path()
        p.move(to: from)
        p.addLine(to: to)
        context.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}
