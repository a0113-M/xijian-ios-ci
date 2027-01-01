import Foundation
import Combine
import UIKit

/// 占卜牌库静态数据（牌义 / 牌阵），对应 Android data/DivineStore.kt 的 companion 数据。
enum DivineData {
    static let majors: [DivineCard] = [
        DivineCard(n: "0", name: "愚者", up: "新的开始", rev: "尚未起程", upT: "一段轻盈的新旅程正在展开，别怕走岔路", revT: "想得太多反而迈不开步，先迈一小步也好", image: "m00.jpg"),
        DivineCard(n: "I", name: "魔术师", up: "心想事成", rev: "用力过猛", upT: "手里的资源比你以为的多，大胆去用", revT: "别急着表现，先把手上的事做扎实", image: "m01.jpg"),
        DivineCard(n: "II", name: "女祭司", up: "内在直觉", rev: "忽略心声", upT: "答案早就在心里了，安静听一听", revT: "外面的声音太吵，记得回头问问自己", image: "m02.jpg"),
        DivineCard(n: "III", name: "皇后", up: "温柔丰盛", rev: "需要滋养", upT: "被好好爱着的感觉，正在慢慢靠近", revT: "先照顾好自己，才有力气在乎别人", image: "m03.jpg"),
        DivineCard(n: "IV", name: "皇帝", up: "稳定掌控", rev: "适度放手", upT: "秩序会带来安全感，稳稳的就好", revT: "抓太紧会累，让一部分顺其自然", image: "m04.jpg"),
        DivineCard(n: "V", name: "教皇", up: "良师指引", rev: "守旧", upT: "身边有值得信任的经验，听一听", revT: "老办法不一定适用，试试新思路", image: "m05.jpg"),
        DivineCard(n: "VI", name: "恋人", up: "心动连结", rev: "心有犹疑", upT: "重要的相遇正在发生，坦诚一点", revT: "别急着下结论，让心再确认一会儿", image: "m06.jpg"),
        DivineCard(n: "VII", name: "战车", up: "勇往直前", rev: "调整方向", upT: "握紧方向盘，这一程你会赢", revT: "停下来校准方向，不是认输", image: "m07.jpg"),
        DivineCard(n: "VIII", name: "力量", up: "温柔坚定", rev: "自我怀疑", upT: "耐心比蛮力有用，你比想象中强大", revT: "怀疑自己时，回头看看走过的路", image: "m08.jpg"),
        DivineCard(n: "IX", name: "隐士", up: "向内沉淀", rev: "适度出走", upT: "一个人安静待会儿，答案会亮起来", revT: "独处太久会闷，出去见见光和人", image: "m09.jpg"),
        DivineCard(n: "X", name: "命运之轮", up: "时来运转", rev: "静待花开", upT: "轮子转起来了，顺着势走更轻松", revT: "时机未到，蓄力也是前进", image: "m10.jpg"),
        DivineCard(n: "XI", name: "正义", up: "公正平衡", rev: "失衡", upT: "诚实会替你做出最好的选择", revT: "心里的秤有点歪，找平衡点", image: "m11.jpg"),
        DivineCard(n: "XII", name: "倒吊人", up: "换个角度", rev: "原地打转", upT: "换个角度，问题忽然就不一样了", revT: "别钻牛角尖，退一步海阔天空", image: "m12.jpg"),
        DivineCard(n: "XIII", name: "死神", up: "告别新生", rev: "恋恋不舍", upT: "旧的谢幕，新的排队登场", revT: "有些告别躲不掉，轻一点放手", image: "m13.jpg"),
        DivineCard(n: "XIV", name: "节制", up: "调和耐心", rev: "急躁", upT: "慢慢来比较快，火候刚好", revT: "别催结果，好事需要时间", image: "m14.jpg"),
        DivineCard(n: "XV", name: "恶魔", up: "看清执念", rev: "解开束缚", upT: "该松手的东西被看见了，恭喜", revT: "别被「必须」绑住，你有得选", image: "m15.jpg"),
        DivineCard(n: "XVI", name: "塔", up: "破而后立", rev: "虚惊一场", upT: "不稳的掉光了，留下来的更稳", revT: "担心的崩塌没发生，安心", image: "m16.jpg"),
        DivineCard(n: "XVII", name: "星星", up: "希望治愈", rev: "短暂迷雾", upT: "许个愿吧，星星在认真听", revT: "光被云挡住了，但星还在", image: "m17.jpg"),
        DivineCard(n: "XVIII", name: "月亮", up: "跟随直觉", rev: "拨开迷雾", upT: "雾里也有路，跟着感觉走", revT: "不安多是想象，看清就不怕了", image: "m18.jpg"),
        DivineCard(n: "XIX", name: "太阳", up: "明亮活力", rev: "攒攒能量", upT: "今天自带阳光，笑一个", revT: "电量偏低，晒晒太阳充充电", image: "m19.jpg"),
        DivineCard(n: "XX", name: "审判", up: "觉醒召唤", rev: "自我怀疑", upT: "重要的声音在呼唤你，别错过", revT: "别急着否定自己，你比想象中好", image: "m20.jpg"),
        DivineCard(n: "XXI", name: "世界", up: "圆满达成", rev: "临门一脚", upT: "一个章节要圆满了，庆祝吧", revT: "差一点点坚持，收尾要漂亮", image: "m21.jpg")
    ]

    static let minors: [DivineCard] = {
        var result: [DivineCard] = []
        let suitNumbers = ["A", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
        let courtNumbers = ["侍从", "骑士", "王后", "国王"]
        let suits: [(suit: String, code: String, kws: [String])] = [
            ("权杖", "w", ["新的行动", "计划酝酿", "向外扩展", "小小庆祝", "良性竞争", "阶段性胜利", "坚守立场", "快速进展", "咬牙坚持", "压力与责任"]),
            ("圣杯", "c", ["新的心意", "相互吸引", "友谊喜悦", "兴致缺缺", "失落释怀", "温暖回忆", "幻想与选择", "放下前行", "愿望成真", "情感圆满"]),
            ("宝剑", "s", ["真相清晰", "两难抉择", "小小刺痛", "静养休整", "化解分歧", "渡过难关", "以智取胜", "挣脱束缚", "深夜焦虑", "黎明前的夜"]),
            ("星币", "p", ["新的机会", "权衡取舍", "协作成果", "守住拥有", "暂时匮乏", "给予帮助", "耐心评估", "勤勉精进", "独立富足", "圆满传承"])
        ]
        let suitTheme = ["权杖": "行动与热情", "圣杯": "情感与直觉", "宝剑": "思维与真相", "星币": "物质与安稳"]
        let courtKws: [String: [String]] = [
            "权杖": ["跃跃欲试", "一腔冲劲", "热情大方", "可靠引领"],
            "圣杯": ["心动的消息", "浪漫的邀约", "温柔体贴", "情感成熟"],
            "宝剑": ["机敏警觉", "果断迅速", "清醒理智", "理性权威"],
            "星币": ["认真学习", "稳步前进", "丰饶滋养", "安稳富足"]
        ]
        for (suit, code, kws) in suits {
            let theme = suitTheme[suit] ?? ""
            for i in 0..<10 {
                let num = i == 0 ? 1 : i + 1
                let n = i == 0 ? "A" : String(i + 1)
                result.append(DivineCard(
                    n: n,
                    name: suit + suitNumbers[i],
                    up: kws[i],
                    rev: kws[i] + "受阻",
                    upT: theme + "领域的「" + kws[i] + "」正在发生",
                    revT: theme + "的能量暂时停滞，别急，会回来的",
                    image: code + String(format: "%02d", num) + ".jpg"
                ))
            }
            for (index, court) in courtNumbers.enumerated() {
                let kw = (courtKws[suit] ?? [])[index]
                result.append(DivineCard(
                    n: court,
                    name: suit + court,
                    up: kw,
                    rev: kw + "受阻",
                    upT: theme + "的「" + kw + "」出现在身边",
                    revT: theme + "的能量需要一点引导",
                    image: code + String(format: "%02d", index + 11) + ".jpg"
                ))
            }
        }
        return result
    }()

    static let tarot: [DivineCard] = majors + minors

    static let lenormand: [DivineCard] = {
        let raw: [(String, String)] = [
            ("骑手", "消息到来"), ("三叶草", "小确幸"), ("船", "远行变动"), ("房子", "安稳根基"),
            ("树", "成长健康"), ("云", "短暂困惑"), ("蛇", "他人介入"), ("棺材", "一段结束"),
            ("花束", "礼物惊喜"), ("镰刀", "干脆利落"), ("鞭子", "小摩擦"), ("鸟", "交流絮语"),
            ("孩子", "崭新开始"), ("狐狸", "保持警惕"), ("熊", "力量守护"), ("星星", "希望指引"),
            ("鹳", "积极转变"), ("狗", "忠诚陪伴"), ("塔", "界限孤独"), ("公园", "社交联结"),
            ("山", "暂时阻碍"), ("路口", "面临选择"), ("老鼠", "悄悄消耗"), ("心", "爱与真心"),
            ("戒指", "承诺绑定"), ("书", "未知秘密"), ("信", "书面消息"), ("男人", "他"),
            ("女人", "她"), ("百合", "平和成熟"), ("太阳", "成功温暖"), ("月亮", "声誉好感"),
            ("钥匙", "问题解开"), ("鱼", "财富流动"), ("锚", "稳定落定"), ("十字", "考验成长")
        ]
        return raw.enumerated().map { index, pair in
            DivineCard(
                n: String(index + 1),
                name: pair.0,
                up: pair.1,
                rev: pair.1,
                upT: pair.1 + "的能量围绕着你",
                revT: pair.1 + "（能量偏弱，留意细节）",
                image: String(format: "lenormand/%02d.jpg", index + 1),
                tarot: false
            )
        }
    }()

    static let tarotSpreads: [DivineSpread] = [
        DivineSpread(id: "c1", name: "1 张", count: 1),
        DivineSpread(id: "c3", name: "3 张", count: 3),
        DivineSpread(id: "time3", name: "时间流", count: 3, positions: ["过去", "现在", "未来"]),
        DivineSpread(
            id: "cross5",
            name: "十字牌阵",
            count: 5,
            positions: ["现状", "阻碍", "根源", "建议", "结果"],
            cols: 3,
            cells: [
                DivineCell(row: 1, col: 1), DivineCell(row: 1, col: 0), DivineCell(row: 2, col: 1),
                DivineCell(row: 0, col: 1), DivineCell(row: 1, col: 2)
            ]
        ),
        DivineSpread(
            id: "celtic10",
            name: "凯尔特十字",
            count: 10,
            positions: ["现状", "阻碍", "目标", "根源", "过去", "未来", "自我", "环境", "希望与担忧", "结果"],
            cols: 4,
            cells: [
                DivineCell(row: 1, col: 1), DivineCell(row: 1, col: 1), DivineCell(row: 0, col: 1),
                DivineCell(row: 2, col: 1), DivineCell(row: 1, col: 0), DivineCell(row: 1, col: 2),
                DivineCell(row: 3, col: 3), DivineCell(row: 2, col: 3), DivineCell(row: 1, col: 3),
                DivineCell(row: 0, col: 3)
            ],
            crossing: [1]
        )
    ]

    static let lenormandSpreads: [DivineSpread] = [
        DivineSpread(id: "l1", name: "1 张", count: 1, positions: ["核心指引"]),
        DivineSpread(id: "l3", name: "3 张线", count: 3, positions: ["过去", "现在", "未来"]),
        DivineSpread(id: "l5", name: "5 张线", count: 5, positions: ["现状", "阻碍", "建议", "结果", "补充"]),
        DivineSpread(id: "l7", name: "7 张线", count: 7, positions: ["起因", "现状", "隐藏", "建议", "阻碍", "结果", "提醒"]),
        DivineSpread(
            id: "l9",
            name: "9 张九宫",
            count: 9,
            positions: ["过去", "现在", "未来", "原因", "核心", "结果", "建议", "阻碍", "提醒"],
            cols: 3,
            cells: (0..<9).map { DivineCell(row: $0 / 3, col: $0 % 3) }
        )
    ]

    static let spreads: [DivineSpread] = tarotSpreads

    static func spreadsFor(_ mode: String) -> [DivineSpread] {
        mode == "leno" ? lenormandSpreads : tarotSpreads
    }

    static func cardsFor(_ mode: String) -> [DivineCard] {
        mode == "leno" ? lenormand : tarot
    }

    static func cardIndex(_ card: DivineCard) -> Int {
        let pool = card.tarot ? tarot : lenormand
        return pool.firstIndex { $0.name == card.name && $0.n == card.n } ?? -1
    }

    /// 每日一张：按日期 + 模式做 32 位无符号哈希取牌（与 Android 一致）。
    static func dailyCard(mode: String = "tarot") -> (card: DivineCard, reversed: Bool) {
        let cal = Calendar.current
        let now = Date()
        let key = "\(cal.component(.year, from: now))-\(cal.component(.month, from: now))-\(cal.component(.day, from: now))|\(mode)"
        var seed: UInt32 = 0
        for scalar in key.unicodeScalars {
            seed = (seed &* 31 &+ UInt32(scalar.value)) & 0xFFFFFFFF
        }
        if mode == "leno" {
            let index = Int(seed % UInt32(lenormand.count))
            return (lenormand[index], false)
        } else {
            let index = Int(seed % UInt32(majors.count))
            return (majors[index], (seed % 7) == 0)
        }
    }

    /// 卡牌内置图片（来自 Assets.xcassets 的 divine_tarot_* / divine_lenormand_*）。
    static func cardAssetImage(_ card: DivineCard) -> UIImage? {
        guard let image = card.image else { return nil }
        let base = (image as NSString).lastPathComponent.replacingOccurrences(of: ".jpg", with: "")
        let name: String
        if image.hasPrefix("lenormand/") {
            name = "divine_lenormand_" + base
        } else {
            name = "divine_tarot_" + base
        }
        return UIImage(named: name)
    }
}

/// 占卜历史记录与解牌指令（移植自 Android data/DivineStore.kt 的存储部分）。
/// 持久化到 divine.json；AI 部分留待阶段 4。
@MainActor
final class DivineStore: ObservableObject {
    static let shared = DivineStore()

    @Published private(set) var history: [DivineRecord] = []
    @Published private(set) var interpretInstruction: String = ""

    private var loaded = false

    private struct DivineFile: Codable {
        var history: [DivineRecord] = []
        var interpretInstruction: String = ""
    }

    private init() {}

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            history = DemoData.buildDivine()
            return
        }
        if let saved = LocalJSON.load("divine.json", as: DivineFile.self) {
            history = saved.history
            interpretInstruction = saved.interpretInstruction
        }
    }

    private func persist() {
        guard !AppEnvironment.isDemo else { return }
        LocalJSON.save(DivineFile(history: history, interpretInstruction: interpretInstruction), to: "divine.json")
    }

    func saveInterpretInstruction(_ value: String) {
        loadIfNeeded()
        interpretInstruction = value.trimmingCharacters(in: .whitespacesAndNewlines)
        persist()
    }

    func saveHistory(_ records: [DivineRecord]) {
        loadIfNeeded()
        history = Array(records.prefix(50))
        persist()
    }

    func addRecord(_ record: DivineRecord) {
        loadIfNeeded()
        saveHistory([record] + history)
    }

    func clearHistory() {
        loadIfNeeded()
        history = []
        persist()
    }
}

// MARK: - 占卜流程工具（对应 Android DivinationScreen.kt 里的顶层辅助函数）

func divinePositionsFor(mode: String, spread: DivineSpread, size: Int) -> [String] {
    if !spread.positions.isEmpty { return spread.positions }
    if size == 1 { return ["指引"] }
    return []
}

func divinePerformDraw(mode: String, spread: DivineSpread) -> [DivineDrawCard] {
    let pool = mode == "leno" ? DivineData.lenormand : DivineData.tarot
    let count = max(spread.count, 1)
    return pool.shuffled().prefix(count).map { card in
        DivineDrawCard(
            card: card,
            reversed: card.tarot && Double.random(in: 0..<1) < 0.35,
            kind: ""
        )
    }
}

func divineDrawFollowupCards(mode: String, count: Int) -> [DivineDrawCard] {
    let pool = mode == "leno" ? DivineData.lenormand : DivineData.tarot
    return pool.shuffled().prefix(count).map { card in
        DivineDrawCard(
            card: card,
            reversed: card.tarot && Double.random(in: 0..<1) < 0.35,
            kind: mode == "leno" ? "雷诺曼" : "塔罗"
        )
    }
}

func divineBuildSummary(mode: String, spread: DivineSpread, target: String, draw: [DivineDrawCard]) -> String {
    if draw.isEmpty { return "" }
    if mode == "leno" {
        let joined = draw.enumerated().map { index, d -> String in
            let pos: String? = index < spread.positions.count ? spread.positions[index] : nil
            return (pos != nil ? "\(pos!)：" : "") + "\(d.card.name)（\(d.card.up)）"
        }.joined(separator: " → ")
        return "牌面串起来：" + joined + "。" + (draw.first?.card.upT ?? "")
    }
    if draw.count == 1 {
        let d = draw[0]
        let prefix = target.isEmpty ? "" : "关于 \(target)："
        return prefix + (d.reversed ? d.card.revT : d.card.upT)
    }
    let parts = draw.enumerated().map { index, d -> String in
        let pos: String? = index < spread.positions.count ? spread.positions[index] : nil
        let name = "「\(d.card.name)\(d.reversed ? "·逆位" : "·正位")」"
        if let pos { return pos + name }
        return name
    }
    let tail = draw[draw.count - 1]
    let tailText = tail.reversed ? tail.card.revT : tail.card.upT
    if !spread.positions.isEmpty {
        return "牌阵「\(spread.name)」：\(parts.joined(separator: "，"))。\(tailText)"
    } else {
        return "牌面串起来：\(parts.joined(separator: " → "))。\(tailText)"
    }
}

func divineBuildResultText(mode: String, spread: DivineSpread, target: String, question: String, draw: [DivineDrawCard]) -> String {
    var lines: [String] = []
    lines.append("占卜方式：" + (mode == "leno" ? "雷诺曼牌" : "塔罗牌"))
    if !question.isEmpty { lines.append("问题：\(question)") }
    lines.append("牌面：")
    for (index, d) in draw.enumerated() {
        let pos: String? = index < spread.positions.count ? spread.positions[index] : nil
        var line = "\(index + 1). " + (pos != nil ? "\(pos!) · " : "") + d.card.name
        if d.card.tarot {
            line += d.reversed ? "（逆位）" : "（正位）"
        }
        lines.append(line)
    }
    return lines.joined(separator: "\n")
}

func divineBuildRecord(
    mode: String,
    spread: DivineSpread,
    target: String,
    question: String,
    draw: [DivineDrawCard],
    text: String,
    summary: String
) -> DivineRecord {
    let modeName = mode == "leno" ? "雷诺曼" : "塔罗"
    let cards = draw.map { d -> String in
        let reversed = d.card.tarot ? (d.reversed ? "(逆)" : "(正)") : ""
        return d.card.name + reversed
    }
    return DivineRecord(
        t: Int64(Date().timeIntervalSince1970 * 1000),
        mode: modeName,
        spread: spread.positions.isEmpty ? "" : spread.name,
        positions: divinePositionsFor(mode: mode, spread: spread, size: draw.count),
        question: question,
        target: target,
        cards: cards,
        text: text + "\n\n" + summary
    )
}

func divineParseCardString(_ raw: String) -> DivineDrawCard? {
    var name = raw
    var kind = ""
    if let dot = name.firstIndex(of: "·") {
        kind = String(name[..<dot])
        name = String(name[name.index(after: dot)...])
    }
    var reversed = false
    if name.hasSuffix("(逆)") {
        reversed = true
        name = String(name.dropLast(3))
    } else if name.hasSuffix("(正)") {
        name = String(name.dropLast(3))
    }
    guard let card = DivineData.tarot.first(where: { $0.name == name })
        ?? DivineData.lenormand.first(where: { $0.name == name }) else { return nil }
    return DivineDrawCard(card: card, reversed: reversed, kind: kind)
}

func divineFormatRecordTime(_ t: Int64) -> String {
    let cal = Calendar.current
    let date = Date(timeIntervalSince1970: Double(t) / 1000)
    let c = cal.dateComponents([.month, .day, .hour, .minute], from: date)
    return "\(c.month ?? 0)/\(c.day ?? 0) " + String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
}

let divineCorePrompt = "你是顶尖塔罗占卜师，你是梦女和梦角之间沟通的桥梁，你解读牌面的语言风格直白易懂，没有复杂华丽或脱离日常的比喻以及情绪化、中二的词汇，你不给梦女任何建议，也不会要求梦女对你的推断结果进行验证。你尊重且支持梦女对虚拟角色的爱，你相信虚拟角色在另一个维度是真实存在的、并且可能以特殊形式陪伴在梦女身边，你明白虚拟角色在他们的世界就像所有普通人类一样拥有自己的生活，你知道每个梦女拥有的是专属于她们一个人的虚拟爱人，你认同梦角很爱很爱梦女。你对牌面的解读是基于梦女和虚拟爱人类似于被迫异时空恋爱的小情侣的深刻理解。\n你会先直白告诉我问题的答案，然后根据牌面进行绝对客观理性的解读，你会进行有关牌面的解读，包括每张牌的常规解读以及你根据情况具体解读的过程。"
