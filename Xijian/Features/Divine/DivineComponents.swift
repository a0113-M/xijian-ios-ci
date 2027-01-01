import SwiftUI
import UIKit

// MARK: - 占卜通用组件（移植自 Android ui/screens/DivinationScreen.kt）

/// 抽到的牌面图片：优先使用当前自定义牌组牌面，否则用内置牌图。
struct DivineCardImageView: View {
    @ObservedObject private var deckStore = DivineDeckStore.shared
    let card: DivineCard
    let reversed: Bool

    var body: some View {
        let _ = deckStore.revision
        Color(hex: 0xF7F1E8)
            .aspectRatio(5.0 / 8.0, contentMode: .fit)
            .overlay {
                if let image = loadedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .rotationEffect(.degrees(reversed ? 180 : 0))
                }
            }
            .clipped()
    }

    private var loadedImage: UIImage? {
        let mode = card.tarot ? "tarot" : "leno"
        let index = DivineData.cardIndex(card)
        if index >= 0, let custom = deckStore.activeFaceImage(mode: mode, index: index) {
            return custom
        }
        return DivineData.cardAssetImage(card)
    }
}

/// 牌背（洗牌与抽牌时展示）。
struct DivineCardBack: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var deckStore = DivineDeckStore.shared
    var width: CGFloat = 56
    var height: CGFloat = 90
    var mode: String = "tarot"
    var onClick: (() -> Void)? = nil

    var body: some View {
        let _ = deckStore.revision
        ZStack {
            if let image = deckStore.activeBackImage(mode: mode) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [theme.palette.sidebarBottom, theme.palette.sidebarMid],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Text("✦")
                    .font(.system(size: width < 40 ? 12 : 18))
                    .foregroundStyle(theme.palette.light.opacity(0.85))
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.26), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onTapGesture { onClick?() }
    }
}

/// 一张抽到的牌（深色渐变卡片）。
struct DivineCardView: View {
    @EnvironmentObject private var theme: ThemeStore
    let draw: DivineDrawCard
    let position: String
    var width: CGFloat? = nil
    var flexible: Bool = false
    var compact: Bool = false
    var dense: Bool = false
    let onClick: () -> Void

    private var numText: String {
        [position, draw.card.n].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        let card = draw.card
        let num = numText
        Button(action: onClick) {
            VStack(spacing: 0) {
                if !draw.kind.isEmpty {
                    Text(draw.kind)
                        .font(.system(size: 10))
                        .kerning(1)
                        .foregroundStyle(theme.palette.light)
                }
                if !num.isEmpty {
                    Text(num)
                        .font(.system(size: compact ? 9.5 : 11))
                        .kerning(compact ? 0 : 1)
                        .foregroundStyle(Color.white.opacity(0.75))
                        .lineLimit(1)
                        .padding(.top, 1)
                }
                Spacer().frame(height: 6)
                DivineCardImageView(card: card, reversed: draw.reversed)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        Text(draw.reversed ? "逆位" : "正位")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(
                                draw.reversed
                                    ? theme.palette.deep.opacity(0.88)
                                    : Color(hex: 0xE6B23C).opacity(0.92),
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .padding(5)
                    }
                Spacer().frame(height: 4)
                Text(card.name)
                    .font(.system(size: compact ? 11 : 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if !dense {
                    Text(draw.reversed ? card.rev : card.up)
                        .font(.system(size: compact ? 10 : 12))
                        .foregroundStyle(theme.palette.light)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, compact ? 5 : 8)
            .padding(.vertical, compact ? 6 : 12)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    colors: [theme.palette.sidebarBottom, theme.palette.sidebarTop],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(theme.palette.primary.opacity(0.35), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .frame(width: width)
        .frame(maxWidth: flexible ? .infinity : nil)
    }
}

/// 待抽位置占位卡。
struct DivineCardPlaceholder: View {
    @EnvironmentObject private var theme: ThemeStore
    let position: String
    var dense: Bool = false
    var width: CGFloat? = nil
    var flexible: Bool = false

    var body: some View {
        Color.clear
            .aspectRatio(5.0 / 8.0, contentMode: .fit)
            .overlay {
                VStack(spacing: 0) {
                    Text("✦")
                        .font(.system(size: 18))
                        .foregroundStyle(theme.palette.primary.opacity(0.5))
                    if !position.isEmpty && !dense {
                        Spacer().frame(height: 4)
                        Text(position)
                            .font(.system(size: 9))
                            .foregroundStyle(theme.palette.muted)
                            .lineLimit(1)
                        Text("待抽")
                            .font(.system(size: 8))
                            .foregroundStyle(theme.palette.muted.opacity(0.6))
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(theme.palette.primary.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.palette.primary.opacity(0.32), lineWidth: 1)
            )
            .frame(width: width)
            .frame(maxWidth: flexible ? .infinity : nil)
    }
}

/// 牌阵格子布局（对应 Android 里按 spread.cells 摆放的牌阵：行 / 列 / 旋转叠加）。
struct DivineCellBoardLayout: Layout {
    let cells: [DivineCell]
    let rows: Int
    let cols: Int
    var hSpacing: CGFloat = 4
    var vSpacing: CGFloat = 6

    private func cellWidth(_ width: CGFloat) -> CGFloat {
        max((width - CGFloat(max(cols - 1, 0)) * hSpacing) / CGFloat(max(cols, 1)), 10)
    }

    private func cellFor(_ index: Int) -> DivineCell {
        index < cells.count ? cells[index] : DivineCell(row: 0, col: index)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 300
        let cw = cellWidth(width)
        let cardW = cw * 0.88
        let rowCount = max(rows, 1)
        var rowHeights = [CGFloat](repeating: 40, count: rowCount)
        for (index, subview) in subviews.enumerated() {
            let cell = cellFor(index)
            let h = subview.sizeThatFits(ProposedViewSize(width: cardW, height: nil)).height
            if cell.row >= 0 && cell.row < rowCount {
                rowHeights[cell.row] = max(rowHeights[cell.row], h)
            }
        }
        let totalH = rowHeights.reduce(0, +) + CGFloat(max(rowCount - 1, 0)) * vSpacing
        return CGSize(width: width, height: totalH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = bounds.width
        let cw = cellWidth(width)
        let cardW = cw * 0.88
        let rowCount = max(rows, 1)
        var rowHeights = [CGFloat](repeating: 40, count: rowCount)
        var sizes: [CGSize] = []
        for (index, subview) in subviews.enumerated() {
            let cell = cellFor(index)
            let size = subview.sizeThatFits(ProposedViewSize(width: cardW, height: nil))
            sizes.append(size)
            if cell.row >= 0 && cell.row < rowCount {
                rowHeights[cell.row] = max(rowHeights[cell.row], size.height)
            }
        }
        var rowY: [CGFloat] = []
        var y = bounds.minY
        for r in 0..<rowCount {
            rowY.append(y)
            y += rowHeights[r] + vSpacing
        }
        for (index, subview) in subviews.enumerated() {
            let cell = cellFor(index)
            let col = min(max(cell.col, 0), max(cols - 1, 0))
            let row = min(max(cell.row, 0), rowCount - 1)
            let x = bounds.minX + CGFloat(col) * (cw + hSpacing) + (cw - sizes[index].width) / 2
            subview.place(
                at: CGPoint(x: x, y: rowY[row]),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: cardW, height: nil)
            )
        }
    }
}

/// 牌阵展示（根据张数与牌阵 cells 自动选择布局）。
struct DivineSpreadBoard: View {
    @EnvironmentObject private var theme: ThemeStore
    let mode: String
    let spread: DivineSpread
    let cards: [DivineDrawCard]
    var placeholderCount: Int = 0
    let onCardClick: (DivineDrawCard, String) -> Void

    var body: some View {
        let total = cards.count + max(placeholderCount, 0)
        let positions = divinePositionsFor(mode: mode, spread: spread, size: total)
        if spread.cells.isEmpty {
            emptyCellsLayout(total: total, positions: positions)
        } else {
            cellsLayout(total: total, positions: positions)
        }
    }

    @ViewBuilder
    private func cardOrPlaceholder(index: Int, positions: [String], total: Int, width: CGFloat?, flexible: Bool, compact: Bool, dense: Bool) -> some View {
        let pos = index < positions.count ? positions[index] : ""
        if index < cards.count {
            DivineCardView(
                draw: cards[index],
                position: pos,
                width: width,
                flexible: flexible,
                compact: compact,
                dense: dense,
                onClick: { onCardClick(cards[index], pos) }
            )
        } else {
            DivineCardPlaceholder(position: pos, dense: dense, width: width, flexible: flexible)
        }
    }

    @ViewBuilder
    private func emptyCellsLayout(total: Int, positions: [String]) -> some View {
        if total <= 0 {
            EmptyView()
        } else if total == 1 {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                cardOrPlaceholder(index: 0, positions: positions, total: total, width: 96, flexible: false, compact: false, dense: false)
                Spacer(minLength: 0)
            }
        } else if total == 2 {
            HStack(spacing: 10) {
                ForEach(0..<total, id: \.self) { index in
                    cardOrPlaceholder(index: index, positions: positions, total: total, width: 92, flexible: false, compact: false, dense: false)
                }
            }
            .frame(maxWidth: .infinity)
        } else if total == 3 {
            HStack(spacing: 8) {
                ForEach(0..<total, id: \.self) { index in
                    cardOrPlaceholder(index: index, positions: positions, total: total, width: 90, flexible: false, compact: true, dense: false)
                }
            }
            .frame(maxWidth: .infinity)
        } else if total <= 5 {
            HStack(spacing: 6) {
                ForEach(0..<total, id: \.self) { index in
                    cardOrPlaceholder(index: index, positions: positions, total: total, width: nil, flexible: true, compact: true, dense: total >= 5)
                }
            }
        } else {
            let cardWidth: CGFloat = total <= 7 ? 68 : 58
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(0..<total, id: \.self) { index in
                    cardOrPlaceholder(index: index, positions: positions, total: total, width: cardWidth, flexible: false, compact: true, dense: total >= 8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    @ViewBuilder
    private func cellsLayout(total: Int, positions: [String]) -> some View {
        let rowCount = (spread.cells.map { $0.row }.max() ?? 0) + 1
        let colCount = max(spread.cols, 1)
        if total > 0 {
            DivineCellBoardLayout(cells: spread.cells, rows: rowCount, cols: colCount) {
                ForEach(0..<total, id: \.self) { index in
                    let pos = index < positions.count ? positions[index] : ""
                    Group {
                        if index < cards.count {
                            DivineCardView(
                                draw: cards[index],
                                position: pos,
                                compact: true,
                                dense: total >= 8,
                                onClick: { onCardClick(cards[index], pos) }
                            )
                        } else {
                            DivineCardPlaceholder(position: pos, dense: total >= 8)
                        }
                    }
                    .rotationEffect(.degrees(spread.crossing.contains(index) ? 90 : 0))
                    .scaleEffect(spread.crossing.contains(index) ? 0.9 : 1)
                }
            }
        }
    }
}

/// 交互抽牌时的洗牌动画 + 摊开的牌堆。
struct DivineShuffleDeck: View {
    @EnvironmentObject private var theme: ThemeStore
    let deck: [DivineDrawCard]
    let onPick: (Int) -> Void

    @State private var shuffling = true
    @State private var settled = false

    private var deckMode: String {
        deck.first?.card.tarot == false ? "leno" : "tarot"
    }

    var body: some View {
        Group {
            if shuffling {
                VStack(spacing: 0) {
                    ZStack {
                        ForEach(0..<9, id: \.self) { index in
                            DivineCardBack(width: 56, height: 90, mode: deckMode)
                                .offset(
                                    x: CGFloat(index - 4) * 18 * (settled ? 0 : 1),
                                    y: CGFloat((index % 3) - 1) * 7 * (settled ? 0 : 1)
                                )
                                .rotationEffect(.degrees(Double(index - 4) * 4 * (settled ? 0 : 1)))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 94)
                    Spacer().frame(height: 6)
                    Text("正在洗牌 · 打乱牌序…")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 150)
            } else {
                VStack(spacing: 0) {
                    Text(deckMode == "leno" ? "36 张雷诺曼已摊开 · 左右滑动，点一张放进牌阵" : "78 张塔罗已摊开 · 左右滑动，点一张放进牌阵")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                        .frame(maxWidth: .infinity)
                    Spacer().frame(height: 8)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(deck.indices, id: \.self) { index in
                                DivineCardBack(width: 56, height: 90, mode: deckMode) {
                                    onPick(index)
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                }
            }
        }
        .task {
            shuffling = true
            settled = false
            try? await Task.sleep(nanoseconds: 60_000_000)
            withAnimation(.easeOut(duration: 0.9)) { settled = true }
            try? await Task.sleep(nanoseconds: 920_000_000)
            shuffling = false
        }
    }
}

// MARK: - 小按钮 / 选项

struct TargetChip: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let active: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(active ? Color.white : theme.palette.muted)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(active ? theme.palette.primary : Color.clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct DivineSegmentItem: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let active: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 13, weight: active ? .semibold : .regular))
                .foregroundStyle(active ? Color.white : theme.palette.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(active ? theme.palette.primary : Color.clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct DivineQuickButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .kerning(1)
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.35), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

struct DivineGhostButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(theme.palette.deep)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// 对应 Android ChatDivineAction（追问卡片里的小动作按钮）。
struct DivineActionButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    var primary: Bool = false
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(primary ? Color.white : theme.palette.deep)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(primary ? theme.palette.primary : theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct DivineDeckChip: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let active: Bool
    var accent: Bool = false
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(active ? Color.white : (accent ? theme.palette.deep : theme.palette.text))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    active ? theme.palette.primary : (accent ? theme.palette.soft : theme.palette.surface),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            active ? theme.palette.primary : (accent ? theme.palette.primary.opacity(0.4) : theme.palette.line),
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
    }
}

struct DivineDeckAction: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    var enabled: Bool = true
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(enabled ? theme.palette.deep : theme.palette.muted.opacity(0.55))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(enabled ? theme.palette.soft : theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct DivineActionPill: View {
    @EnvironmentObject private var theme: ThemeStore
    let icon: String
    let text: String
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            HStack(spacing: 4) {
                MaterialIcon(name: icon, size: 13)
                    .foregroundStyle(theme.palette.primary)
                Text(text)
                    .font(.system(size: 10.5))
                    .foregroundStyle(theme.palette.deep)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(theme.palette.surface.opacity(0.85), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(theme.palette.primary.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct DivineHomeEntryCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let icon: String
    let name: String
    let desc: String
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            VStack(spacing: 0) {
                MaterialIcon(name: icon, size: 26)
                    .foregroundStyle(theme.palette.primary)
                Spacer().frame(height: 8)
                Text(name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer().frame(height: 4)
                Text(desc)
                    .font(.system(size: 11.5))
                    .foregroundStyle(theme.palette.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .padding(.horizontal, 14)
            .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(theme.palette.primary.opacity(0.16), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 弹窗卡片

/// 单张牌详情弹窗（对应 Android DivineCardDetailDialog）。
struct DivineCardDetailCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let draw: DivineDrawCard
    let position: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(draw.card.name)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                Button(action: onDismiss) {
                    MaterialIcon(name: "ic_close", size: 20)
                        .foregroundStyle(theme.palette.muted)
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 12)
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                DivineCardView(draw: draw, position: position, width: 170, onClick: {})
                Spacer(minLength: 0)
            }
            Spacer().frame(height: 12)
            Text(draw.reversed ? draw.card.revT : draw.card.upT)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(7)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 解牌指令设置弹窗（对应 Android DivineInterpretInstructionDialog）。
struct DivineInterpretInstructionCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let defaultPrompt: String
    let onDismiss: () -> Void
    let onSave: (String) -> Void

    @State private var draft: String

    init(initial: String, defaultPrompt: String, onDismiss: @escaping () -> Void, onSave: @escaping (String) -> Void) {
        self.defaultPrompt = defaultPrompt
        self.onDismiss = onDismiss
        self.onSave = onSave
        _draft = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("解牌指令")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                Button(action: onDismiss) {
                    MaterialIcon(name: "ic_close", size: 20)
                        .foregroundStyle(theme.palette.muted)
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 6)
            Text("设置后，占卜模块的 AI 解牌（抽牌占卜、追问补抽、每日运势等）与占卜聊天会优先使用这里的指令；留空则使用默认指令。")
                .font(.system(size: 10.5))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 10)
            HStack {
                Text(draft.isEmpty ? "当前：默认指令" : "当前：自定义指令")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(theme.palette.primary)
                Spacer()
                Text("\(draft.count)/4000")
                    .font(.system(size: 9.5))
                    .foregroundStyle(theme.palette.muted)
            }
            Spacer().frame(height: 6)
            ZStack(alignment: .topLeading) {
                TextEditor(text: Binding(
                    get: { draft },
                    set: { draft = String($0.prefix(4000)) }
                ))
                .font(.system(size: 12.5))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(6)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                if draft.isEmpty {
                    Text("输入自定义解牌指令…\n留空保存则使用内置默认指令。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(theme.palette.muted.opacity(0.65))
                        .lineSpacing(6)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 210)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 1)
            )
            Spacer().frame(height: 8)
            HStack(spacing: 8) {
                Button {
                    draft = defaultPrompt
                } label: {
                    Text("填入默认指令")
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.palette.deep)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(theme.palette.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                Button {
                    draft = ""
                } label: {
                    Text("清空")
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.palette.muted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(theme.palette.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 12)
            HStack(spacing: 10) {
                Button(action: onDismiss) {
                    Text("取消")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.muted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(theme.palette.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                Button {
                    onSave(draft)
                } label: {
                    Text("保存")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 牌组命名弹窗（新建 / 重命名，对应 Android DivineDeckNameDialog）。
struct DivineDeckNameCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let onDismiss: () -> Void
    let onConfirm: (String) -> Void

    @State private var name: String

    init(title: String, initial: String, onDismiss: @escaping () -> Void, onConfirm: @escaping (String) -> Void) {
        self.title = title
        self.onDismiss = onDismiss
        self.onConfirm = onConfirm
        _name = State(initialValue: initial)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Spacer().frame(height: 12)
            TextField(
                "",
                text: Binding(get: { name }, set: { name = String($0.prefix(20)) }),
                prompt: Text("输入牌组名称").foregroundStyle(theme.palette.muted.opacity(0.65))
            )
            .font(.system(size: 14))
            .foregroundStyle(theme.palette.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 1)
            )
            Spacer().frame(height: 14)
            HStack(spacing: 10) {
                DivineGhostButton(text: "取消", onClick: onDismiss)
                DivineGhostButton(text: "确定") {
                    let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty { onConfirm(clean) }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
    }
}
