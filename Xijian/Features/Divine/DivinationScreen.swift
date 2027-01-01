import SwiftUI
import UIKit
import PhotosUI

// MARK: - 占卜模块（移植自 Android ui/screens/DivinationScreen.kt）
// AI 解牌 / 占卜聊天 / AI 追问按约定在阶段 4 开放，当前以 toast 提示；其余（抽牌、牌阵、每日运势、历史、追问自己解读、自定义牌面、课程）完整可用。

enum DivineRoute: Equatable {
    case home, draw, daily, history, detail(Int64), followup(Int64), deck, course
}

struct DivineFollowupItem: Equatable {
    var q: String
    var cards: [DivineDrawCard] = []
    var text: String = ""
    var mode: String = "ai"
}

struct DivineCardDetailSelection: Equatable {
    let draw: DivineDrawCard
    let position: String
}

struct DivinationScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = DivineStore.shared

    let contacts: [Contact]
    let onBack: () -> Void

    @State private var route: DivineRoute = .home
    @State private var loaded = false
    @State private var appliedDemo = false
    @State private var toastText: String?

    // 抽牌状态
    @State private var mode = "tarot"
    @State private var spreadId = "c3"
    @State private var target = ""
    @State private var question = ""
    @State private var drawCards: [DivineDrawCard] = []
    @State private var resultSummary = ""
    @State private var resultText = ""
    @State private var selfPanel = false
    @State private var selfText = ""
    @State private var currentRecordT: Int64 = 0
    @State private var followupPanel = false
    @State private var followup = ""
    @State private var followupMode = "none"
    @State private var followupCount = 3
    @State private var followupAnswerMode = "ai"
    @State private var followupSelfIndex: Int?
    @State private var followupSelfText = ""
    @State private var followups: [DivineFollowupItem] = []
    @State private var drawing = false
    @State private var deck: [DivineDrawCard] = []
    @State private var customInterpretPrompt = ""
    @State private var showPromptDialog = false
    @State private var cardDetail: DivineCardDetailSelection?

    private var spread: DivineSpread {
        let list = DivineData.spreadsFor(mode)
        return list.first { $0.id == spreadId } ?? list[0]
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                Group {
                    switch route {
                    case .home:
                        DivineHomePage(
                            onDraw: { route = .draw },
                            onDaily: { route = .daily },
                            onChat: { showToast("占卜聊天将在阶段 4 开放") },
                            onHistory: { route = .history },
                            onDecks: { route = .deck },
                            onCourse: { route = .course },
                            onEditInstruction: { showPromptDialog = true }
                        )
                    case .draw:
                        DivineDrawPage(
                            contacts: contacts,
                            mode: mode,
                            onModeChange: { newMode in
                                if newMode != mode {
                                    mode = newMode
                                    spreadId = newMode == "leno" ? "l3" : "c3"
                                    drawing = false
                                    deck = []
                                    drawCards = []
                                    resultSummary = ""
                                    resultText = ""
                                    currentRecordT = 0
                                    resetResultExtras()
                                }
                            },
                            spread: spread,
                            onSpreadChange: { spreadId = $0 },
                            target: $target,
                            question: $question,
                            drawCards: drawCards,
                            drawing: drawing,
                            deck: deck,
                            onPickCard: { pickDrawCard(index: $0) },
                            onCancelDraw: { cancelDraw() },
                            summary: resultSummary,
                            text: resultText,
                            selfPanel: $selfPanel,
                            selfText: $selfText,
                            onToggleSelf: { selfPanel.toggle() },
                            onStart: { startDraw(quick: false) },
                            onQuick: { startDraw(quick: true) },
                            onHistory: { route = .history },
                            onCopy: {
                                UIPasteboard.general.string = resultText
                                showToast("已复制")
                            },
                            onCardClick: { draw, pos in
                                cardDetail = DivineCardDetailSelection(draw: draw, position: pos)
                            },
                            onSaveSelf: { saveSelfInterpret() },
                            onAiInterpret: { showToast("AI 解读将在阶段 4 开放") },
                            followupOpen: $followupPanel,
                            followup: $followup,
                            followupMode: $followupMode,
                            followupCount: $followupCount,
                            followupAnswerMode: $followupAnswerMode,
                            followupSelfIndex: $followupSelfIndex,
                            followupSelfText: $followupSelfText,
                            followups: followups,
                            onSendFollowup: { sendFollowup() },
                            onSaveFollowupSelf: { saveFollowupSelf() },
                            onCancelFollowupSelf: { cancelFollowupSelf() }
                        )
                    case .daily:
                        DivineDailyPage(onToast: { showToast($0) })
                    case .history:
                        DivineHistoryPage(
                            records: store.history,
                            onOpen: { record in route = .detail(record.t) },
                            onDeleteSelected: { ids in
                                store.saveHistory(store.history.filter { !ids.contains($0.t) })
                            },
                            onClear: {
                                store.clearHistory()
                            }
                        )
                    case .detail(let t):
                        DivineDetailPage(
                            record: store.history.first { $0.t == t },
                            onBack: { route = .history },
                            onFollowup: { route = .followup(t) },
                            onCardClick: { draw, pos in
                                cardDetail = DivineCardDetailSelection(draw: draw, position: pos)
                            },
                            onDelete: {
                                store.saveHistory(store.history.filter { $0.t != t })
                                route = .history
                            }
                        )
                    case .followup(let t):
                        DivineHistoryFollowupPage(
                            record: store.history.first { $0.t == t },
                            onBack: { route = .detail(t) },
                            onCardClick: { draw, pos in
                                cardDetail = DivineCardDetailSelection(draw: draw, position: pos)
                            },
                            onSaveAsk: { ask in
                                var records = store.history
                                guard let index = records.firstIndex(where: { $0.t == t }) else { return }
                                records[index].asks.append(ask)
                                store.saveHistory(records)
                            },
                            onToast: { showToast($0) }
                        )
                    case .deck:
                        DivineDeckScreen()
                    case .course:
                        DivineCoursePage()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if let cardDetail {
                CardDialogContainer(onDismiss: { self.cardDetail = nil }) {
                    DivineCardDetailCard(draw: cardDetail.draw, position: cardDetail.position, onDismiss: { self.cardDetail = nil })
                }
                .zIndex(4)
            }

            if showPromptDialog {
                CardDialogContainer(maxHeight: 660, onDismiss: { showPromptDialog = false }) {
                    DivineInterpretInstructionCard(
                        initial: customInterpretPrompt,
                        defaultPrompt: divineCorePrompt,
                        onDismiss: { showPromptDialog = false },
                        onSave: { value in
                            store.saveInterpretInstruction(value)
                            customInterpretPrompt = store.interpretInstruction
                            showPromptDialog = false
                            showToast(customInterpretPrompt.isEmpty ? "已恢复默认解牌指令" : "已保存解牌指令")
                        }
                    )
                }
                .zIndex(5)
            }

            if let toastText {
                VStack {
                    Spacer()
                    Text(toastText)
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.72), in: Capsule())
                        .padding(.bottom, 60)
                }
                .zIndex(6)
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
                customInterpretPrompt = store.interpretInstruction
            }
            if !appliedDemo {
                appliedDemo = true
                applyDemoMode()
            }
        }
    }

    private var topBar: some View {
        ZStack {
            HStack {
                Button(action: goHome) {
                    MaterialIcon(name: "ic_chevron_left", size: 24)
                        .foregroundStyle(theme.palette.deep)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
            }
            Text("占卜")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .padding(.horizontal, 4)
        .frame(height: 52)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    // MARK: - 流程

    private func goHome() {
        switch route {
        case .home:
            onBack()
        case .history:
            route = .home
        case .detail:
            route = .history
        case .followup(let t):
            route = .detail(t)
        default:
            route = .home
        }
    }

    private func resetResultExtras() {
        selfPanel = false
        selfText = ""
        followupPanel = false
        followup = ""
        followupMode = "none"
        followupCount = 1
        followupAnswerMode = "ai"
        followupSelfIndex = nil
        followupSelfText = ""
        followups = []
    }

    private func updateHistoryRecord(_ t: Int64, _ transform: (DivineRecord) -> DivineRecord) {
        guard t != 0 else { return }
        var records = store.history
        guard let index = records.firstIndex(where: { $0.t == t }) else { return }
        records[index] = transform(records[index])
        store.saveHistory(records)
    }

    private func appendAskToRecord(_ t: Int64, q: String, text: String) {
        let ask = DivineAsk(
            t: Int64(Date().timeIntervalSince1970 * 1000),
            q: q,
            mode: "追问",
            text: text,
            textHistory: [text]
        )
        updateHistoryRecord(t) { record in
            var copy = record
            copy.asks.append(ask)
            return copy
        }
    }

    private func finishDraw(_ cards: [DivineDrawCard]) {
        drawCards = cards
        drawing = false
        deck = []
        let sp = spread
        resultSummary = divineBuildSummary(mode: mode, spread: sp, target: target, draw: cards)
        resultText = divineBuildResultText(mode: mode, spread: sp, target: target, question: question, draw: cards)
        let record = divineBuildRecord(
            mode: mode,
            spread: sp,
            target: target,
            question: question,
            draw: cards,
            text: resultText,
            summary: resultSummary
        )
        store.addRecord(record)
        currentRecordT = record.t
        resetResultExtras()
    }

    private func beginInteractiveDraw() {
        let pool = mode == "leno" ? DivineData.lenormand : DivineData.tarot
        let kind = mode == "leno" ? "雷诺曼" : "塔罗"
        deck = pool.shuffled().map { card in
            DivineDrawCard(
                card: card,
                reversed: card.tarot && Double.random(in: 0..<1) < 0.35,
                kind: kind
            )
        }
        drawCards = []
        resultSummary = ""
        resultText = ""
        currentRecordT = 0
        resetResultExtras()
        drawing = true
    }

    private func pickDrawCard(index: Int) {
        guard drawing, deck.indices.contains(index) else { return }
        let picked = deck[index]
        deck.remove(at: index)
        let newCards = drawCards + [picked]
        drawCards = newCards
        if newCards.count >= spread.count {
            finishDraw(newCards)
        }
    }

    private func cancelDraw() {
        drawing = false
        deck = []
        drawCards = []
        resultSummary = ""
        resultText = ""
        currentRecordT = 0
    }

    private func startDraw(quick: Bool) {
        if quick {
            question = ""
            finishDraw(divinePerformDraw(mode: mode, spread: spread))
        } else {
            beginInteractiveDraw()
        }
    }

    private func saveSelfInterpret() {
        let text = selfText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !drawCards.isEmpty && !text.isEmpty {
            updateHistoryRecord(currentRecordT) { record in
                var copy = record
                copy.selfInterp = text
                return copy
            }
        }
        selfPanel = false
        showToast("已保存解读")
    }

    private func sendFollowup() {
        let q = followup.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, followupSelfIndex == nil, !drawCards.isEmpty else { return }
        if followupAnswerMode != "self" {
            showToast("AI 追问将在阶段 4 开放，可先改用「自己解读」")
            return
        }
        let newCards = followupMode == "draw" ? divineDrawFollowupCards(mode: mode, count: followupCount) : []
        followup = ""
        followups.append(DivineFollowupItem(q: q, cards: newCards, text: "", mode: "self"))
        followupSelfIndex = followups.count - 1
        followupSelfText = ""
    }

    private func saveFollowupSelf() {
        guard let index = followupSelfIndex, followups.indices.contains(index) else { return }
        let text = followupSelfText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let item = followups[index]
        followups[index].text = text
        appendAskToRecord(currentRecordT, q: item.q, text: text)
        followupSelfIndex = nil
        followupSelfText = ""
    }

    private func cancelFollowupSelf() {
        guard let index = followupSelfIndex else { return }
        if followups.indices.contains(index) {
            followups.remove(at: index)
        }
        followupSelfIndex = nil
        followupSelfText = ""
    }

    private func showToast(_ text: String) {
        toastText = text
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if toastText == text { toastText = nil }
        }
    }

    private func applyDemoMode() {
        switch AppEnvironment.demoMode {
        case "divine-draw":
            route = .draw
        case "divine-shuffle":
            route = .draw
            beginInteractiveDraw()
        case "divine-result":
            route = .draw
            mode = "tarot"
            spreadId = "c3"
            target = "小汐"
            question = "TA 现在对我是什么感觉？"
            finishDraw(divinePerformDraw(mode: mode, spread: spread))
        case "divine-cross":
            route = .draw
            mode = "tarot"
            spreadId = "cross5"
            target = "阿澈"
            question = "最近我们的相处有什么要注意的？"
            finishDraw(divinePerformDraw(mode: mode, spread: spread))
        case "divine-daily":
            route = .daily
        case "divine-history":
            route = .history
        case "divine-detail":
            if let first = store.history.first { route = .detail(first.t) } else { route = .history }
        case "divine-followup":
            if let first = store.history.first { route = .followup(first.t) } else { route = .history }
        case "divine-deck":
            route = .deck
        case "divine-course":
            route = .course
        default:
            break
        }
    }
}

// MARK: - 首页

private struct DivineHomePage: View {
    @EnvironmentObject private var theme: ThemeStore
    let onDraw: () -> Void
    let onDaily: () -> Void
    let onChat: () -> Void
    let onHistory: () -> Void
    let onDecks: () -> Void
    let onCourse: () -> Void
    let onEditInstruction: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                banner
                Spacer().frame(height: 16)
                HStack(spacing: 12) {
                    DivineHomeEntryCard(icon: "ic_auto_awesome", name: "抽牌占卜", desc: "塔罗 · 雷诺曼", onClick: onDraw)
                    DivineHomeEntryCard(icon: "ic_light_mode", name: "每日运势", desc: "今日一张指引", onClick: onDaily)
                }
                Spacer().frame(height: 12)
                HStack(spacing: 12) {
                    DivineHomeEntryCard(icon: "ic_chat_bubble_outline", name: "占卜聊天", desc: "抽张牌说说话", onClick: onChat)
                    DivineHomeEntryCard(icon: "ic_history", name: "历史记录", desc: "回看抽过的牌", onClick: onHistory)
                }
                Spacer().frame(height: 12)
                Button(action: onCourse) {
                    HStack(spacing: 0) {
                        MaterialIcon(name: "ic_menu_book", size: 24)
                            .foregroundStyle(theme.palette.primary)
                        Spacer().frame(width: 12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("课程与书籍")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(theme.palette.text)
                            Text("塔罗 / 雷诺曼入门课堂与推荐书目")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        MaterialIcon(name: "ic_chevron_right", size: 18)
                            .foregroundStyle(theme.palette.muted)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 14)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(theme.palette.primary.opacity(0.16), lineWidth: 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                Spacer().frame(height: 18)
                Text("本占卜仅供学习、交流与娱乐参考。")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted.opacity(0.7))
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
        }
        .scrollIndicators(.hidden)
    }

    private var banner: some View {
        ZStack {
            VStack(spacing: 0) {
                Text("✦")
                    .font(.system(size: 30))
                    .foregroundStyle(theme.palette.primary)
                Spacer().frame(height: 8)
                Text("今日，想问点什么？")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(theme.palette.text)
                Spacer().frame(height: 5)
                Text("心里没说出口的，让牌来答")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .background(
                LinearGradient(
                    colors: [theme.palette.primary.opacity(0.14), theme.palette.primary.opacity(0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(theme.palette.primary.opacity(0.18), lineWidth: 1)
            )

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    DivineActionPill(icon: "ic_style", text: "自定义牌面", onClick: onDecks)
                }
                Spacer()
                HStack {
                    DivineActionPill(icon: "ic_settings", text: "解牌指令", onClick: onEditInstruction)
                    Spacer()
                }
            }
            .padding(.top, 8)
            .padding(.trailing, 8)
            .padding(.leading, 12)
            .padding(.bottom, 10)
        }
    }
}

// MARK: - 抽牌页

private struct DivineDrawPage: View {
    @EnvironmentObject private var theme: ThemeStore
    let contacts: [Contact]
    let mode: String
    let onModeChange: (String) -> Void
    let spread: DivineSpread
    let onSpreadChange: (String) -> Void
    @Binding var target: String
    @Binding var question: String
    let drawCards: [DivineDrawCard]
    let drawing: Bool
    let deck: [DivineDrawCard]
    let onPickCard: (Int) -> Void
    let onCancelDraw: () -> Void
    let summary: String
    let text: String
    @Binding var selfPanel: Bool
    @Binding var selfText: String
    let onToggleSelf: () -> Void
    let onStart: () -> Void
    let onQuick: () -> Void
    let onHistory: () -> Void
    let onCopy: () -> Void
    let onCardClick: (DivineDrawCard, String) -> Void
    let onSaveSelf: () -> Void
    let onAiInterpret: () -> Void
    @Binding var followupOpen: Bool
    @Binding var followup: String
    @Binding var followupMode: String
    @Binding var followupCount: Int
    @Binding var followupAnswerMode: String
    @Binding var followupSelfIndex: Int?
    @Binding var followupSelfText: String
    let followups: [DivineFollowupItem]
    let onSendFollowup: () -> Void
    let onSaveFollowupSelf: () -> Void
    let onCancelFollowupSelf: () -> Void

    private var eligibleContacts: [Contact] {
        contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" }
    }

    var body: some View {
        if drawing {
            drawingView
        } else {
            formView
        }
    }

    private var drawingView: some View {
        let positions = divinePositionsFor(mode: mode, spread: spread, size: spread.count)
        let nextPosition = drawCards.count < positions.count ? positions[drawCards.count] : ""
        return ScrollView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("你的问题")
                        .font(.system(size: 9.5))
                        .foregroundStyle(theme.palette.primary)
                    Spacer().frame(height: 2)
                    Text(question.isEmpty ? "（用户没有写下问题）" : question)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(theme.palette.text)
                        .lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer().frame(height: 12)
                Text("请抽第 \(drawCards.count + 1)/\(spread.count) 张 · \(nextPosition.isEmpty ? "牌阵" : nextPosition)")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.deep)
                    .frame(maxWidth: .infinity)
                Spacer().frame(height: 8)
                DivineShuffleDeck(deck: deck, onPick: onPickCard)
                if !drawCards.isEmpty {
                    Spacer().frame(height: 12)
                    DivineSpreadBoard(
                        mode: mode,
                        spread: spread,
                        cards: drawCards,
                        placeholderCount: spread.cells.isEmpty ? max(spread.count - drawCards.count, 0) : 0,
                        onCardClick: { _, _ in }
                    )
                }
                Spacer().frame(height: 14)
                Button(action: onCancelDraw) {
                    Text("取消抽牌")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.palette.muted)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(theme.palette.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                Spacer().frame(height: 30)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
    }

    private var formView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    DivineSegmentItem(text: "塔罗牌", active: mode == "tarot") { onModeChange("tarot") }
                    DivineSegmentItem(text: "雷诺曼牌", active: mode == "leno") { onModeChange("leno") }
                }
                .padding(4)
                .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer().frame(height: 10)
                Text(mode == "leno" ? "36张雷诺曼 · 经典体系" : "78张塔罗 · 带正逆位")
                    .font(.system(size: 10.5))
                    .kerning(1)
                    .foregroundStyle(theme.palette.primary)
                    .frame(maxWidth: .infinity)

                Text("抽牌数量 / 牌阵")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .padding(.top, 12)
                    .padding(.bottom, 6)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(DivineData.spreadsFor(mode)) { item in
                            let active = item.id == spread.id
                            Button {
                                onSpreadChange(item.id)
                            } label: {
                                Text(item.name)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(active ? Color.white : theme.palette.muted)
                                    .lineLimit(1)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .background(active ? theme.palette.primary : Color.clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text("占卜对象")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .padding(.top, 12)
                    .padding(.bottom, 6)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        TargetChip(text: "不选对象", active: target.isEmpty) { target = "" }
                        ForEach(eligibleContacts) { contact in
                            TargetChip(text: contact.name, active: target == contact.name) { target = contact.name }
                        }
                    }
                }

                Text(target.isEmpty ? "想了解什么？" : "想问 TA 什么？")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .padding(.top, 12)
                    .padding(.bottom, 6)
                TextField(
                    "",
                    text: Binding(get: { question }, set: { question = String($0.prefix(50)) }),
                    prompt: Text(target.isEmpty ? "例如：最近有什么值得注意的事？" : "例如：TA 现在对我是什么感觉？")
                        .foregroundStyle(theme.palette.muted.opacity(0.7))
                )
                .font(.system(size: 14))
                .foregroundStyle(theme.palette.text)
                .padding(.horizontal, 13)
                .padding(.vertical, 11)
                .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.3), lineWidth: 1)
                )

                Spacer().frame(height: 16)
                Button(action: onStart) {
                    Text("开始抽牌")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            LinearGradient(
                                colors: [theme.palette.primary, theme.palette.deep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                Spacer().frame(height: 9)
                DivineQuickButton(text: "一键抽牌", onClick: onQuick)
                Spacer().frame(height: 9)
                DivineQuickButton(text: "历史记录", onClick: onHistory)

                if !drawCards.isEmpty {
                    Spacer().frame(height: 16)
                    DivineSpreadBoard(mode: mode, spread: spread, cards: drawCards, onCardClick: onCardClick)
                    if !summary.isEmpty {
                        Spacer().frame(height: 12)
                        Text(summary)
                            .font(.system(size: 13.5))
                            .foregroundStyle(theme.palette.text)
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 13)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(theme.palette.primary.opacity(0.16), lineWidth: 1)
                            )
                    }
                    Spacer().frame(height: 10)
                    HStack(spacing: 8) {
                        DivineGhostButton(text: "复制结果", onClick: onCopy)
                        DivineGhostButton(text: "解读", onClick: onToggleSelf)
                        DivineGhostButton(text: followupOpen ? "收起追问" : "追问", onClick: { followupOpen.toggle() })
                    }
                    Spacer().frame(height: 8)
                    Button(action: onAiInterpret) {
                        Text("✦ AI 解读")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(
                                LinearGradient(
                                    colors: [theme.palette.primary, theme.palette.deep],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    if selfPanel {
                        selfPanelView
                    }
                    if followupOpen {
                        followupSection
                    }
                    if !text.isEmpty {
                        Spacer().frame(height: 12)
                        Text(text)
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.muted)
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                Spacer().frame(height: 30)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
    }

    private var selfPanelView: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField(
                "",
                text: Binding(get: { selfText }, set: { selfText = String($0.prefix(500)) }),
                prompt: Text("写下你对自己这副牌的理解…").foregroundStyle(theme.palette.muted.opacity(0.65)),
                axis: .vertical
            )
            .lineLimit(4...10)
            .font(.system(size: 13))
            .foregroundStyle(theme.palette.text)
            .lineSpacing(6)
            .frame(maxWidth: .infinity, minHeight: 90, alignment: .topLeading)
            Spacer().frame(height: 8)
            HStack(spacing: 8) {
                DivineGhostButton(text: "保存解读", onClick: onSaveSelf)
                DivineGhostButton(text: "取消", onClick: onToggleSelf)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.palette.primary.opacity(0.24), lineWidth: 1)
        )
        .padding(.top, 10)
    }

    private var followupSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("追问")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 6)
            ForEach(Array(followups.enumerated()), id: \.offset) { index, item in
                followupItemView(index: index, item: item)
            }
            Spacer().frame(height: 10)
            Text("追问方式")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 5)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    TargetChip(text: "按原牌面", active: followupMode == "none") { followupMode = "none" }
                    TargetChip(text: "补抽牌", active: followupMode == "draw") { followupMode = "draw" }
                    if followupMode == "draw" {
                        TargetChip(text: "1张", active: followupCount == 1) { followupCount = 1 }
                        TargetChip(text: "3张", active: followupCount == 3) { followupCount = 3 }
                    }
                }
            }
            Spacer().frame(height: 6)
            HStack(spacing: 6) {
                TargetChip(text: "AI解读", active: followupAnswerMode == "ai") { followupAnswerMode = "ai" }
                TargetChip(text: "自己解读", active: followupAnswerMode == "self") { followupAnswerMode = "self" }
            }
            Spacer().frame(height: 7)
            HStack(spacing: 8) {
                TextField(
                    "",
                    text: Binding(get: { followup }, set: { followup = String($0.prefix(120)) }),
                    prompt: Text("继续追问…").foregroundStyle(theme.palette.muted.opacity(0.65))
                )
                .font(.system(size: 12.5))
                .foregroundStyle(theme.palette.text)
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                let disabled = followup.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || followupSelfIndex != nil
                Button(action: onSendFollowup) {
                    Text("追问")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            theme.palette.primary.opacity(disabled ? 0.45 : 1),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(disabled)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.palette.primary.opacity(0.18), lineWidth: 1)
        )
        .padding(.top, 12)
    }

    @ViewBuilder
    private func followupItemView(index: Int, item: DivineFollowupItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text("追问：\(item.q)")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(theme.palette.deep)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(item.mode == "self" ? "自己解读" : "AI解读")
                    .font(.system(size: 9))
                    .foregroundStyle(theme.palette.muted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            if !item.cards.isEmpty {
                Spacer().frame(height: 7)
                Text("补抽 \(item.cards.count) 张")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.palette.muted)
                Spacer().frame(height: 4)
                DivineSpreadBoard(
                    mode: mode,
                    spread: DivineSpread(id: "follow_\(item.cards.count)", name: "\(item.cards.count)张", count: item.cards.count),
                    cards: item.cards,
                    onCardClick: onCardClick
                )
            }
            Spacer().frame(height: 5)
            if item.mode == "self" && item.text.isEmpty && index == followupSelfIndex {
                TextField(
                    "",
                    text: Binding(get: { followupSelfText }, set: { followupSelfText = String($0.prefix(500)) }),
                    prompt: Text("写下你对这次追问的解读…").foregroundStyle(theme.palette.muted.opacity(0.65)),
                    axis: .vertical
                )
                .lineLimit(3...8)
                .font(.system(size: 12.5))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(6)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
                Spacer().frame(height: 6)
                HStack(spacing: 7) {
                    DivineActionButton(text: "保存解读", primary: true, onClick: onSaveFollowupSelf)
                    DivineActionButton(text: "取消", onClick: onCancelFollowupSelf)
                }
            } else {
                Text(item.text.isEmpty ? (item.mode == "self" ? "等待你的解读…" : "正在解读…") : item.text)
                    .font(.system(size: 12.5))
                    .foregroundStyle(theme.palette.text)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .padding(.top, 8)
    }
}

// MARK: - 每日运势

private struct DivineDailyPage: View {
    @EnvironmentObject private var theme: ThemeStore
    let onToast: (String) -> Void

    @State private var revealed = false

    var body: some View {
        let daily = DivineData.dailyCard()
        let card = daily.card
        let reversed = daily.reversed
        ScrollView {
            VStack(spacing: 0) {
                Text(dateText)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                Spacer().frame(height: 16)
                Button {
                    revealed = true
                } label: {
                    Text("抽取今日运势")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            LinearGradient(
                                colors: [theme.palette.primary, theme.palette.deep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                if revealed {
                    Spacer().frame(height: 18)
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        DivineCardView(
                            draw: DivineDrawCard(card: card, reversed: reversed, kind: ""),
                            position: "今日",
                            width: 120,
                            onClick: {}
                        )
                        Spacer(minLength: 0)
                    }
                    Spacer().frame(height: 12)
                    Text("今天落在「\(card.name)\(reversed ? "·逆位" : "")」——\(reversed ? card.revT : card.upT)")
                        .font(.system(size: 13.5))
                        .foregroundStyle(theme.palette.text)
                        .lineSpacing(8)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(theme.palette.primary.opacity(0.16), lineWidth: 1)
                        )
                    Spacer().frame(height: 10)
                    HStack(spacing: 8) {
                        DivineGhostButton(text: "复制运势") {
                            let posText = reversed ? "（逆位）" : "（正位）"
                            let kw = reversed ? card.rev : card.up
                            let desc = reversed ? card.revT : card.upT
                            UIPasteboard.general.string = "今日运势\n\(card.name)\(posText) · \(kw)\n\(desc)"
                            onToast("已复制")
                        }
                        DivineGhostButton(text: "AI 深度解读") {
                            onToast("AI 解读将在阶段 4 开放")
                        }
                    }
                }
                Spacer().frame(height: 30)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            if AppEnvironment.demoMode == "divine-daily" {
                revealed = true
            }
        }
    }

    private var dateText: String {
        let c = Calendar.current.dateComponents([.month, .day, .weekday], from: Date())
        let weekdays = ["日", "一", "二", "三", "四", "五", "六"]
        let index = min(max((c.weekday ?? 1) - 1, 0), 6)
        return "\(c.month ?? 0) 月 \(c.day ?? 0) 日 · 星期\(weekdays[index])"
    }
}

// MARK: - 历史记录

private struct DivineHistoryPage: View {
    @EnvironmentObject private var theme: ThemeStore
    let records: [DivineRecord]
    let onOpen: (DivineRecord) -> Void
    let onDeleteSelected: (Set<Int64>) -> Void
    let onClear: () -> Void

    @State private var selectionMode = false
    @State private var selectedIds: Set<Int64> = []
    @State private var confirmClear = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                if selectionMode && !records.isEmpty {
                    selectionBar
                }
                ScrollView {
                    LazyVStack(spacing: 0) {
                        if records.isEmpty {
                            Text("还没有占卜记录，去抽第一副牌吧")
                                .font(.system(size: 13))
                                .foregroundStyle(theme.palette.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 50)
                        } else {
                            ForEach(records) { record in
                                recordCard(record)
                            }
                            if !selectionMode {
                                Spacer().frame(height: 2)
                                Text("长按记录可多选删除")
                                    .font(.system(size: 10))
                                    .foregroundStyle(theme.palette.muted.opacity(0.65))
                                    .frame(maxWidth: .infinity)
                                Spacer().frame(height: 8)
                                DivineGhostButton(text: "清空记录") {
                                    confirmClear = true
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                }
                .scrollIndicators(.hidden)
            }

            if confirmClear {
                CardDialogContainer(onDismiss: { confirmClear = false }) {
                    ConfirmCardView(
                        title: "清空全部占卜记录？",
                        text: "清空后将无法恢复",
                        confirmText: "清空",
                        danger: true,
                        onConfirm: {
                            confirmClear = false
                            selectionMode = false
                            selectedIds = []
                            onClear()
                        },
                        onDismiss: { confirmClear = false }
                    )
                }
                .zIndex(3)
            }
        }
    }

    private var selectionBar: some View {
        let allSelected = !records.isEmpty && records.allSatisfy { selectedIds.contains($0.t) }
        return HStack(spacing: 4) {
            Text("已选 \(selectedIds.count) 项")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.palette.deep)
            Spacer(minLength: 0)
            Button {
                selectedIds = allSelected ? [] : Set(records.map { $0.t })
            } label: {
                Text(allSelected ? "取消全选" : "全选")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.primary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            Spacer().frame(width: 2)
            Button {
                selectionMode = false
                selectedIds = []
            } label: {
                Text("取消")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            Spacer().frame(width: 4)
            Button {
                let ids = selectedIds
                onDeleteSelected(ids)
                selectedIds = []
                selectionMode = false
            } label: {
                Text("删除")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        selectedIds.isEmpty ? theme.palette.muted.opacity(0.3) : Color(hex: 0xE05555),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .disabled(selectedIds.isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.palette.primary.opacity(0.25), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private func recordCard(_ record: DivineRecord) -> some View {
        let selected = selectedIds.contains(record.t)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(divineFormatRecordTime(record.t))
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                Spacer().frame(width: 8)
                Text(record.mode)
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.primary)
                if !record.spread.isEmpty {
                    Spacer().frame(width: 6)
                    Text(record.spread)
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                }
                if !record.target.isEmpty {
                    Spacer().frame(width: 6)
                    Text(record.target)
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                }
                if selectionMode {
                    Spacer(minLength: 4)
                    ZStack {
                        Circle()
                            .fill(selected ? theme.palette.primary : Color.clear)
                        Circle()
                            .stroke(selected ? theme.palette.primary : theme.palette.muted.opacity(0.5), lineWidth: 1)
                        if selected {
                            Text("✓")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 20, height: 20)
                }
            }
            Spacer().frame(height: 5)
            Text(record.question.isEmpty ? "未写下问题" : record.question)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer().frame(height: 4)
            Text(record.cards.joined(separator: " · "))
                .font(.system(size: 11.5))
                .foregroundStyle(theme.palette.muted)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? theme.palette.soft : theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(selected ? theme.palette.primary : theme.palette.primary.opacity(0.16), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture {
            if selectionMode {
                if selected {
                    selectedIds.remove(record.t)
                } else {
                    selectedIds.insert(record.t)
                }
            } else {
                onOpen(record)
            }
        }
        .onLongPressGesture(minimumDuration: 0.4) {
            selectionMode = true
            if selected {
                selectedIds.remove(record.t)
            } else {
                selectedIds.insert(record.t)
            }
        }
        .padding(.bottom, 10)
    }
}

// MARK: - 记录详情

private struct DivineDetailPage: View {
    @EnvironmentObject private var theme: ThemeStore
    let record: DivineRecord?
    let onBack: () -> Void
    let onFollowup: () -> Void
    let onCardClick: (DivineDrawCard, String) -> Void
    let onDelete: () -> Void

    var body: some View {
        if let record {
            detailView(record)
        } else {
            Text("记录不存在")
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    private func detailView(_ record: DivineRecord) -> some View {
        let draws = record.cards.compactMap { divineParseCardString($0) }
        let meta = record.mode
            + (record.spread.isEmpty ? "" : " · " + record.spread)
            + (record.target.isEmpty ? "" : " · " + record.target)
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(meta)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.primary)
                Spacer().frame(height: 6)
                Text(record.question.isEmpty ? "未写下问题" : record.question)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer().frame(height: 4)
                Text(divineFormatRecordTime(record.t))
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
                Spacer().frame(height: 14)

                if !draws.isEmpty {
                    DivineSpreadBoard(
                        mode: record.mode.contains("雷诺曼") ? "leno" : "tarot",
                        spread: DivineSpread(
                            id: "history_\(record.t)",
                            name: record.spread.isEmpty ? "\(draws.count)张" : record.spread,
                            count: draws.count,
                            positions: record.positions
                        ),
                        cards: draws,
                        onCardClick: onCardClick
                    )
                    Spacer().frame(height: 12)
                }

                Text(record.text)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.text)
                    .lineSpacing(8)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.primary.opacity(0.16), lineWidth: 1)
                    )

                if !record.interp.isEmpty {
                    Spacer().frame(height: 10)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("AI 解读")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.palette.deep)
                        Spacer().frame(height: 4)
                        Text(record.interp)
                            .font(.system(size: 13))
                            .foregroundStyle(theme.palette.text)
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.primary.opacity(0.18), lineWidth: 1)
                    )
                }

                ForEach(Array(record.asks.enumerated()), id: \.offset) { index, ask in
                    Spacer().frame(height: 10)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("追问 \(index + 1)：\(ask.q)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(theme.palette.deep)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !ask.cards.isEmpty {
                            Spacer().frame(height: 4)
                            Text("补抽牌：\(ask.cards.joined(separator: " · "))")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.primary)
                        }
                        if !ask.sup.isEmpty {
                            Spacer().frame(height: 4)
                            Text("补充：\(ask.sup)")
                                .font(.system(size: 11.5))
                                .foregroundStyle(theme.palette.muted)
                        }
                        if !ask.text.isEmpty {
                            Spacer().frame(height: 5)
                            Text(ask.text)
                                .font(.system(size: 13))
                                .foregroundStyle(theme.palette.text)
                                .lineSpacing(8)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                if !record.selfInterp.isEmpty {
                    Spacer().frame(height: 10)
                    Text("我的解读\n\(record.selfInterp)")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.muted)
                        .lineSpacing(8)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Spacer().frame(height: 14)
                HStack(spacing: 8) {
                    DivineGhostButton(text: "追问", onClick: onFollowup)
                    DivineGhostButton(text: "删除记录", onClick: onDelete)
                }
                Spacer().frame(height: 30)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - 历史记录的追问页

private struct DivinePendingSelf: Equatable {
    let q: String
    let cards: [DivineDrawCard]
}

private struct DivineHistoryFollowupPage: View {
    @EnvironmentObject private var theme: ThemeStore
    let record: DivineRecord?
    let onBack: () -> Void
    let onCardClick: (DivineDrawCard, String) -> Void
    let onSaveAsk: (DivineAsk) -> Void
    let onToast: (String) -> Void

    @State private var followup = ""
    @State private var followupMode = "none"
    @State private var followupCount = 3
    @State private var answerMode = "ai"
    @State private var pendingSelf: DivinePendingSelf?
    @State private var selfText = ""

    var body: some View {
        if let record {
            followupView(record)
        } else {
            Text("记录不存在")
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    private func followupView(_ record: DivineRecord) -> some View {
        let modeKey = record.mode.contains("雷诺曼") ? "leno" : "tarot"
        let meta = record.mode
            + (record.spread.isEmpty ? "" : " · " + record.spread)
            + (record.target.isEmpty ? "" : " · " + record.target)
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: onBack) {
                    Text("‹ 返回详情")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.palette.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
                Spacer().frame(height: 8)

                VStack(alignment: .leading, spacing: 0) {
                    Text(meta)
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.primary)
                    Spacer().frame(height: 4)
                    Text("原问题：\(record.question.isEmpty ? "未写下问题" : record.question)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer().frame(height: 5)
                    Text("原牌面：\(record.cards.isEmpty ? "—" : record.cards.joined(separator: " · "))")
                        .font(.system(size: 11.5))
                        .foregroundStyle(theme.palette.muted)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.16), lineWidth: 1)
                )

                if !record.asks.isEmpty {
                    Spacer().frame(height: 14)
                    Text("追问记录")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Spacer().frame(height: 6)
                    ForEach(Array(record.asks.enumerated()), id: \.offset) { index, ask in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 6) {
                                Text("追问 \(index + 1)：\(ask.q)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(theme.palette.deep)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(ask.isSelf ? "自己解读" : "AI解读")
                                    .font(.system(size: 9))
                                    .foregroundStyle(theme.palette.muted)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                            if !ask.cards.isEmpty {
                                Spacer().frame(height: 4)
                                Text("补抽牌：\(ask.cards.joined(separator: " · "))")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(theme.palette.primary)
                            }
                            if !ask.text.isEmpty {
                                Spacer().frame(height: 5)
                                Text(ask.text)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(theme.palette.text)
                                    .lineSpacing(7)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.bottom, 8)
                    }
                }

                if let pending = pendingSelf {
                    Spacer().frame(height: 8)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("追问：\(pending.q)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(theme.palette.deep)
                        if !pending.cards.isEmpty {
                            Spacer().frame(height: 4)
                            Text("补抽牌：\(pending.cards.map { $0.card.name + ($0.reversed ? "（逆位）" : "（正位）") }.joined(separator: " · "))")
                                .font(.system(size: 10.5))
                                .foregroundStyle(theme.palette.primary)
                        }
                        Spacer().frame(height: 7)
                        TextField(
                            "",
                            text: Binding(get: { selfText }, set: { selfText = String($0.prefix(800)) }),
                            prompt: Text("写下你对这次追问的解读…").foregroundStyle(theme.palette.muted.opacity(0.65)),
                            axis: .vertical
                        )
                        .lineLimit(3...10)
                        .font(.system(size: 12.5))
                        .foregroundStyle(theme.palette.text)
                        .lineSpacing(6)
                        .frame(maxWidth: .infinity, minHeight: 70, alignment: .topLeading)
                        Spacer().frame(height: 6)
                        HStack(spacing: 7) {
                            DivineActionButton(text: "保存解读", primary: true, onClick: { savePendingSelf(pending) })
                            DivineActionButton(text: "取消", onClick: {
                                pendingSelf = nil
                                selfText = ""
                            })
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Spacer().frame(height: 12)
                VStack(alignment: .leading, spacing: 0) {
                    Text("继续追问")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Spacer().frame(height: 8)
                    Text("追问方式")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                    Spacer().frame(height: 5)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            TargetChip(text: "按原牌面", active: followupMode == "none") { followupMode = "none" }
                            TargetChip(text: "补抽牌", active: followupMode == "draw") { followupMode = "draw" }
                            if followupMode == "draw" {
                                TargetChip(text: "1张", active: followupCount == 1) { followupCount = 1 }
                                TargetChip(text: "3张", active: followupCount == 3) { followupCount = 3 }
                            }
                        }
                    }
                    Spacer().frame(height: 6)
                    HStack(spacing: 6) {
                        TargetChip(text: "AI解读", active: answerMode == "ai") { answerMode = "ai" }
                        TargetChip(text: "自己解读", active: answerMode == "self") { answerMode = "self" }
                    }
                    Spacer().frame(height: 8)
                    HStack(spacing: 8) {
                        TextField(
                            "",
                            text: Binding(get: { followup }, set: { followup = String($0.prefix(200)) }),
                            prompt: Text("继续追问…").foregroundStyle(theme.palette.muted.opacity(0.65))
                        )
                        .font(.system(size: 12.5))
                        .foregroundStyle(theme.palette.text)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        let disabled = followup.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || pendingSelf != nil
                        Button {
                            sendFollowup(record: record, modeKey: modeKey)
                        } label: {
                            Text("追问")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(
                                    theme.palette.primary.opacity(disabled ? 0.45 : 1),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(disabled)
                    }
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.18), lineWidth: 1)
                )
                Spacer().frame(height: 24)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .scrollIndicators(.hidden)
    }

    private func sendFollowup(record: DivineRecord, modeKey: String) {
        let q = followup.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, pendingSelf == nil else { return }
        if answerMode != "self" {
            onToast("AI 追问将在阶段 4 开放，可先选择「自己解读」")
            return
        }
        let newCards = followupMode == "draw" ? divineDrawFollowupCards(mode: modeKey, count: followupCount) : []
        followup = ""
        pendingSelf = DivinePendingSelf(q: q, cards: newCards)
        selfText = ""
    }

    private func savePendingSelf(_ pending: DivinePendingSelf) {
        let text = selfText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let ask = DivineAsk(
            t: Int64(Date().timeIntervalSince1970 * 1000),
            q: pending.q,
            mode: "追问",
            text: text,
            isSelf: true,
            textHistory: [text],
            cards: pending.cards.map { $0.card.name + ($0.reversed ? "(逆)" : "(正)") }
        )
        onSaveAsk(ask)
        pendingSelf = nil
        selfText = ""
    }
}

// MARK: - 自定义牌面（牌组管理）

private struct DivineDeckScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var deckStore = DivineDeckStore.shared

    @State private var mode = "tarot"
    @State private var toastText: String?
    @State private var showCreate = false
    @State private var renameTarget: DivineDeckInfo?
    @State private var deleteTarget: DivineDeckInfo?

    @State private var showFacePicker = false
    @State private var facePickerItems: [PhotosPickerItem] = []
    @State private var showBackPicker = false
    @State private var backPickerItem: PhotosPickerItem?
    @State private var showSinglePicker = false
    @State private var singlePickerItem: PhotosPickerItem?
    @State private var replaceIndex: Int?

    private var cards: [DivineCard] { DivineData.cardsFor(mode) }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    headerSection
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 9) {
                        ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                            deckCardCell(index: index, card: card)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            }
            .scrollIndicators(.hidden)

            if showCreate {
                CardDialogContainer(onDismiss: { showCreate = false }) {
                    DivineDeckNameCard(title: "新建牌组", initial: "", onDismiss: { showCreate = false }, onConfirm: { name in
                        deckStore.createDeck(mode, name: name)
                        showCreate = false
                    })
                }
                .zIndex(3)
            }

            if let target = renameTarget {
                CardDialogContainer(onDismiss: { renameTarget = nil }) {
                    DivineDeckNameCard(title: "重命名牌组", initial: target.name, onDismiss: { renameTarget = nil }, onConfirm: { name in
                        deckStore.renameDeck(mode, id: target.id, name: name)
                        renameTarget = nil
                    })
                }
                .zIndex(3)
            }

            if let target = deleteTarget {
                CardDialogContainer(onDismiss: { deleteTarget = nil }) {
                    ConfirmCardView(
                        title: "删除牌组「\(target.name)」？",
                        text: "牌组里的自定义牌面和牌背会一起删除，无法恢复",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            deckStore.deleteDeck(mode, id: target.id)
                            deleteTarget = nil
                        },
                        onDismiss: { deleteTarget = nil }
                    )
                }
                .zIndex(4)
            }

            if let toastText {
                VStack {
                    Spacer()
                    Text(toastText)
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.72), in: Capsule())
                        .padding(.bottom, 60)
                }
                .zIndex(6)
                .allowsHitTesting(false)
            }
        }
        .photosPicker(
            isPresented: $showFacePicker,
            selection: $facePickerItems,
            maxSelectionCount: max(cards.count, 1),
            matching: .images
        )
        .photosPicker(
            isPresented: $showBackPicker,
            selection: $backPickerItem,
            matching: .images
        )
        .photosPicker(
            isPresented: $showSinglePicker,
            selection: $singlePickerItem,
            matching: .images
        )
        .onChange(of: facePickerItems) { _, items in
            guard !items.isEmpty else { return }
            facePickerItems = []
            let picked = items
            let currentMode = mode
            let cardCount = cards.count
            Task {
                let deck = ensureDeck(mode: currentMode)
                var datas: [Data] = []
                for item in picked {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        datas.append(data)
                    }
                }
                let count = deckStore.importFaces(mode: currentMode, deckId: deck.id, datas: datas, startIndex: 0, limit: cardCount)
                showToast(count > 0 ? "已导入 \(count) 张牌面" : "导入失败")
            }
        }
        .onChange(of: backPickerItem) { _, item in
            guard let item else { return }
            backPickerItem = nil
            let currentMode = mode
            Task {
                let deck = ensureDeck(mode: currentMode)
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let ok = deckStore.importBack(mode: currentMode, deckId: deck.id, data: data)
                    showToast(ok ? "牌背已更新" : "导入失败")
                } else {
                    showToast("导入失败")
                }
            }
        }
        .onChange(of: singlePickerItem) { _, item in
            guard let item else { return }
            singlePickerItem = nil
            let index = replaceIndex
            replaceIndex = nil
            guard let index else { return }
            let currentMode = mode
            Task {
                let deck = ensureDeck(mode: currentMode)
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let ok = deckStore.importFace(mode: currentMode, deckId: deck.id, index: index, data: data)
                    showToast(ok ? "已替换牌面" : "导入失败")
                } else {
                    showToast("导入失败")
                }
            }
        }
    }

    private func ensureDeck(mode targetMode: String) -> DivineDeckInfo {
        if let active = deckStore.activeDeck(targetMode) { return active }
        return deckStore.createDeck(targetMode)
    }

    private var headerSection: some View {
        let decks = deckStore.decks(mode)
        let activeId = deckStore.activeDeckId(mode)
        let activeDeck = decks.first { $0.id == activeId }
        let faceCount = activeId != nil ? deckStore.faceCount(mode: mode, deckId: activeId ?? "") : 0
        let hasBack = activeId != nil ? deckStore.hasBack(mode: mode, deckId: activeId ?? "") : false
        return VStack(alignment: .leading, spacing: 0) {
            Text("自定义牌面")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 4)
            Text("塔罗与雷诺曼可分别保存多副牌组，每副牌组的牌面和牌背互不影响")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(5)
            Spacer().frame(height: 12)
            HStack(spacing: 0) {
                DivineSegmentItem(text: "塔罗牌", active: mode == "tarot") { mode = "tarot" }
                DivineSegmentItem(text: "雷诺曼牌", active: mode == "leno") { mode = "leno" }
            }
            .padding(4)
            .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Spacer().frame(height: 10)
            Text("牌组")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 6)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    DivineDeckChip(text: "内置默认", active: activeId == nil) {
                        deckStore.setActiveDeck(mode, nil)
                    }
                    ForEach(decks) { deck in
                        DivineDeckChip(text: deck.name, active: deck.id == activeId) {
                            deckStore.setActiveDeck(mode, deck.id)
                        }
                    }
                    DivineDeckChip(text: "＋ 新建牌组", active: false, accent: true) {
                        showCreate = true
                    }
                }
            }
            Spacer().frame(height: 10)
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(activeDeck?.name ?? "内置默认牌组")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Text("牌面 \(faceCount) / \(cards.count) · 牌背\(hasBack ? "已自定义" : "默认")")
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.palette.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let activeDeck {
                    Button {
                        renameTarget = activeDeck
                    } label: {
                        Text("重命名")
                            .font(.system(size: 11.5))
                            .foregroundStyle(theme.palette.primary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    Button {
                        deleteTarget = activeDeck
                    } label: {
                        Text("删除")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color(hex: 0xC75B6E))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 1)
            )
            Spacer().frame(height: 10)
            FlowLayout(spacing: 8, lineSpacing: 8) {
                DivineDeckAction(text: "批量导入牌面") { showFacePicker = true }
                DivineDeckAction(text: "导入牌背") { showBackPicker = true }
                DivineDeckAction(text: "清空牌面", enabled: activeDeck != nil && faceCount > 0) {
                    if let activeDeck {
                        deckStore.clearFaces(mode: mode, deckId: activeDeck.id)
                        showToast("已清空牌面")
                    }
                }
                DivineDeckAction(text: "清空牌背", enabled: activeDeck != nil && hasBack) {
                    if let activeDeck {
                        deckStore.clearBack(mode: mode, deckId: activeDeck.id)
                        showToast("已清空牌背")
                    }
                }
                DivineDeckAction(text: "恢复默认", enabled: activeDeck != nil) {
                    if let activeDeck {
                        deckStore.clearAll(mode: mode, deckId: activeDeck.id)
                        showToast("已恢复默认牌面")
                    }
                }
            }
            Spacer().frame(height: 10)
            Text("点击任意一张牌可单独替换该张牌面；批量导入会按牌序依次覆盖，超出的图片会被忽略")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(4.5)
            Spacer().frame(height: 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func deckCardCell(index: Int, card: DivineCard) -> some View {
        let activeId = deckStore.activeDeckId(mode)
        let hasCustom = activeId != nil ? deckStore.hasFace(mode: mode, deckId: activeId ?? "", index: index) : false
        VStack(spacing: 0) {
            Button {
                replaceIndex = index
                showSinglePicker = true
            } label: {
                DivineCardImageView(card: card, reversed: false)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(hasCustom ? theme.palette.primary : theme.palette.line, lineWidth: hasCustom ? 1.5 : 1)
                    )
            }
            .buttonStyle(.plain)
            Spacer().frame(height: 4)
            Text(card.name)
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.text)
                .lineLimit(1)
        }
    }

    private func showToast(_ text: String) {
        toastText = text
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if toastText == text { toastText = nil }
        }
    }
}

// MARK: - 课程与书籍

private struct DivineLesson {
    let title: String
    let subtitle: String
    let body: String
}

private let divineLessons: [DivineLesson] = [
    DivineLesson(
        title: "认识塔罗牌的结构",
        subtitle: "78 张牌：22 张大阿卡纳 + 56 张小阿卡纳",
        body: "塔罗牌共 78 张。22 张大阿卡纳（0 愚者 ~ XXI 世界）对应人生的重要阶段与内在课题；56 张小阿卡纳分为权杖、圣杯、宝剑、星币四个花色，每色 14 张（A~10 以及侍从、骑士、王后、国王）。\n\n抽牌时可以关注正位与逆位：正位通常表示牌面能量顺畅展开，逆位则提示能量受阻、过度或需要向内调整。"
    ),
    DivineLesson(
        title: "小阿卡纳与四元素",
        subtitle: "权杖 · 圣杯 · 宝剑 · 星币",
        body: "权杖（火）代表行动、热情与创造；圣杯（水）代表情感、关系与直觉；宝剑（风）代表思维、沟通与真相；星币（土）代表现实、物质与稳定。\n\n读牌时可以先把同一牌阵里的元素放在一起看：火太多可能冲动，水太多容易沉溺情绪，风太多是想得太多，土则让事情落地。"
    ),
    DivineLesson(
        title: "雷诺曼 36 张牌",
        subtitle: "更贴近日常事件与具体讯息",
        body: "雷诺曼只有 36 张牌，每张牌对应一个具体意象（如信、钥匙、心、船、狗）。它通常不区分正逆位，更强调牌与牌之间的组合。\n\n三张牌的连线读法可以从左到右看发展，也可以先看中间的核心牌，再看左右两边的修饰。"
    ),
    DivineLesson(
        title: "如何提出一个好问题",
        subtitle: "具体、开放、把焦点放在自己身上",
        body: "比起「他到底爱不爱我」这类只能回答是或否的问题，可以试着问「我该如何理解我们现在的关系」「接下来我可以做些什么让沟通更顺畅」。\n\n好的问题会给出方向，而不是替你做决定。抽牌结果只是一面镜子，最终的选择权始终在你手里。"
    )
]

private struct DivineCoursePage: View {
    @EnvironmentObject private var theme: ThemeStore
    @State private var expanded = 0

    private let books: [(name: String, desc: String)] = [
        ("《78 度的智慧》", "塔罗入门与牌义理解的经典读物，适合系统认识大阿卡纳。"),
        ("《塔罗葵花宝典》", "牌义速查与牌阵实践并重，适合边抽牌边查阅。"),
        ("《雷诺曼卡占卜圣书》", "从基础牌义到组合解读，适合系统学习雷诺曼。")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("课程与书籍")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(theme.palette.text)
                Spacer().frame(height: 4)
                Text("从认识牌面开始，慢慢建立自己的解牌方式。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(theme.palette.muted)
                Spacer().frame(height: 14)
                Text("入门课程")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer().frame(height: 8)
                ForEach(Array(divineLessons.enumerated()), id: \.offset) { index, lesson in
                    let open = expanded == index
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 0) {
                            ZStack {
                                Circle().fill(theme.palette.soft)
                                Text("\(index + 1)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(theme.palette.deep)
                            }
                            .frame(width: 34, height: 34)
                            Spacer().frame(width: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(lesson.title)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(theme.palette.text)
                                Text(lesson.subtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(theme.palette.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(open ? "▾" : "▸")
                                .font(.system(size: 13))
                                .foregroundStyle(theme.palette.muted)
                        }
                        if open {
                            Spacer().frame(height: 10)
                            Text(lesson.body)
                                .font(.system(size: 12.5))
                                .foregroundStyle(theme.palette.text)
                                .lineSpacing(7)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(theme.palette.primary.opacity(0.16), lineWidth: 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .onTapGesture {
                        expanded = open ? -1 : index
                    }
                    .padding(.bottom, 8)
                }
                Spacer().frame(height: 10)
                Text("推荐书籍")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer().frame(height: 8)
                ForEach(Array(books.enumerated()), id: \.offset) { _, book in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(book.name)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(theme.palette.text)
                        Spacer().frame(height: 3)
                        Text(book.desc)
                            .font(.system(size: 11.5))
                            .foregroundStyle(theme.palette.muted)
                            .lineSpacing(5.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 1)
                    )
                    .padding(.bottom, 8)
                }
                Spacer().frame(height: 30)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
    }
}
