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
