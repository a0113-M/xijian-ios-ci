import Foundation

/// 引用消息的轻量编码，兼容旧数据（移植自 Android 版 QuoteCodec.kt）。
///
/// 新格式：q2|<fromMe 1/0>|<sticker 1/0>|<sender>|<quoted text>
/// 旧数据没有前缀，parse 时按普通文本处理。
enum QuoteCodec {
    private static let prefix = "q2|"

    struct Quote: Equatable {
        var fromMe: Bool
        var sticker: Bool
        var sender: String
        var text: String
        var encoded: Bool
    }

    static func encode(fromMe: Bool, sticker: Bool, sender: String, text: String) -> String {
        let safeSender = sender.replacingOccurrences(of: "|", with: " ").trimmingCharacters(in: .whitespaces)
        return prefix + (fromMe ? "1" : "0") + "|" + (sticker ? "1" : "0") + "|" + safeSender + "|" + text
    }

    static func parse(_ raw: String) -> Quote {
        guard raw.hasPrefix(prefix) else {
            return Quote(fromMe: false, sticker: false, sender: "", text: raw, encoded: false)
        }
        let parts = raw.components(separatedBy: "|")
        guard parts.count >= 5 else {
            return Quote(fromMe: false, sticker: false, sender: "", text: raw, encoded: false)
        }
        // 用 limit = 5 的语义拆分：前四段是元信息，剩余全部拼回正文
        let text = parts[4...].joined(separator: "|")
        return Quote(
            fromMe: parts[1] == "1",
            sticker: parts[2] == "1",
            sender: parts[3],
            text: text,
            encoded: true
        )
    }
}
