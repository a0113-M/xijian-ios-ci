import SwiftUI

/// 居中卡片弹窗容器，对应 Android 版所有 `Dialog { Surface/Column(RoundedCornerShape(...)) }` 弹窗：
/// 半透明遮罩 + 居中白色圆角卡片（宽度约为屏宽 88%，高度随内容自适应、超过上限可滚动），点遮罩关闭。
struct CardDialogContainer<Content: View>: View {
    var maxHeight: CGFloat = 640
    var horizontalPadding: CGFloat = 24
    var cornerRadius: CGFloat = 18
    var dismissOnBackdropTap: Bool = true
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ZStack {
            Color.black.opacity(0.38)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    if dismissOnBackdropTap { onDismiss() }
                }
            ScrollView {
                content()
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(
                        GeometryReader { proxy in
                            Color.clear.preference(key: CardContentHeightKey.self, value: proxy.size.height)
                        }
                    )
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(contentHeight <= maxHeight)
            .frame(height: min(max(contentHeight, 1), maxHeight))
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(color: Color.black.opacity(0.14), radius: 18, x: 0, y: 8)
            .padding(.horizontal, horizontalPadding)
            .onPreferenceChange(CardContentHeightKey.self) { value in
                contentHeight = value
            }
        }
        .transition(.opacity)
    }
}

private struct CardContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// 贴底弹出面板容器（对应 Android 的朋友圈编辑 / 更换封面：全屏半透明遮罩 + 贴底白色面板，顶部圆角 20）。
struct BottomSheetContainer<Content: View>: View {
    var maxHeight: CGFloat = 560
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)
            ScrollView {
                content()
                    .frame(maxWidth: .infinity)
                    .background(
                        GeometryReader { proxy in
                            Color.clear.preference(key: BottomSheetContentHeightKey.self, value: proxy.size.height)
                        }
                    )
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(contentHeight <= maxHeight)
            .frame(height: min(max(contentHeight, 1), maxHeight))
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20, style: .continuous)
                    .fill(Color.white)
                    .ignoresSafeArea(edges: .bottom)
            )
            .onPreferenceChange(BottomSheetContentHeightKey.self) { value in
                contentHeight = value
            }
        }
        .transition(.opacity)
    }
}

private struct BottomSheetContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// 可缩放图片查看器（对应 Android ZoomableImageDialog）：单指缩放、放大后拖动、双击还原。
struct ZoomableImageOverlay: View {
    let path: String
    let onDismiss: () -> Void

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.opacity(0.94)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)
            if let image = ImageFiles.load(path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        SimultaneousGesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    scale = min(max(lastScale * value, 1), 4)
                                }
                                .onEnded { _ in
                                    lastScale = scale
                                    if scale <= 1.01 { reset() }
                                },
                            DragGesture()
                                .onChanged { value in
                                    if scale > 1 {
                                        offset = CGSize(
                                            width: lastOffset.width + value.translation.width,
                                            height: lastOffset.height + value.translation.height
                                        )
                                    }
                                }
                                .onEnded { _ in
                                    lastOffset = offset
                                }
                        )
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            if scale > 1 {
                                reset()
                            } else {
                                scale = 2
                                lastScale = 2
                            }
                        }
                    }
            } else {
                Text("图片不存在")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.7))
            }
            VStack {
                HStack {
                    Spacer()
                    Button(action: onDismiss) {
                        MaterialIcon(name: "ic_close", size: 18)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.black.opacity(0.35), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                Spacer()
            }
        }
    }

    private func reset() {
        scale = 1
        lastScale = 1
        offset = .zero
        lastOffset = .zero
    }
}

/// 确认弹窗卡片（标题 + 说明 + 取消 / 确认），对应 Android 版 ConfirmDialog。
struct ConfirmCardView: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let text: String
    let confirmText: String
    var danger: Bool = true
    let onConfirm: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 8)
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.muted)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 16)
            HStack(spacing: 10) {
                Button(action: onDismiss) {
                    Text("取消")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(hex: 0x666666))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color(hex: 0xF2F0F6), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
                Button(action: onConfirm) {
                    Text(confirmText)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(danger ? Color(hex: 0xE05555) : theme.palette.primary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// 以居中卡片弹窗的方式覆盖在当前页面上（替代 iOS 底部 sheet，以还原 Android 的 Dialog 样式）。
    func cardDialog<Content: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        overlay {
            if isPresented.wrappedValue {
                content()
            }
        }
    }
}
