import SwiftUI

// MARK: - 通用：自动换行的流式布局（对应 Android 的 FlowRow）

struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            maxX = max(maxX, x + size.width)
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        return CGSize(width: maxX, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: bounds.minX + x, y: bounds.minY + y),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
    }
}

struct SelectChip: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: selected ? .medium : .regular))
                .foregroundStyle(selected ? .white : theme.palette.muted)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(selected ? theme.palette.primary : theme.palette.bg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(selected ? theme.palette.primary : theme.palette.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 拍一拍（PatPickerDialog）

struct PatPickerSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss

    /// 群聊成员名字（单聊传空数组）
    let members: [String]
    let initialTarget: String?
    let onSend: (String, String?) -> Void

    @State private var custom = ""
    @State private var saveCustom = false
    @State private var cards: [String] = []
    @State private var target: String?

    private var query: String {
        custom.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchedCards: [String] {
        if query.isEmpty { return cards }
        return cards.enumerated().compactMap { index, card -> (String, Int, Int)? in
            let score = Self.searchScore(card: card, rawQuery: query)
            return score > 0 ? (card, score, index) : nil
        }
        .sorted { a, b in
            if a.1 != b.1 { return a.1 > b.1 }
            return a.2 < b.2
        }
        .map { $0.0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("选择拍一拍")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)

            if !members.isEmpty && initialTarget == nil {
                Spacer().frame(height: 9)
                Text("拍谁")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.palette.muted)
                    .padding(.bottom, 4)
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(members, id: \.self) { name in
                        SelectChip(title: name, selected: target == name) { target = name }
                    }
                }
            } else if let initialTarget, !initialTarget.isEmpty {
                Spacer().frame(height: 7)
                Text("拍一拍 \(initialTarget)")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(theme.palette.deep)
            }

            Spacer().frame(height: 10)
            HStack(spacing: 6) {
                TextField("搜索或自定义拍一拍内容", text: $custom)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.text)
                    .onChange(of: custom) { _, newValue in
                        if newValue.count > 40 { custom = String(newValue.prefix(40)) }
                    }
                if !custom.isEmpty {
                    Button {
                        custom = ""
                    } label: {
                        Text("✕")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            Spacer().frame(height: 8)
            Button {
                saveCustom.toggle()
            } label: {
                HStack(spacing: 7) {
                    ZStack {
                        Circle().fill(saveCustom ? theme.palette.primary : Color(hex: 0xE6E6E6))
                        if saveCustom {
                            Text("✓").font(.system(size: 10)).foregroundStyle(.white)
                        }
                    }
                    .frame(width: 17, height: 17)
                    Text("加入拍一拍字卡")
                        .font(.system(size: 11.5))
                        .foregroundStyle(theme.palette.muted)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer().frame(height: 8)
            Button {
                send(custom, fromCustom: true)
            } label: {
                Text("发送自定义")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? theme.palette.primary.opacity(0.45)
                            : theme.palette.primary,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .disabled(custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer().frame(height: 12)
            Text(sectionTitle)
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 5)

            if matchedCards.isEmpty {
                Text(query.isEmpty ? "还没有拍一拍字卡，可以在上面自定义添加" : "没有找到相似的拍一拍字卡，可以直接发送上面的自定义内容")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(matchedCards, id: \.self) { card in
                            Button {
                                send(card, fromCustom: false)
                            } label: {
                                highlightedText(card)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 200)
            }

            Spacer().frame(height: 10)
            Button {
                dismiss()
            } label: {
                Text("取消")
                    .font(.system(size: 12.5))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(Color(hex: 0xF2F2F2), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white.ignoresSafeArea())
        .presentationDetents([.fraction(0.85)])
        .presentationDragIndicator(.visible)
        .onAppear {
            cards = CardStore.shared.patCards()
            if target == nil {
                target = initialTarget ?? members.first
            }
        }
    }

    private var sectionTitle: String {
        if query.isEmpty { return "拍一拍字卡" }
        return matchedCards.isEmpty ? "相似字卡" : "相似字卡 · \(matchedCards.count)"
    }

    private func send(_ text: String, fromCustom: Bool) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return }
        if fromCustom && saveCustom {
            CardStore.shared.addPatCard(value)
            cards = CardStore.shared.patCards()
        }
        onSend(value, members.isEmpty ? nil : target)
        dismiss()
    }

    private func highlightedText(_ card: String) -> some View {
        let q = query
        if !q.isEmpty, let range = card.range(of: q, options: [.caseInsensitive]) {
            let before = String(card[..<range.lowerBound])
            let match = String(card[range])
            let after = String(card[range.upperBound...])
            return Text(before).foregroundStyle(theme.palette.text) +
                Text(match).foregroundStyle(theme.palette.primary).fontWeight(.semibold) +
                Text(after).foregroundStyle(theme.palette.text)
        }
        return Text(card).foregroundStyle(theme.palette.text)
    }

    /// 对应 Android patCardSearchScore。
    static func searchScore(card: String, rawQuery: String) -> Int {
        let q = rawQuery.lowercased().filter { !$0.isWhitespace }
        if q.isEmpty { return 0 }
        let c = card.lowercased()
        if c == q { return 2000 }
        if let direct = c.range(of: q) {
            return 1500 - c.distance(from: c.startIndex, to: direct.lowerBound)
        }
        if !c.isEmpty, let inQuery = q.range(of: c) {
            return 1200 - q.distance(from: q.startIndex, to: inQuery.lowerBound)
        }
        var queryIndex = q.startIndex
        var firstMatch = -1
        for (index, ch) in c.enumerated() {
            if queryIndex < q.endIndex && ch == q[queryIndex] {
                if firstMatch < 0 { firstMatch = index }
                queryIndex = q.index(after: queryIndex)
            }
        }
        if queryIndex == q.endIndex { return 900 - max(firstMatch, 0) }
        var counts: [Character: Int] = [:]
        for ch in c { counts[ch, default: 0] += 1 }
        var common = 0
        for ch in q {
            let left = counts[ch] ?? 0
            if left > 0 {
                common += 1
                counts[ch] = left - 1
            }
        }
        if common <= 0 { return 0 }
        if q.count > 1 && common * 2 < q.count { return 0 }
        return 50 + common * 200 / q.count
    }
}

// MARK: - 聊天统计（ChatStatsDialog）

struct ChatStatsSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss

    let contact: Contact
    /// 群成员（单聊传空数组）
    let members: [Contact]
    let messages: [Message]

    @State private var rankTab = 0

    private var isGroup: Bool { contact.isGroup && !members.isEmpty }

    var body: some View {
        let stats = Self.compute(messages: messages)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("聊天统计")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Spacer()
                    Button { dismiss() } label: {
                        Text("关闭")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                }
                Spacer().frame(height: 6)
                Text(isGroup ? "群聊 · \(contact.name) · \(members.count) 位成员" : "和 \(contact.name) 的聊天")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                Spacer().frame(height: 12)

                HStack(spacing: 8) {
                    StatBoxView(label: "总消息", value: "\(messages.count)")
                    StatBoxView(label: "我发送", value: "\(stats.mine)")
                }
                Spacer().frame(height: 8)
                HStack(spacing: 8) {
                    StatBoxView(label: isGroup ? "成员发送" : "TA 发送", value: "\(messages.count - stats.mine)")
                    StatBoxView(label: "总字数", value: "\(stats.chars)")
                }
                Spacer().frame(height: 8)
                HStack(spacing: 8) {
                    StatBoxView(label: "语音通话", value: "0")
                    StatBoxView(label: "视频通话", value: "0")
                }
                Spacer().frame(height: 8)
                HStack(spacing: 8) {
                    StatBoxView(label: "我的表情", value: "\(stats.myStickers)")
                    StatBoxView(label: isGroup ? "成员表情" : "TA 的表情", value: "\(stats.theirStickers)")
                }

                if isGroup && !stats.perMember.isEmpty {
                    Spacer().frame(height: 14)
                    Text("群成员发言")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Spacer().frame(height: 7)
                    VStack(spacing: 5) {
                        let maxCount = max(stats.perMember.map { $0.1 }.max() ?? 1, 1)
                        ForEach(Array(stats.perMember.enumerated()), id: \.offset) { _, entry in
                            let name = entry.0
                            let count = entry.1
                            HStack(spacing: 0) {
                                ContactAvatar(
                                    avatarText: members.first { $0.name == name }?.avatar ?? String(name.prefix(1)),
                                    size: 24,
                                    corner: 12,
                                    backgroundColor: theme.palette.primary,
                                    fontSize: 10
                                )
                                Spacer().frame(width: 7)
                                Text(name)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(theme.palette.text)
                                    .lineLimit(1)
                                    .frame(width: 64, alignment: .leading)
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(theme.palette.line)
                                        Capsule().fill(theme.palette.primary)
                                            .frame(width: geo.size.width * CGFloat(count) / CGFloat(maxCount))
                                    }
                                }
                                .frame(height: 6)
                                Spacer().frame(width: 7)
                                Text("\(count)")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(theme.palette.muted)
                            }
                        }
                    }
                }

                Spacer().frame(height: 14)
                Text("最常出现")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer().frame(height: 7)
                HStack(spacing: 4) {
                    StatsTabButton(title: "聊天内容", selected: rankTab == 0) { rankTab = 0 }
                    StatsTabButton(title: "字卡", selected: rankTab == 1) { rankTab = 1 }
                }
                .padding(3)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                let entries = rankTab == 0 ? stats.topTexts : stats.topCards
                if entries.isEmpty {
                    Text(rankTab == 0 ? "暂无聊天内容统计" : "暂无字卡使用统计")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                } else {
                    Spacer().frame(height: 5)
                    ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                        HStack(spacing: 0) {
                            Text("\(index + 1)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(theme.palette.primary)
                                .frame(width: 20, alignment: .leading)
                            Text(entry.0)
                                .font(.system(size: 12))
                                .foregroundStyle(theme.palette.text)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text("\(entry.1) 次")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(theme.palette.primary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                Spacer().frame(height: 10)
                Text("第一条：\(messages.first?.time ?? "—")    最后一条：\(messages.last?.time ?? "—")")
                    .font(.system(size: 10.5))
                    .foregroundStyle(theme.palette.muted)
            }
            .padding(18)
        }
        .background(Color.white.ignoresSafeArea())
        .presentationDetents([.fraction(0.85)])
        .presentationDragIndicator(.visible)
    }

    struct Computed {
        var mine: Int
        var chars: Int
        var myStickers: Int
        var theirStickers: Int
        var topTexts: [(String, Int)]
        var topCards: [(String, Int)]
        var perMember: [(String, Int)]
    }

    static func isPlainChatText(_ message: Message) -> Bool {
        if message.withdrawn || message.sticker { return false }
        let value = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return false }
        if value.hasPrefix("sys:") || value.hasPrefix("sysg:") || value.hasPrefix("pat:") || value.hasPrefix("interact|") { return false }
        if value.hasPrefix("ask|") { return false }
        if value.hasPrefix("tginvite|") || value.hasPrefix("img:") || value.hasPrefix("audio:") || value.hasPrefix("hb|") ||
            value.hasPrefix("mood:") || value.hasPrefix("wcemoji:") {
            return false
        }
        if value.hasPrefix("红包超过") || value.contains("已自动退回") { return false }
        return true
    }

    static func isStickerMessage(_ message: Message) -> Bool {
        message.sticker || message.text.hasPrefix("mood:") || message.text.hasPrefix("wcemoji:")
    }

    static func matchedCardNames(_ message: Message, cardNames: Set<String>) -> [String] {
        let value = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cardNames.contains(value) { return [value] }
        return value
            .components(separatedBy: CharacterSet(charactersIn: " \n\t"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && cardNames.contains($0) }
    }

    static func compute(messages: [Message]) -> Computed {
        let mine = messages.filter { $0.fromMe }.count
        let chatMessages = messages.filter { isPlainChatText($0) }
        let chars = chatMessages.reduce(0) { $0 + $1.text.trimmingCharacters(in: .whitespacesAndNewlines).count }
        let myStickers = messages.filter { $0.fromMe && isStickerMessage($0) }.count
        let theirStickers = messages.filter { !$0.fromMe && isStickerMessage($0) }.count

        let cardNames: Set<String> = Set(
            CardStore.shared.load()
                .filter { category in
                    category.type != "topBar" &&
                        category.name != "拍一拍" &&
                        !(category.type == "general" && category.name == "数字")
                }
                .flatMap { $0.items.map { $0.name } }
                .filter { !$0.isEmpty }
        )

        var textCounts: [String: Int] = [:]
        for message in chatMessages where matchedCardNames(message, cardNames: cardNames).isEmpty {
            let key = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
            textCounts[key, default: 0] += 1
        }
        let topTexts = textCounts.sorted { $0.value > $1.value }.prefix(5).map { ($0.key, $0.value) }

        var cardCounts: [String: Int] = [:]
        for message in messages where isPlainChatText(message) {
            for name in matchedCardNames(message, cardNames: cardNames) {
                cardCounts[name, default: 0] += 1
            }
        }
        let topCards = cardCounts.sorted { $0.value > $1.value }.prefix(5).map { ($0.key, $0.value) }

        var senderCounts: [String: Int] = [:]
        for message in messages where !message.fromMe && !message.senderName.isEmpty {
            senderCounts[message.senderName, default: 0] += 1
        }
        let perMember = senderCounts.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }

        return Computed(
            mine: mine,
            chars: chars,
            myStickers: myStickers,
            theirStickers: theirStickers,
            topTexts: Array(topTexts),
            topCards: Array(topCards),
            perMember: perMember
        )
    }
}

private struct StatBoxView: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(theme.palette.text)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct StatsTabButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? theme.palette.deep : theme.palette.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(selected ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 决策（ChatDecisionDialog）

struct DecisionRecord: Codable, Equatable {
    var question: String
    var answer: String
    var time: String
}

struct DecisionSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss

    /// 群聊成员名字（单聊传空数组）
    let members: [String]
    let onSend: (String) -> Void
    let onSendIncoming: (String, String?) -> Void

    @State private var tab = 0
    @State private var question = ""
    @State private var customQuestion = ""
    @State private var optionsText = ""
    @State private var thinkTime = 5
    @State private var thinking = false
    @State private var result = ""
    @State private var decider: Set<String> = []
    @State private var history: [DecisionRecord] = []
    @State private var historyLoaded = false

    private let tabs = ["是 / 否", "自定义", "历史"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(members.isEmpty ? "让 TA 帮你决定" : "让谁帮你决定")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Spacer()
                    Button { dismiss() } label: {
                        Text("关闭")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                }
                Spacer().frame(height: 10)
                HStack(spacing: 6) {
                    ForEach(tabs.indices, id: \.self) { index in
                        Button {
                            tab = index
                        } label: {
                            Text(tabs[index])
                                .font(.system(size: 12))
                                .foregroundStyle(tab == index ? .white : theme.palette.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(tab == index ? theme.palette.primary : theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if !members.isEmpty {
                    Spacer().frame(height: 9)
                    Text("谁来回答（可多选）")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                        .padding(.bottom, 4)
                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(members, id: \.self) { name in
                            SelectChip(title: name, selected: decider.contains(name)) {
                                if decider.contains(name) {
                                    decider.remove(name)
                                } else {
                                    decider.insert(name)
                                }
                            }
                        }
                    }
                }

                Spacer().frame(height: 10)
                if tab == 0 {
                    Text("输入你的纠结")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                    Spacer().frame(height: 4)
                    DecisionInput(value: $question, placeholder: "例如：我今晚该吃火锅吗？", minHeight: 80)
                        .onChange(of: question) { _, newValue in
                            if newValue.count > 100 { question = String(newValue.prefix(100)) }
                        }
                } else if tab == 1 {
                    Text("输入你的纠结")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                    Spacer().frame(height: 4)
                    DecisionInput(value: $customQuestion, placeholder: "例如：今晚吃什么？", minHeight: 60)
                        .onChange(of: customQuestion) { _, newValue in
                            if newValue.count > 100 { customQuestion = String(newValue.prefix(100)) }
                        }
                    Spacer().frame(height: 8)
                    Text("选项（每行一个）")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                    Spacer().frame(height: 4)
                    DecisionInput(value: $optionsText, placeholder: "火锅\n烧烤\n寿司", minHeight: 120)
                        .onChange(of: optionsText) { _, newValue in
                            if newValue.count > 400 { optionsText = String(newValue.prefix(400)) }
                        }
                } else {
                    if history.isEmpty {
                        Text("暂无决策记录")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    } else {
                        ScrollView {
                            VStack(spacing: 6) {
                                ForEach(Array(history.enumerated()), id: \.offset) { _, item in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.question)
                                            .font(.system(size: 12))
                                            .foregroundStyle(theme.palette.text)
                                        Text("答案：\(item.answer) · \(item.time)")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(theme.palette.primary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                        }
                        .frame(maxHeight: 300)
                    }
                }

                if tab != 2 {
                    Spacer().frame(height: 8)
                    Text("思考时间")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                    Spacer().frame(height: 4)
                    HStack(spacing: 6) {
                        ForEach([3, 5, 10], id: \.self) { seconds in
                            let active = thinkTime == seconds
                            Button {
                                thinkTime = seconds
                            } label: {
                                Text("\(seconds)秒")
                                    .font(.system(size: 11))
                                    .foregroundStyle(active ? theme.palette.primary : theme.palette.muted)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(active ? theme.palette.soft : theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(active ? theme.palette.primary : theme.palette.line, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if !result.isEmpty {
                        Spacer().frame(height: 10)
                        Text(result)
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(theme.palette.deep)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    Spacer().frame(height: 10)
                    Button {
                        startDecision()
                    } label: {
                        Text(thinking ? "让我想想..." : "让他决定")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(thinking ? theme.palette.purpleMuted : theme.palette.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(thinking)
                }
            }
            .padding(16)
        }
        .background(Color.white.ignoresSafeArea())
        .presentationDetents([.fraction(0.8)])
        .presentationDragIndicator(.visible)
        .onAppear {
            if !historyLoaded {
                historyLoaded = true
                history = LocalJSON.load("decisions.json", as: [DecisionRecord].self) ?? []
                if let first = members.first {
                    decider = [first]
                }
            }
        }
    }

    private func startDecision() {
        let q: String
        let options: [String]
        if tab == 0 {
            q = question.trimmingCharacters(in: .whitespacesAndNewlines)
            options = ["是", "否", "也许吧"]
            if q.isEmpty { return }
        } else {
            q = customQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
            options = optionsText
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if q.isEmpty || options.isEmpty { return }
        }
        if thinking { return }
        thinking = true
        result = ""
        Task {
            try? await Task.sleep(nanoseconds: UInt64(thinkTime) * 1_000_000_000)
            guard let answer = options.randomElement() else {
                thinking = false
                return
            }
            if !members.isEmpty {
                var targets = Array(decider)
                if targets.isEmpty, let first = members.first { targets = [first] }
                let targetNames = targets
                let joined = targetNames.joined(separator: "、")
                onSend("让 \(joined) 帮我决定一下：\(q)")
                var answers: [(String, String)] = []
                for name in targetNames {
                    answers.append((name, options.randomElement() ?? answer))
                }
                result = answers.map { "\($0.0)：\($0.1)" }.joined(separator: "\n")
                for (name, value) in answers {
                    onSendIncoming("答案是：\(value)", name)
                }
            } else {
                onSend("帮我决定一下：\(q)")
                onSendIncoming("TA的答案是：\(answer)", nil)
            }
            result = members.isEmpty ? answer : result
            let now = ChatStore.nowTime()
            history = Array(([DecisionRecord(question: q, answer: answer, time: now)] + history).prefix(50))
            LocalJSON.save(history, to: "decisions.json")
            thinking = false
        }
    }
}

private struct DecisionInput: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var value: String
    let placeholder: String
    let minHeight: CGFloat

    var body: some View {
        TextField(placeholder, text: $value, axis: .vertical)
            .font(.system(size: 13))
            .foregroundStyle(theme.palette.text)
            .lineLimit(nil)
            .padding(9)
            .frame(minHeight: minHeight, alignment: .topLeading)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

// MARK: - 提问（ChatAskDialog + AskQuestionMessageCard）

struct AskAnswer: Equatable {
    var name: String
    var text: String
}

func formatAskDuration(_ seconds: Int) -> String {
    let s = max(seconds, 0)
    if s <= 0 { return "不限" }
    if s >= 60 && s % 60 == 0 { return "\(s / 60)分钟" }
    if s > 60 { return "\(s / 60)分\(s % 60)秒" }
    return "\(s)秒"
}

func parseAskAnswers(_ raw: String) -> [AskAnswer] {
    if raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return [] }
    guard let data = raw.data(using: .utf8),
          let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
    return array.compactMap { item in
        let text = ((item["text"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        return AskAnswer(name: ((item["name"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines), text: text)
    }
}

struct AskQuestionSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss

    let contact: Contact
    /// 群成员名字（单聊传空数组）
    let members: [String]
    let onSend: (String, Int, Int, [String]) -> Void

    @State private var question = ""
    @State private var duration = 15
    @State private var maxCards = 2
    @State private var selectedMembers: Set<String> = []

    private let durationOptions: [(Int, String)] = [
        (5, "5秒"), (15, "15秒"), (30, "30秒"), (60, "1分钟"), (180, "3分钟"),
        (300, "5分钟"), (600, "10分钟"), (1800, "30分钟"), (0, "不限")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("向 \(contact.name) 提问")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                Spacer().frame(height: 3)
                Text("联系人会在设定时间后用字卡回复你")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                Spacer().frame(height: 12)

                TextField("写下你想问的问题…", text: $question, axis: .vertical)
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.text)
                    .lineLimit(nil)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(minHeight: 90, alignment: .topLeading)
                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 1)
                    )
                    .onChange(of: question) { _, newValue in
                        if newValue.count > 200 { question = String(newValue.prefix(200)) }
                    }

                Spacer().frame(height: 12)
                sectionLabel("回复时长")
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(Array(durationOptions.enumerated()), id: \.offset) { _, option in
                        SelectChip(title: option.1, selected: duration == option.0) { duration = option.0 }
                    }
                }

                Spacer().frame(height: 10)
                sectionLabel("最多选用字卡数")
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(1...5, id: \.self) { n in
                        SelectChip(title: "\(n)张", selected: maxCards == n) { maxCards = n }
                    }
                }

                if contact.isGroup && !members.isEmpty {
                    Spacer().frame(height: 10)
                    sectionLabel("指定回答成员")
                    Text("可选择一位或多位群成员回答；不选时随机选取群成员回答")
                        .font(.system(size: 9.5))
                        .foregroundStyle(theme.palette.muted)
                        .padding(.top, 2)
                    Spacer().frame(height: 6)
                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        SelectChip(title: "随机", selected: selectedMembers.isEmpty) {
                            selectedMembers = []
                        }
                        ForEach(uniqueMembers, id: \.self) { name in
                            SelectChip(title: name, selected: selectedMembers.contains(name)) {
                                if selectedMembers.contains(name) {
                                    selectedMembers.remove(name)
                                } else {
                                    selectedMembers.insert(name)
                                }
                            }
                        }
                    }
                }

                Spacer().frame(height: 16)
                HStack(spacing: 10) {
                    Button { dismiss() } label: {
                        Text("取消")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(theme.palette.muted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    let canSend = !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    Button {
                        onSend(
                            question.trimmingCharacters(in: .whitespacesAndNewlines),
                            duration,
                            maxCards,
                            Array(selectedMembers)
                        )
                        dismiss()
                    } label: {
                        Text("发出提问")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(canSend ? theme.palette.primary : theme.palette.primary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                }
            }
            .padding(18)
        }
        .background(Color.white.ignoresSafeArea())
        .presentationDetents([.fraction(0.85)])
        .presentationDragIndicator(.visible)
    }

    private var uniqueMembers: [String] {
        var seen = Set<String>()
        return members.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(theme.palette.deep)
            .padding(.bottom, 6)
    }
}

/// 聊天里的「提问」卡片（对应 Android AskQuestionMessageCard）。
struct AskQuestionCardView: View {
    @EnvironmentObject private var theme: ThemeStore

    let contactName: String
    let question: String
    let replySeconds: Int
    let maxCards: Int
    let answers: [AskAnswer]
    let sentAt: Int64

    @State private var timedOut = false

    private var deadline: Int64 {
        replySeconds > 0 && sentAt > 0 ? sentAt + Int64(replySeconds) * 1000 + 1000 : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                MaterialIcon(name: "ic_help_outline", size: 14)
                    .foregroundStyle(theme.palette.deep)
                Text("提问")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(theme.palette.deep)
                Text("向 \(contactName)")
                    .font(.system(size: 9.5))
                    .foregroundStyle(theme.palette.muted)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("回复 \(formatAskDuration(replySeconds))")
                    .font(.system(size: 9))
                    .foregroundStyle(theme.palette.muted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(theme.palette.soft.opacity(0.58))

            VStack(alignment: .leading, spacing: 0) {
                Text(question)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.palette.text)
                    .lineSpacing(4)
                Spacer().frame(height: 6)
                Text("最多使用 \(max(maxCards, 1)) 张字卡回复")
                    .font(.system(size: 9.5))
                    .foregroundStyle(theme.palette.muted)
                if answers.isEmpty {
                    Spacer().frame(height: 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("回答")
                            .font(.system(size: 9))
                            .foregroundStyle(theme.palette.muted)
                        Text(timedOut ? "\(contactName.isEmpty ? "联系人" : contactName)没有回答" : "等待 \(contactName.isEmpty ? "TA" : contactName) 用字卡回答…")
                            .font(.system(size: 12.5, weight: timedOut ? .medium : .regular))
                            .foregroundStyle(timedOut ? Color(hex: 0x8A8A99) : theme.palette.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(theme.palette.soft.opacity(0.40), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                } else {
                    ForEach(Array(answers.enumerated()), id: \.offset) { _, answer in
                        Spacer().frame(height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                if !answer.name.isEmpty {
                                    Text(answer.name)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(theme.palette.deep)
                                }
                                Text("回答")
                                    .font(.system(size: 9))
                                    .foregroundStyle(theme.palette.muted)
                            }
                            Text(answer.text)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(theme.palette.text)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(theme.palette.soft.opacity(0.45), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(theme.palette.primary.opacity(0.26), lineWidth: 1)
        )
        .task(id: deadline) {
            guard deadline > 0 else { return }
            let now = ChatStore.nowMs()
            if now >= deadline {
                timedOut = true
                return
            }
            let remain = deadline - now
            try? await Task.sleep(nanoseconds: UInt64(remain) * 1_000_000)
            timedOut = true
        }
    }
}

// MARK: - 底部 ＋ 工具栏（两页可左右滑动，移植自 Android ChatToolbar）

struct ChatToolItem: Identifiable {
    let label: String
    let icon: String
    var id: String { label }
}

struct ChatToolbarView: View {
    @EnvironmentObject private var theme: ThemeStore
    let onAction: (String) -> Void

    @State private var page = 0

    static let page1: [ChatToolItem] = [
        ChatToolItem(label: "表情包", icon: "ic_mood"),
        ChatToolItem(label: "相册", icon: "ic_photo_library"),
        ChatToolItem(label: "通话", icon: "ic_call"),
        ChatToolItem(label: "拍一拍", icon: "ic_touch_app"),
        ChatToolItem(label: "决策", icon: "ic_casino"),
        ChatToolItem(label: "一起", icon: "ic_favorite_border"),
        ChatToolItem(label: "占卜", icon: "ic_auto_awesome"),
        ChatToolItem(label: "提问", icon: "ic_help_outline")
    ]

    static let page2: [ChatToolItem] = [
        ChatToolItem(label: "红包", icon: "ic_card_giftcard"),
        ChatToolItem(label: "信件", icon: "ic_mail_outline"),
        ChatToolItem(label: "解读", icon: "ic_menu_book"),
        ChatToolItem(label: "统计", icon: "ic_bar_chart"),
        ChatToolItem(label: "导出记录", icon: "ic_file_upload"),
        ChatToolItem(label: "导入记录", icon: "ic_file_download")
    ]

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                grid(Self.page1).tag(0)
                grid(Self.page2).tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 224)

            HStack(spacing: 2) {
                ForEach(0..<2, id: \.self) { index in
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { page = index }
                    } label: {
                        Capsule()
                            .fill(index == page ? theme.palette.primary : Color.black.opacity(0.18))
                            .frame(width: index == page ? 14 : 5, height: 5)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .frame(maxWidth: .infinity)
        .frame(height: 280)
        .background(Color(hex: 0xF7F7F7))
    }

    private func grid(_ items: [ChatToolItem]) -> some View {
        let rows: [[ChatToolItem]] = stride(from: 0, to: items.count, by: 4).map { start in
            Array(items[start..<min(start + 4, items.count)])
        }
        return VStack(spacing: 10) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: 10) {
                    ForEach(rows[rowIndex]) { item in
                        Button {
                            onAction(item.label)
                        } label: {
                            VStack(spacing: 5) {
                                MaterialIcon(name: item.icon, size: 24)
                                    .foregroundStyle(Color(hex: 0x4C4658))
                                    .frame(width: 48, height: 48)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                Text(item.label)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color(hex: 0x888888))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if rows[rowIndex].count < 4 {
                        ForEach(0..<(4 - rows[rowIndex].count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
    }
}