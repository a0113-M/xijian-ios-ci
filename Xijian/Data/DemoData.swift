import UIKit
import Foundation

/// CI 截图 / 演示用数据。只在启动参数 `-demo <mode>` 时启用，且不写入磁盘。
/// 正常启动（没有 -demo 参数）不会加载任何示例内容，保持与 Android 版「首次使用初始数据清空」一致。
@MainActor
enum DemoData {
    struct Seed {
        var contacts: [Contact]
        var messages: [Message]
        var nextContactId: Int64
        var nextMessageId: Int64
    }

    static func build() -> Seed {
        seedCards()
        seedGroups()

        let now = ChatStore.nowMs()
        let t1 = now - 3600 * 1000 // 1 小时前
        let t2 = now - 7200 * 1000
        let t3 = now - 5400 * 1000
        let t4 = now - 1200 * 1000
        var nextMessageId: Int64 = 1
        var messages: [Message] = []

        func addMessage(
            contactId: Int64,
            text: String,
            fromMe: Bool,
            sentAt: Int64,
            quoteText: String? = nil,
            readStatus: String = "",
            thought: String = "",
            mood: String = "",
            senderName: String = "",
            sticker: Bool = false
        ) {
            messages.append(Message(
                id: nextMessageId,
                contactId: contactId,
                text: text,
                fromMe: fromMe,
                time: ChatStore.timeString(ms: sentAt),
                sentAt: sentAt,
                quoteText: quoteText,
                readStatus: readStatus,
                thought: thought,
                mood: mood,
                senderName: senderName,
                sticker: sticker
            ))
            nextMessageId += 1
        }

        // ===== 小汐（单聊）=====
        addMessage(contactId: 1, text: "在干嘛呀？", fromMe: false, sentAt: t1)
        addMessage(contactId: 1, text: "刚忙完，正想找你", fromMe: true, sentAt: t1 + 60_000, readStatus: "已读")
        addMessage(
            contactId: 1,
            text: "刚刚看到一朵很像你的云，拍下来想给你看",
            fromMe: false,
            sentAt: t1 + 120_000,
            thought: "想和你分享今天的每一件小事",
            mood: "温柔"
        )
        addMessage(contactId: 1, text: "今天过得怎么样？", fromMe: true, sentAt: t1 + 240_000, readStatus: "已读")
        addMessage(
            contactId: 1,
            text: "还不错呀，就是有点累",
            fromMe: false,
            sentAt: t1 + 300_000,
            quoteText: QuoteCodec.encode(fromMe: true, sticker: false, sender: "我", text: "今天过得怎么样？"),
            thought: "有点想让你抱抱我",
            mood: "撒娇"
        )
        addMessage(contactId: 1, text: "pat:我拍了拍小汐", fromMe: false, sentAt: t1 + 420_000)
        addMessage(
            contactId: 1,
            text: "那你早点休息，明天也要元气满满哦",
            fromMe: false,
            sentAt: t1 + 480_000,
            thought: "希望明天也能第一个和你说早安",
            mood: "期待"
        )

        // ===== 阿澈（单聊）=====
        addMessage(
            contactId: 2,
            text: "今晚的月亮好圆",
            fromMe: false,
            sentAt: t2,
            thought: "想和你一起看月亮",
            mood: "温柔"
        )
        addMessage(contactId: 2, text: "我这边也是，刚下楼看了一眼", fromMe: true, sentAt: t2 + 90_000, readStatus: "已读")
        addMessage(contactId: 2, text: "好呀，那下次一起", fromMe: false, sentAt: t2 + 150_000)

        // ===== 周末读书群（群聊）=====
        addMessage(contactId: 3, text: "sys:群聊创建成功", fromMe: false, sentAt: t3 - 600_000)
        addMessage(contactId: 3, text: "周末一起去看展吧", fromMe: false, sentAt: t3, thought: "想和大家一起出门走走", mood: "期待", senderName: "小汐")
        addMessage(contactId: 3, text: "@阿澈 你觉得呢", fromMe: false, sentAt: t3 + 30_000, senderName: "小汐")
        addMessage(contactId: 3, text: "我可以！", fromMe: false, sentAt: t3 + 90_000, senderName: "阿澈")

        // ===== 林晚（带未读）=====
        addMessage(contactId: 4, text: "今天辛苦啦", fromMe: true, sentAt: t4 - 300_000, readStatus: "已读")
        addMessage(contactId: 4, text: "晚安，好梦", fromMe: false, sentAt: t4, thought: "今天也很高兴认识你", mood: "安心")

        func contact(
            id: Int64,
            name: String,
            avatar: String,
            lastMessage: String,
            lastAt: Int64,
            unread: Int = 0,
            mood: String,
            status: String = "在线",
            isGroup: Bool = false
        ) -> Contact {
            Contact(
                id: id,
                name: name,
                avatar: avatar,
                lastMessage: lastMessage,
                time: ChatStore.timeString(ms: lastAt),
                unread: unread,
                mood: mood,
                status: status,
                isGroup: isGroup,
                chatType: "card",
                avatarImage: "",
                lastAt: lastAt
            )
        }

        let contacts: [Contact] = [
            contact(id: 1, name: "小汐", avatar: "汐", lastMessage: "那你早点休息，明天也要元气满满哦", lastAt: t1 + 480_000, mood: "开心"),
            contact(id: 2, name: "阿澈", avatar: "澈", lastMessage: "好呀，那下次一起", lastAt: t2 + 150_000, mood: "平静"),
            contact(id: 3, name: "周末读书群", avatar: "群", lastMessage: "我可以！", lastAt: t3 + 90_000, mood: "开心", status: "3 人", isGroup: true),
            contact(id: 4, name: "林晚", avatar: "晚", lastMessage: "晚安，好梦", lastAt: t4, unread: 2, mood: "心动")
        ]

        return Seed(
            contacts: contacts,
            messages: messages,
            nextContactId: 5,
            nextMessageId: nextMessageId
        )
    }

    private static func seedCards() {
        func card(_ name: String, _ items: [String]) -> [WordCard] {
            items.map { WordCard(name: $0) }
        }
        let categories: [CardCategory] = [
            CardCategory(type: "topBar", name: "天气", items: card("天气", ["晴", "多云", "晚风"])),
            CardCategory(type: "topBar", name: "时间", items: card("时间", ["21:30", "刚刚", "晚上"])),
            CardCategory(type: "topBar", name: "对方状态", items: card("对方状态", ["在线", "正在听歌", "刚放下手机"])),
            CardCategory(type: "topBar", name: "空闲状态", items: card("空闲状态", ["在线", "发呆中", "想你中"])),
            CardCategory(type: "topBar", name: "心情状态", items: card("心情状态", ["开心", "有点想你", "平静"])),
            CardCategory(type: "general", name: "文字", items: card("文字", [
                "今天也想你了", "刚刚看到一朵很像你的云", "晚饭吃了吗", "早点休息，别熬夜", "周末一起去看海吧", "我在听你说"
            ])),
            CardCategory(type: "general", name: "emoji", items: card("emoji", ["😊", "🌙", "✨", "🫧", "🍃", "💌"])),
            CardCategory(type: "general", name: "数字", items: []),
            CardCategory(type: "general", name: "颜文字", items: card("颜文字", ["(｡･ω･｡)ﾉ♡", "(*/ω＼*)", "( ´ ▽ ` )ﾉ"])),
            CardCategory(type: "general", name: "拍一拍", items: card("拍一拍", ["拍了拍你的头说想你啦", "轻轻抱了抱你", "戳了戳你的脸颊"])),
            CardCategory(type: "role", name: "小汐", items: card("小汐", [
                "你今天有没有好好吃饭呀", "我这里下雨了，突然好想你", "晚上想听你讲今天发生的事", "要记得早点睡哦"
            ]), contact: "小汐")
        ]
        CardStore.shared.save(categories)
    }

    private static func seedGroups() {
        GroupStore.shared.save(3, memberIds: [1, 2, 4])
    }
}

// MARK: - 朋友圈演示数据（仅 -demo 时使用，图片生成到临时目录，不写入用户数据目录）

extension DemoData {
    static func buildMoments() -> [Moment] {
        let now = ChatStore.nowMs()
        let cloud = makeDemoImage(
            colors: [UIColor(red: 0.60, green: 0.78, blue: 0.96, alpha: 1), UIColor(red: 0.92, green: 0.96, blue: 1.00, alpha: 1)],
            emoji: "☁️",
            name: "cloud"
        )
        let sun = makeDemoImage(
            colors: [UIColor(red: 1.00, green: 0.86, blue: 0.66, alpha: 1), UIColor(red: 1.00, green: 0.95, blue: 0.86, alpha: 1)],
            emoji: "🌤️",
            name: "sun"
        )
        let sea = makeDemoImage(
            colors: [UIColor(red: 0.55, green: 0.82, blue: 0.90, alpha: 1), UIColor(red: 0.88, green: 0.97, blue: 1.00, alpha: 1)],
            emoji: "🌊",
            name: "sea"
        )
        let moon = makeDemoImage(
            colors: [UIColor(red: 0.40, green: 0.44, blue: 0.72, alpha: 1), UIColor(red: 0.86, green: 0.84, blue: 0.96, alpha: 1)],
            emoji: "🌙",
            name: "moon"
        )
        let flower = makeDemoImage(
            colors: [UIColor(red: 0.98, green: 0.80, blue: 0.88, alpha: 1), UIColor(red: 1.00, green: 0.94, blue: 0.97, alpha: 1)],
            emoji: "🌸",
            name: "flower"
        )

        return [
            Moment(
                id: now - 25 * 60 * 1000,
                name: "小汐",
                text: "刚刚看到一朵很像你的云，拍下来想给你看",
                time: "25分钟前",
                avatar: "汐",
                likes: 2,
                likedByMe: false,
                comments: [
                    MomentComment(author: "阿澈", text: "好漂亮！", createdAt: now - 20 * 60 * 1000),
                    MomentComment(author: "林晚", text: "下次一起去拍", replyTo: "阿澈", createdAt: now - 15 * 60 * 1000)
                ],
                images: [cloud, sun, sea],
                createdAt: now - 25 * 60 * 1000,
                isContactPost: true,
                likeNames: ["阿澈", "林晚"]
            ),
            Moment(
                id: now - 2 * 3600 * 1000,
                name: "我",
                text: "今天把汐笺的 iOS 版搭起来了，慢慢来。",
                time: "2小时前",
                avatar: "我",
                likes: 3,
                likedByMe: true,
                comments: [
                    MomentComment(author: "小汐", text: "好厉害，今天也要早点休息呀", createdAt: now - 3600 * 1000)
                ],
                images: [flower],
                createdAt: now - 2 * 3600 * 1000,
                isContactPost: false,
                likeNames: ["小汐", "阿澈", "林晚"]
            ),
            Moment(
                id: now - 5 * 3600 * 1000,
                name: "阿澈",
                text: "今晚的月亮好圆",
                time: "5小时前",
                avatar: "澈",
                likes: 1,
                likedByMe: false,
                comments: [
                    MomentComment(author: "我", text: "我这边也是", createdAt: now - 4 * 3600 * 1000)
                ],
                images: [moon],
                createdAt: now - 5 * 3600 * 1000,
                isContactPost: true,
                likeNames: ["我"]
            ),
            Moment(
                id: now - 26 * 3600 * 1000,
                name: "小汐",
                text: "周末想去看展，有人一起吗",
                time: "1天前",
                avatar: "汐",
                likes: 2,
                likedByMe: false,
                comments: [],
                images: [],
                createdAt: now - 26 * 3600 * 1000,
                isContactPost: true,
                likeNames: ["我", "阿澈"]
            )
        ]
    }

    private static func makeDemoImage(colors: [UIColor], emoji: String, name: String) -> String {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("xijian-demo", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(name).jpg")
        let size = CGSize(width: 480, height: 480)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors.map { $0.cgColor } as CFArray,
                locations: [0, 1]
            ) {
                cg.drawLinearGradient(
                    gradient,
                    start: .zero,
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }
            let text = emoji as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 200)]
            let textSize = text.size(withAttributes: attrs)
            text.draw(
                at: CGPoint(x: (size.width - textSize.width) / 2, y: (size.height - textSize.height) / 2),
                withAttributes: attrs
            )
        }
        if let data = image.jpegData(compressionQuality: 0.86) {
            try? data.write(to: url, options: .atomic)
        }
        return url.path
    }
}
// MARK: - 日记演示数据（仅 -demo 时使用）

extension DemoData {
    static func buildDiary() -> (entries: [DiaryEntry], categories: [String]) {
        let now = ChatStore.nowMs()
        let noodle = makeDemoImage(
            colors: [UIColor(red: 1.00, green: 0.82, blue: 0.66, alpha: 1), UIColor(red: 1.00, green: 0.95, blue: 0.88, alpha: 1)],
            emoji: "🍜",
            name: "diary-noodle"
        )
        let rain = makeDemoImage(
            colors: [UIColor(red: 0.62, green: 0.74, blue: 0.88, alpha: 1), UIColor(red: 0.90, green: 0.94, blue: 0.99, alpha: 1)],
            emoji: "🌧️",
            name: "diary-rain"
        )
        let sea = makeDemoImage(
            colors: [UIColor(red: 0.55, green: 0.82, blue: 0.90, alpha: 1), UIColor(red: 0.88, green: 0.97, blue: 1.00, alpha: 1)],
            emoji: "🌊",
            name: "diary-sea"
        )
        let sunset = makeDemoImage(
            colors: [UIColor(red: 1.00, green: 0.72, blue: 0.62, alpha: 1), UIColor(red: 1.00, green: 0.93, blue: 0.82, alpha: 1)],
            emoji: "🌅",
            name: "diary-sunset"
        )
        let music = makeDemoImage(
            colors: [UIColor(red: 0.78, green: 0.72, blue: 0.94, alpha: 1), UIColor(red: 0.95, green: 0.93, blue: 1.00, alpha: 1)],
            emoji: "🎧",
            name: "diary-music"
        )

        let entries: [DiaryEntry] = [
            DiaryEntry(
                id: now - 2 * 3600 * 1000 + 101,
                content: "今天把《被讨厌的勇气》又翻了一遍，还是很喜欢那句「自由就是被别人讨厌」。晚上煮了一碗番茄面，窗外下了点小雨。",
                date: now - 2 * 3600 * 1000,
                category: "生活",
                visibility: "private",
                tags: ["读书", "晚餐"],
                images: [noodle, rain],
                likes: 1,
                liked: false,
                favorite: false,
                comments: [
                    DiaryComment(
                        author: "小汐",
                        text: "我也喜欢这句！",
                        date: now - 3600 * 1000,
                        id: 1,
                        likes: 1,
                        likedByMe: true
                    )
                ]
            ),
            DiaryEntry(
                id: now - 26 * 3600 * 1000 + 202,
                content: "和朋友去看了海，风很大，头发被吹得乱七八糟，但是好开心。",
                date: now - 26 * 3600 * 1000,
                category: "心情",
                visibility: "public",
                tags: ["看海", "周末"],
                images: [sea, sunset],
                likes: 2,
                liked: false,
                favorite: true,
                comments: [
                    DiaryComment(author: "阿澈", text: "好羡慕！", date: now - 24 * 3600 * 1000, id: 2),
                    DiaryComment(author: "小汐", text: "下次一起去呀", date: now - 23 * 3600 * 1000, id: 3, replyTo: "阿澈")
                ]
            ),
            DiaryEntry(
                id: now - 3 * 24 * 3600 * 1000 + 303,
                content: "下雨天适合窝在沙发里听完一整张专辑。",
                date: now - 3 * 24 * 3600 * 1000,
                category: "生活",
                visibility: "private",
                tags: ["音乐"],
                images: [music],
                likes: 0,
                liked: false,
                favorite: true,
                comments: []
            )
        ]
        return (entries, ["生活", "心情", "读书"])
    }
}
// MARK: - 人物档案演示数据（仅 -demo 时使用）

extension DemoData {
    static func buildPersonas() -> [Persona] {
        let now = ChatStore.nowMs()
        let idPhoto = makeDemoImage(
            colors: [UIColor(red: 0.72, green: 0.84, blue: 0.96, alpha: 1), UIColor(red: 0.95, green: 0.97, blue: 1.00, alpha: 1)],
            emoji: "🌙",
            name: "persona-xiaoxi"
        )
        return [
            Persona(
                id: 1001,
                name: "小汐",
                fields: [
                    "who.nickname": "小汐",
                    "who.birthday": "10月16日",
                    "who.age": "十九岁左右",
                    "who.identity": "学生",
                    "who.personality": "温柔、慢热、其实很在意",
                    "who.look": "喜欢穿浅色毛衣，笑起来眼睛弯弯的",
                    "id.photo": idPhoto
                ],
                tags: ["看海", "周末", "读书"],
                summaries: [
                    PersonaSummary(
                        id: 1,
                        text: "温柔细心，总是先关心你有没有好好吃饭。",
                        diaryId: now - 26 * 3600 * 1000 + 202,
                        diaryDate: now - 26 * 3600 * 1000,
                        sourceText: "和朋友去看了海，风很大…"
                    )
                ]
            ),
            Persona(
                id: 1002,
                name: "阿澈",
                fields: [
                    "who.nickname": "阿澈",
                    "who.birthday": "3月2日",
                    "who.personality": "话不多，但很可靠"
                ],
                tags: ["周末", "看海"],
                summaries: []
            )
        ]
    }
}
// MARK: - 信件演示数据（仅 -demo 时使用）

extension DemoData {
    static func buildLetters() -> [Letter] {
        let now = ChatStore.nowMs()

        func word(_ name: String, _ category: String = "文字") -> LetterWord {
            LetterWord(name: name, category: category)
        }
        let xiaoxiWords: [LetterWord] = [
            word("今天"), word("路过"), word("海边"), word("的时候"), word("突然"),
            word("想起"), word("你"), word("说"), word("想"), word("一起"),
            word("看海"), word("🌊", "emoji"), word("晚安")
        ]

        let letter1 = Letter(
            id: now - 3 * 3600 * 1000,
            from: "小汐",
            content: "",
            timestamp: now - 3 * 3600 * 1000,
            read: true,
            favorite: true,
            pinned: true,
            outgoing: false,
            replies: [
                "亲爱的 我，\n\n好呀 周末 一起 去 看海 吧\n\n小汐\n\(Self.letterTimeText(now - 2 * 3600 * 1000))"
            ],
            annotations: [
                LetterAnnotation(
                    paragraph: -1,
                    text: "下次想和你一起去这里",
                    timestamp: now - 150 * 60 * 1000,
                    wordIndex: 2,
                    wordStart: 2,
                    wordEnd: 2,
                    wordIndices: [2]
                ),
                LetterAnnotation(
                    paragraph: -1,
                    text: "这句话我记了很久",
                    timestamp: now - 140 * 60 * 1000,
                    wordIndex: 9,
                    wordStart: 6,
                    wordEnd: 8,
                    wordIndices: [6, 7, 8]
                )
            ],
            words: xiaoxiWords
        )

        let letter2 = Letter(
            id: now - 26 * 3600 * 1000,
            from: "阿澈",
            content: "今晚的月亮很圆，\n\n下楼的时候突然想到，如果你也在就好了。\n\n最近睡得好吗？记得早点休息。",
            timestamp: now - 26 * 3600 * 1000,
            read: false,
            favorite: false,
            pinned: false,
            outgoing: false,
            annotations: [
                LetterAnnotation(paragraph: 2, text: "好想也看看那天的月亮", timestamp: now - 20 * 3600 * 1000)
            ]
        )

        let letter3 = Letter(
            id: now - 5 * 3600 * 1000,
            from: "小汐",
            content: "",
            timestamp: now - 5 * 3600 * 1000,
            read: true,
            favorite: false,
            pinned: false,
            outgoing: true,
            replies: [
                "亲爱的 我，\n\n今天 也 想 你 呀\n\n小汐\n\(Self.letterTimeText(now - 4 * 3600 * 1000))"
            ],
            words: [word("今天也很想你")]
        )

        let letter4 = Letter(
            id: now - 30 * 60 * 1000,
            from: "林晚",
            content: "",
            timestamp: now - 30 * 60 * 1000,
            read: true,
            favorite: false,
            pinned: false,
            outgoing: true,
            words: [word("晚安"), word("好梦")]
        )

        return [letter1, letter2, letter3, letter4]
    }

    private static func letterTimeText(_ ms: Int64) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy/M/d HH:mm"
        return formatter.string(from: Date(timeIntervalSince1970: Double(ms) / 1000))
    }
}
// MARK: - 待办演示数据（仅 -demo 时使用）

extension DemoData {
    static func buildTodos() -> [TodoItem] {
        let now = ChatStore.nowMs()
        return [
            TodoItem(
                id: now - 1 * 3600 * 1000,
                text: "把《被讨厌的勇气》读完",
                notes: "读到第三章就好",
                priority: 2,
                contactName: "小汐",
                deadlineAt: now + 2 * 3600 * 1000,
                done: false,
                createdAt: now - 1 * 3600 * 1000
            ),
            TodoItem(
                id: now - 2 * 3600 * 1000,
                text: "给阳台的绿植浇水",
                notes: "",
                priority: 1,
                contactName: "",
                deadlineAt: 0,
                done: false,
                createdAt: now - 2 * 3600 * 1000
            ),
            TodoItem(
                id: now - 4 * 3600 * 1000,
                text: "寄出给朋友的生日贺卡",
                notes: "记得贴上邮票",
                priority: 3,
                contactName: "林晚",
                deadlineAt: now - 1 * 3600 * 1000,
                done: false,
                createdAt: now - 4 * 3600 * 1000,
                failReason: "那天加班到很晚，回家就忘了"
            ),
            TodoItem(
                id: now - 6 * 3600 * 1000,
                text: "整理这周的照片",
                notes: "",
                priority: 0,
                contactName: "",
                deadlineAt: now - 5 * 3600 * 1000,
                done: true,
                createdAt: now - 6 * 3600 * 1000,
                completedAt: now - 5 * 3600 * 1000 - 600_000,
                completeNote: "整理完心情很好"
            )
        ]
    }
}

// MARK: - 记账 / 商店演示数据（仅 -demo 时使用）

extension DemoData {
    struct LedgerSeed {
        var books: [LedgerBook]
        var entries: [LedgerEntry]
        var budget: LedgerBudget
    }

    struct ShopSeed {
        var goods: [ShopGood]
        var cart: [ShopCartLine]
        var gifts: [ShopGift]
    }

    static func buildLedger() -> LedgerSeed {
        let cal = Calendar.current
        let now = Date()

        func daysAgo(_ offset: Int, _ hour: Int, _ minute: Int) -> (String, Int64) {
            let base = cal.date(byAdding: .day, value: -offset, to: now) ?? now
            var comps = cal.dateComponents([.year, .month, .day], from: base)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            let d = cal.date(from: comps) ?? base
            let c = cal.dateComponents([.year, .month, .day], from: d)
            let date = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            return (date, Int64(d.timeIntervalSince1970 * 1000))
        }

        func monthsAgo(_ months: Int, _ day: Int, _ hour: Int, _ minute: Int) -> (String, Int64) {
            let base = cal.date(byAdding: .month, value: -months, to: now) ?? now
            var comps = cal.dateComponents([.year, .month], from: base)
            comps.day = min(day, cal.range(of: .day, in: .month, for: base)?.count ?? day)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            let d = cal.date(from: comps) ?? base
            let c = cal.dateComponents([.year, .month, .day], from: d)
            let date = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            return (date, Int64(d.timeIntervalSince1970 * 1000))
        }

        let books: [LedgerBook] = [
            LedgerBook(id: "bk_demo_0", name: "微信", balance: 1280.50, includeTotal: true),
            LedgerBook(id: "bk_demo_1", name: "支付宝", balance: 3450.00, includeTotal: true),
            LedgerBook(id: "bk_demo_2", name: "银行卡", balance: 18600.00, includeTotal: true),
            LedgerBook(id: "bk_demo_3", name: "零钱通", balance: 5200.00, includeTotal: true),
            LedgerBook(id: "bk_demo_4", name: "余额宝", balance: 8800.00, includeTotal: true),
            LedgerBook(id: "bk_demo_5", name: "恋爱基金", balance: 1314.00, includeTotal: false, isContact: true, contactName: "小汐")
        ]

        var entries: [LedgerEntry] = []
        func add(_ type: String, _ amount: Double, _ cat: String, _ note: String, _ dateTs: (String, Int64), _ bookId: String) {
            entries.append(LedgerEntry(
                id: "lg_demo_\(entries.count)",
                type: type,
                amount: amount,
                cat: cat,
                note: note,
                ts: dateTs.1,
                date: dateTs.0,
                bookId: bookId
            ))
        }
        add("expense", 6.0, "交通", "地铁通勤", daysAgo(0, 8, 40), "bk_demo_1")
        add("expense", 18.0, "娱乐", "视频会员续费", daysAgo(0, 9, 0), "bk_demo_0")
        add("expense", 12.5, "日用", "便利店", daysAgo(0, 11, 30), "bk_demo_1")
        add("expense", 32.5, "餐饮", "午饭 · 番茄牛腩饭", daysAgo(0, 12, 20), "bk_demo_0")
        add("expense", 18.0, "餐饮", "下午茶奶茶", daysAgo(0, 15, 10), "bk_demo_0")
        add("income", 88.0, "红包", "朋友还的红包", daysAgo(0, 16, 0), "bk_demo_0")
        add("expense", 199.0, "购物", "连衣裙定金", daysAgo(1, 20, 5), "bk_demo_1")
        add("expense", 45.8, "日用", "洗衣液和纸巾", daysAgo(1, 19, 30), "bk_demo_1")
        add("expense", 68.0, "餐饮", "和朋友吃火锅", daysAgo(1, 18, 45), "bk_demo_0")
        add("expense", 88.0, "娱乐", "电影票 · 周末场", daysAgo(2, 20, 30), "bk_demo_0")
        add("expense", 200.0, "红包", "给妈妈发红包", daysAgo(2, 10, 0), "bk_demo_0")
        add("expense", 26.0, "餐饮", "早餐豆浆油条", daysAgo(3, 8, 15), "bk_demo_0")
        add("income", 8500.0, "工资", "本月工资", daysAgo(3, 10, 0), "bk_demo_2")
        add("expense", 1500.0, "居住", "房租", daysAgo(4, 9, 0), "bk_demo_2")
        add("expense", 35.0, "医疗", "感冒药", daysAgo(4, 21, 0), "bk_demo_1")
        add("income", 500.0, "奖金", "项目奖金", daysAgo(5, 11, 0), "bk_demo_2")
        add("expense", 128.0, "餐饮", "周末聚餐", daysAgo(5, 19, 0), "bk_demo_0")
        add("expense", 79.0, "日用", "洗发水", daysAgo(6, 22, 0), "bk_demo_1")
        add("expense", 120.0, "餐饮", "", monthsAgo(1, 8, 12, 0), "bk_demo_0")
        add("expense", 320.0, "购物", "", monthsAgo(1, 12, 16, 0), "bk_demo_1")
        add("expense", 45.0, "交通", "", monthsAgo(1, 15, 8, 0), "bk_demo_1")
        add("expense", 88.0, "娱乐", "", monthsAgo(1, 18, 20, 0), "bk_demo_0")
        add("expense", 66.0, "日用", "", monthsAgo(1, 20, 19, 0), "bk_demo_1")
        add("income", 8500.0, "工资", "", monthsAgo(1, 5, 10, 0), "bk_demo_2")
        add("expense", 200.0, "餐饮", "", monthsAgo(2, 6, 12, 0), "bk_demo_0")
        add("expense", 1500.0, "居住", "", monthsAgo(2, 4, 9, 0), "bk_demo_2")
        add("income", 8500.0, "工资", "", monthsAgo(2, 5, 10, 0), "bk_demo_2")

        let budget = LedgerBudget(
            monthly: 4000,
            cats: ["餐饮": 1200, "购物": 800, "交通": 400, "娱乐": 500, "日用": 300],
            catOrder: ["餐饮", "购物", "交通", "娱乐", "日用"]
        )
        return LedgerSeed(books: books, entries: entries, budget: budget)
    }

    static func buildShop() -> ShopSeed {
        let now = ChatStore.nowMs()
        let goods = ShopStore.defaultGoods()
        let cart: [ShopCartLine] = [
            ShopCartLine(goodId: "gd_f1", qty: 2),
            ShopCartLine(goodId: "gd_o1", qty: 1)
        ]
        let gifts: [ShopGift] = [
            ShopGift(
                id: "gd_demo_1",
                direction: "sent",
                toContact: "小汐",
                items: [
                    ShopGiftItem(name: "奶茶", price: 18.0, qty: 2),
                    ShopGiftItem(name: "蛋糕", price: 188.0, qty: 1)
                ],
                total: 224.0,
                note: "今天也要开开心心呀",
                pack: "精美礼盒",
                ts: now - 3600 * 1000
            ),
            ShopGift(
                id: "gd_demo_2",
                direction: "received",
                fromContact: "阿澈",
                content: "一束向日葵",
                total: 99.0,
                note: "看见向日葵就想起你",
                ts: now - 26 * 3600 * 1000
            )
        ]
        return ShopSeed(goods: goods, cart: cart, gifts: gifts)
    }

    // MARK: - 占卜演示记录（仅 -demo 时使用）

    static func buildDivine() -> [DivineRecord] {
        let now = ChatStore.nowMs()
        var records: [DivineRecord] = []

        // 1) 塔罗 · 时间流（带 AI 解读 / 自己解读 / 追问）
        let time3 = DivineData.spreadsFor("tarot").first { $0.id == "time3" } ?? DivineData.tarotSpreads[0]
        let draws1 = ["恋人(逆)", "星星(正)", "太阳(正)"].compactMap { divineParseCardString($0) }
        let q1 = "接下来我们的关系会怎么发展？"
        let t1 = "小汐"
        let summary1 = divineBuildSummary(mode: "tarot", spread: time3, target: t1, draw: draws1)
        let text1 = divineBuildResultText(mode: "tarot", spread: time3, target: t1, question: q1, draw: draws1)
        var r1 = divineBuildRecord(mode: "tarot", spread: time3, target: t1, question: q1, draw: draws1, text: text1, summary: summary1)
        r1.t = now - 2 * 3600 * 1000
        r1.interp = "【直接回答】你们的关系正在从一点犹豫走向更明亮、更坦诚的阶段，接下来会比现在更亲近。\n【逐张牌面】过去位是恋人逆位：之前彼此都有一些没说出口的犹豫，沟通里带着一点试探；现在位是星星正位：代表希望与被治愈，你们正在重新建立信任，很多小事都在慢慢变好；未来位是太阳正位：能量明亮，关系会进入轻松、愉快的阶段。\n【具体解读】从恋人逆位走到星星、再到太阳，是一条由犹疑走向坦然的线。你可以放心一点，把想说的话说清楚，对方接得住。"
        r1.selfInterp = "我觉得我们正在慢慢靠近，先保持真诚，不必着急。"
        r1.asks = [
            DivineAsk(
                t: now - 3600 * 1000,
                q: "那我现在应该主动一点吗？",
                mode: "追问",
                text: "可以，先从一句轻松的问候开始，不用一次把所有话都说完。",
                isSelf: false,
                textHistory: ["可以，先从一句轻松的问候开始，不用一次把所有话都说完。"],
                cards: ["圣杯二(正)"]
            ),
            DivineAsk(
                t: now - 40 * 60 * 1000,
                q: "如果我主动约 TA 周末见面呢？",
                mode: "追问",
                text: "我觉得可以先问问对方周末有没有空，选一个轻松的地方见面。",
                isSelf: true,
                textHistory: ["我觉得可以先问问对方周末有没有空，选一个轻松的地方见面。"]
            )
        ]
        records.append(r1)

        // 2) 塔罗 · 1 张
        let c1 = DivineData.spreadsFor("tarot").first { $0.id == "c1" } ?? DivineData.tarotSpreads[0]
        let draws3 = ["女祭司(正)"].compactMap { divineParseCardString($0) }
        let summary3 = divineBuildSummary(mode: "tarot", spread: c1, target: "阿澈", draw: draws3)
        let text3 = divineBuildResultText(mode: "tarot", spread: c1, target: "阿澈", question: "", draw: draws3)
        var r3 = divineBuildRecord(mode: "tarot", spread: c1, target: "阿澈", question: "", draw: draws3, text: text3, summary: summary3)
        r3.t = now - 5 * 3600 * 1000
        records.append(r3)

        // 3) 雷诺曼 · 5 张线（昨天）
        let l5 = DivineData.spreadsFor("leno").first { $0.id == "l5" } ?? DivineData.lenormandSpreads[2]
        let draws2 = ["骑手", "云", "钥匙", "山", "信"].compactMap { divineParseCardString($0) }
        let q2 = "最近工作上有什么值得注意的？"
        let summary2 = divineBuildSummary(mode: "leno", spread: l5, target: "", draw: draws2)
        let text2 = divineBuildResultText(mode: "leno", spread: l5, target: "", question: q2, draw: draws2)
        var r2 = divineBuildRecord(mode: "leno", spread: l5, target: "", question: q2, draw: draws2, text: text2, summary: summary2)
        r2.t = now - 26 * 3600 * 1000
        r2.selfInterp = "先把消息确认清楚，再决定要不要开始新的尝试。"
        records.append(r2)

        return records
    }

    // MARK: - 互动演示统计 / 潮汐演示数据（仅 -demo 时使用）

    struct InteractionDemoSeed {
        var responses: [InteractionResponse]
        var usage: [InteractionUsage]
    }

    static func buildInteractionDemo() -> InteractionDemoSeed {
        let now = ChatStore.nowMs()
        let hour: Int64 = 3600 * 1000
        let usage: [InteractionUsage] = [
            InteractionUsage(contactId: 1, contactName: "小汐", interactionId: "seed_sleep_1", title: "今晚早点休息吧", content: "别熬太晚啦，早点洗漱躺到床上，晚安。", kind: "reminder", count: 6, lastTimestamp: now - 2 * hour),
            InteractionUsage(contactId: 1, contactName: "小汐", interactionId: "seed_choice_2", title: "想问问你", content: "今晚想吃什么？", kind: "choice", count: 4, lastTimestamp: now - 5 * hour),
            InteractionUsage(contactId: 1, contactName: "小汐", interactionId: "seed_eat_4", title: "该吃午饭啦", content: "中午了，去吃顿好吃的午饭吧，别凑合。", kind: "reminder", count: 3, lastTimestamp: now - 26 * hour),
            InteractionUsage(contactId: 1, contactName: "小汐", interactionId: "seed_fill_1", title: "想听听你的答案", content: "今天有什么让你开心的小事？", kind: "fill", count: 2, lastTimestamp: now - 30 * hour),
            InteractionUsage(contactId: 2, contactName: "阿澈", interactionId: "seed_choice_1", title: "想问问你", content: "我今天有个聚会，帮我选一条领带", kind: "choice", count: 3, lastTimestamp: now - 4 * hour),
            InteractionUsage(contactId: 2, contactName: "阿澈", interactionId: "seed_eat_1", title: "该吃早饭啦", content: "起来记得吃早餐，别空着肚子。", kind: "reminder", count: 2, lastTimestamp: now - 9 * hour),
            InteractionUsage(contactId: 4, contactName: "林晚", interactionId: "seed_fill_3", title: "想听听你的答案", content: "此刻最想对我说的一句话是什么？", kind: "fill", count: 1, lastTimestamp: now - 50 * hour)
        ]
        let responses: [InteractionResponse] = [
            InteractionResponse(interactionId: "seed_choice_2", contactId: 1, contactName: "小汐", kind: "choice", question: "今晚想吃什么？", answer: "火锅", timestamp: now - 4 * hour),
            InteractionResponse(interactionId: "seed_fill_1", contactId: 1, contactName: "小汐", kind: "fill", question: "今天有什么让你开心的小事？", answer: "回家路上看到一只橘猫，蹲在花坛边晒太阳。", timestamp: now - 29 * hour),
            InteractionResponse(interactionId: "seed_choice_1", contactId: 2, contactName: "阿澈", kind: "choice", question: "我今天有个聚会，帮我选一条领带", answer: "藏青", timestamp: now - 3 * hour)
        ]
        return InteractionDemoSeed(responses: responses, usage: usage)
    }

    static func buildTidePeriods() -> [TidePeriod] {
        let today = TideDate.today()
        return [
            TidePeriod(id: 1, startDate: TideDate.format(TideDate.addDays(today, -58)), endDate: TideDate.format(TideDate.addDays(today, -54)), note: ""),
            TidePeriod(id: 2, startDate: TideDate.format(TideDate.addDays(today, -30)), endDate: TideDate.format(TideDate.addDays(today, -26)), note: ""),
            TidePeriod(id: 3, startDate: TideDate.format(TideDate.addDays(today, -2)), endDate: "", note: "")
        ]
    }

    static func buildTideNotes() -> [String: String] {
        let today = TideDate.today()
        return [
            TideDate.format(TideDate.addDays(today, -1)): "第一天，肚子有点不舒服，喝了红糖水早早就睡了。",
            TideDate.format(TideDate.addDays(today, -12)): "心情不错，晚上去散了步。"
        ]
    }
}