import SwiftUI

// MARK: - 商店（移植自 Android 版 ui/screens/LedgerShop.kt + data/ShopStore.kt）

private struct ShopCatOption: Identifiable {
    let key: String
    let label: String
    var id: String { key }
}

private let shopCats: [ShopCatOption] = [
    ShopCatOption(key: "food", label: "食物"),
    ShopCatOption(key: "clothes", label: "衣服"),
    ShopCatOption(key: "toy", label: "玩具"),
    ShopCatOption(key: "coupon", label: "卡券"),
    ShopCatOption(key: "small", label: "小物件"),
    ShopCatOption(key: "other", label: "其他")
]

private let packOptions = ["精美礼盒", "简约包装", "原样送出"]

private func shopMoney(_ value: Double) -> String {
    LedgerCalc.formatMoney(value)
}

private func shopPrice(_ price: Double) -> String {
    price.truncatingRemainder(dividingBy: 1.0) == 0.0 ? String(Int(price)) : String(format: "%.2f", price)
}

private func shopColor(_ index: Int, palette: AzikaPalette) -> Color {
    let colors: [Color] = [
        palette.accent,
        palette.primary,
        Color(hex: 0x4AA8D8),
        Color(hex: 0x6DBF9C),
        Color(hex: 0xD49A6A),
        Color(hex: 0xF08A5D)
    ]
    let count = colors.count
    return colors[((index % count) + count) % count]
}

private struct ShopDeepButtonStyle: ViewModifier {
    @EnvironmentObject private var theme: ThemeStore

    func body(content: Content) -> some View {
        content.background(
            LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }
}

// MARK: - 主页面里的商店入口

struct LedgerShopEntry: View {
    @EnvironmentObject private var theme: ThemeStore
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            HStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.22))
                        .frame(width: 40, height: 40)
                    MaterialIcon(name: "ic_shopping_cart", size: 22)
                        .foregroundStyle(.white)
                }
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 0) {
                    Text("商店")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                    Text("挑选礼物送给喜欢的人叭~")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                MaterialIcon(name: "ic_chevron_right", size: 18)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                LinearGradient(colors: [theme.palette.primary, theme.palette.accent], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }
}

// MARK: - 商店页

struct LedgerShopPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var shopStore = ShopStore.shared
    @ObservedObject private var ledgerStore = LedgerStore.shared

    let contacts: [Contact]
    let onBack: () -> Void

    @State private var loaded = false
    @State private var appliedDemo = false
    @State private var toastText: String?
    @State private var selectedCat = "food"
    @State private var showAddGood = false
    @State private var showCart = false
    @State private var showGifts = false
    @State private var showReceive = false
    @State private var showGiftSheet = false
    @State private var giftItems: [ShopGiftItem] = []
    @State private var giftFromCart = false

    private var goods: [ShopGood] { shopStore.goods }
    private var cart: [ShopCartLine] { shopStore.cart }
    private var gifts: [ShopGift] { shopStore.gifts }

    private var filtered: [ShopGood] {
        goods.filter { ($0.cat.isEmpty ? "other" : $0.cat) == selectedCat }
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                categoryRow
                if filtered.isEmpty {
                    VStack(spacing: 0) {
                        Spacer().frame(height: 70)
                        MaterialIcon(name: "ic_shopping_cart", size: 48)
                            .foregroundStyle(theme.palette.primary.opacity(0.3))
                        Spacer().frame(height: 12)
                        Text("商店空空如也，点右上「添加商品」上架第一件礼物吧")
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: 0xBBBBBB))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(filtered) { good in
                                ShopGoodCard(
                                    good: good,
                                    index: goods.firstIndex(where: { $0.id == good.id }) ?? 0,
                                    onAddCart: {
                                        shopStore.addToCart(good.id)
                                        showToast("已加入购物车")
                                    },
                                    onBuy: {
                                        giftItems = [ShopGiftItem(name: good.name, price: good.price, qty: 1)]
                                        giftFromCart = false
                                        showGiftSheet = true
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 2)
                        .padding(.bottom, 24)
                    }
                    .scrollIndicators(.hidden)
                }
            }

            if showAddGood {
                ShopAddGoodSheet(
                    onDismiss: { showAddGood = false },
                    onSave: { good in
                        shopStore.addGood(good)
                        selectedCat = good.cat
                        showAddGood = false
                        showToast("商品已上架")
                    }
                )
                .zIndex(2)
            }

            if showCart {
                ShopCartSheet(
                    store: shopStore,
                    goods: goods,
                    onDismiss: { showCart = false },
                    onPack: { items in
                        showCart = false
                        giftItems = items
                        giftFromCart = true
                        showGiftSheet = true
                    }
                )
                .zIndex(3)
            }

            if showGiftSheet {
                ShopGiftSheet(
                    items: giftItems,
                    contacts: contacts,
                    onDismiss: {
                        showGiftSheet = false
                        giftItems = []
                        giftFromCart = false
                    },
                    onConfirm: { contactName, note, pack in
                        let total = LedgerCalc.round2(giftItems.reduce(0.0) { $0 + $1.price * Double($1.qty) })
                        shopStore.addGift(ShopGift(
                            id: ShopStore.newId(),
                            direction: "sent",
                            toContact: contactName,
                            items: giftItems,
                            total: total,
                            note: note,
                            pack: pack,
                            ts: Int64(Date().timeIntervalSince1970 * 1000)
                        ))
                        var books = ledgerStore.books
                        if let index = books.firstIndex(where: { $0.isContact && $0.contactName == contactName }) {
                            books[index].balance = LedgerCalc.round2(books[index].balance - total)
                            ledgerStore.saveBooks(books)
                        }
                        if giftFromCart { shopStore.saveCart([]) }
                        showGiftSheet = false
                        giftItems = []
                        giftFromCart = false
                        showToast("礼物已送出")
                    }
                )
                .zIndex(4)
            }

            if showGifts {
                ShopGiftListSheet(
                    gifts: gifts,
                    onDismiss: { showGifts = false },
                    onReceive: {
                        showGifts = false
                        showReceive = true
                    },
                    onDelete: { gift in
                        shopStore.deleteGift(gift.id)
                    }
                )
                .zIndex(2)
            }

            if showReceive {
                ShopReceiveSheet(
                    contacts: contacts,
                    onDismiss: { showReceive = false },
                    onSave: { contactName, content, amount, note in
                        shopStore.addGift(ShopGift(
                            id: ShopStore.newId(),
                            direction: "received",
                            fromContact: contactName,
                            content: content,
                            total: amount,
                            note: note,
                            ts: Int64(Date().timeIntervalSince1970 * 1000)
                        ))
                        showReceive = false
                        showToast("收礼已记录")
                    }
                )
                .zIndex(2)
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
                shopStore.loadIfNeeded()
                ledgerStore.loadIfNeeded()
            }
            if !appliedDemo {
                appliedDemo = true
                switch AppEnvironment.demoMode {
                case "ledger-shop-add":
                    showAddGood = true
                case "ledger-shop-cart":
                    showCart = true
                case "ledger-shop-gifts":
                    showGifts = true
                case "ledger-shop-gift":
                    giftItems = [
                        ShopGiftItem(name: "奶茶", price: 18.0, qty: 2),
                        ShopGiftItem(name: "蛋糕", price: 188.0, qty: 1)
                    ]
                    giftFromCart = false
                    showGiftSheet = true
                case "ledger-shop-receive":
                    showReceive = true
                default:
                    break
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Button(action: onBack) {
                MaterialIcon(name: "ic_chevron_left", size: 23)
                    .foregroundStyle(Color(hex: 0x333333))
                    .frame(width: 30, height: 36, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text("商店")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color(hex: 0x333333))
                .lineLimit(1)
            Spacer(minLength: 0)
            ShopHeaderButton(text: "＋ 添加商品") { showAddGood = true }
            Spacer().frame(width: 6)
            ShopHeaderButton(text: "送礼记录") { showGifts = true }
            Spacer().frame(width: 6)
            Button {
                showCart = true
            } label: {
                HStack(spacing: 3) {
                    MaterialIcon(name: "ic_shopping_cart", size: 16)
                        .foregroundStyle(Color(hex: 0xF76D8D))
                    let count = cart.reduce(0) { $0 + $1.qty }
                    if count > 0 {
                        Text("\(count)")
                            .font(.system(size: 11))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color(hex: 0xF76D8D), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var categoryRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(shopCats) { cat in
                    let active = cat.key == selectedCat
                    Button {
                        selectedCat = cat.key
                    } label: {
                        Text(cat.label)
                            .font(.system(size: 13))
                            .foregroundStyle(active ? Color.white : Color(hex: 0x888888))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(active ? theme.palette.primary : theme.palette.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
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

private struct ShopHeaderButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(theme.palette.primary)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct ShopGoodCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let good: ShopGood
    let index: Int
    let onAddCart: () -> Void
    let onBuy: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                (good.emoji.isEmpty ? shopColor(index, palette: theme.palette) : theme.palette.bg)
                Text(good.emoji.isEmpty ? String(good.name.prefix(1)) : good.emoji)
                    .font(.system(size: good.emoji.isEmpty ? 42 : 54, weight: .bold))
                    .foregroundStyle(good.emoji.isEmpty ? Color.white : Color.primary)
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .clipped()

            VStack(alignment: .leading, spacing: 0) {
                Text(good.name)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color(hex: 0x333333))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if !good.desc.isEmpty {
                    Text(good.desc)
                        .font(.system(size: 12))
                        .foregroundStyle(Color(hex: 0x999999))
                        .lineSpacing(2)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer().frame(height: 2)
                Text("¥\(shopPrice(good.price))")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer().frame(height: 4)
                HStack(spacing: 8) {
                    Button(action: onAddCart) {
                        Text("加购物车")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0xF76D8D))
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .background(Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    Button(action: onBuy) {
                        Text("立即购买")
                            .font(.system(size: 12))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .background(
                                LinearGradient(colors: [theme.palette.primary, theme.palette.accent], startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 9)
            .padding(.bottom, 11)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - 添加商品

private struct ShopAddGoodSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    let onDismiss: () -> Void
    let onSave: (ShopGood) -> Void

    @State private var name = ""
    @State private var priceText = ""
    @State private var cat = "other"
    @State private var emoji = ""
    @State private var desc = ""

    var body: some View {
        LedgerBottomSheet(onDismiss: onDismiss) {
            HStack {
                Text("添加商品")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                LedgerSheetCloseButton(onDismiss: onDismiss)
            }
            Spacer().frame(height: 12)
            LedgerLabeledInput(label: "商品名称", value: $name, placeholder: "如：一束玫瑰花", maxLength: 16)
            Spacer().frame(height: 12)
            LedgerLabeledInput(label: "价格（元）", value: $priceText, placeholder: "0.00", maxLength: 12, numeric: true)
            Spacer().frame(height: 12)
            Text("分类")
                .font(.system(size: 13))
                .foregroundStyle(Color(hex: 0x888888))
            Spacer().frame(height: 6)
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(shopCats) { item in
                    let active = item.key == cat
                    Button {
                        cat = item.key
                    } label: {
                        Text(item.label)
                            .font(.system(size: 13))
                            .foregroundStyle(active ? Color.white : Color(hex: 0xF76D8D))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(active ? theme.palette.primary : Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(active ? theme.palette.primary : Color(hex: 0xF5D4DF), lineWidth: 1.5)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer().frame(height: 12)
            LedgerLabeledInput(label: "图标 emoji（可选，不填用首字）", value: $emoji, placeholder: "如 🌹", maxLength: 4)
            Spacer().frame(height: 12)
            LedgerLabeledInput(label: "商品描述（可选）", value: $desc, placeholder: "一句话描述，如：当季玫瑰，浪漫心意", maxLength: 40)
            Spacer().frame(height: 14)
            Button {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    onSave(ShopGood(
                        id: ShopStore.newId(),
                        name: trimmed,
                        price: LedgerCalc.round2(Double(priceText) ?? 0.0),
                        cat: cat,
                        emoji: emoji.trimmingCharacters(in: .whitespacesAndNewlines),
                        desc: desc.trimmingCharacters(in: .whitespacesAndNewlines)
                    ))
                }
            } label: {
                Text("保存")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .modifier(ShopDeepButtonStyle())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - 购物车

private struct ShopCartSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject var store: ShopStore
    let goods: [ShopGood]
    let onDismiss: () -> Void
    let onPack: ([ShopGiftItem]) -> Void

    private var lines: [(good: ShopGood, qty: Int)] {
        store.cart.compactMap { line in
            guard let good = goods.first(where: { $0.id == line.goodId }) else { return nil }
            return (good, line.qty)
        }
    }

    var body: some View {
        let currentLines = lines
        let total = LedgerCalc.round2(currentLines.reduce(0.0) { $0 + $1.good.price * Double($1.qty) })
        LedgerBottomSheet(onDismiss: onDismiss) {
            HStack {
                Text("购物车")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                LedgerSheetCloseButton(onDismiss: onDismiss)
            }
            Spacer().frame(height: 8)
            if currentLines.isEmpty {
                Text("购物车空空的")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0x999999))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                ForEach(Array(currentLines.enumerated()), id: \.offset) { _, line in
                    let good = line.good
                    let qty = line.qty
                    let goodIndex = goods.firstIndex(where: { $0.id == good.id }) ?? 0
                    HStack(spacing: 0) {
                        ZStack {
                            Circle().fill(shopColor(goodIndex, palette: theme.palette))
                            Text(good.emoji.isEmpty ? String(good.name.prefix(1)) : good.emoji)
                                .font(.system(size: good.emoji.isEmpty ? 16 : 20, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(width: 38, height: 38)
                        Spacer().frame(width: 10)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(good.name)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color(hex: 0x333333))
                            Text("¥\(shopMoney(good.price))")
                                .font(.system(size: 13))
                                .foregroundStyle(Color(hex: 0xE05555))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 0) {
                            ShopQtyButton(text: "−") {
                                store.changeQty(good.id, delta: -1)
                            }
                            Text("\(qty)")
                                .font(.system(size: 14))
                                .foregroundStyle(Color(hex: 0x333333))
                                .frame(width: 24)
                                .multilineTextAlignment(.center)
                            ShopQtyButton(text: "＋") {
                                store.changeQty(good.id, delta: 1)
                            }
                            Spacer().frame(width: 6)
                            Button {
                                store.removeFromCart(good.id)
                            } label: {
                                Text("✕")
                                    .font(.system(size: 16))
                                    .foregroundStyle(Color(hex: 0xBBBBBB))
                                    .padding(.horizontal, 3)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 10)
                }
            }
            Spacer().frame(height: 8)
            Rectangle()
                .fill(theme.palette.line)
                .frame(height: 1)
            Spacer().frame(height: 12)
            HStack {
                Text("合计")
                    .font(.system(size: 15))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                Text("¥\(shopMoney(total))")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color(hex: 0xE05555))
            }
            Spacer().frame(height: 12)
            Button {
                let items = currentLines.map { ShopGiftItem(name: $0.good.name, price: $0.good.price, qty: $0.qty) }
                if !items.isEmpty { onPack(items) }
            } label: {
                Text("打包送出")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .modifier(ShopDeepButtonStyle())
            }
            .buttonStyle(.plain)
        }
    }
}

private struct ShopQtyButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Color(hex: 0x666666))
                .frame(width: 24, height: 24)
                .background(theme.palette.surface, in: Circle())
                .overlay(Circle().stroke(theme.palette.purpleMuted, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 送出礼物

private struct ShopGiftSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    let items: [ShopGiftItem]
    let contacts: [Contact]
    let onDismiss: () -> Void
    let onConfirm: (String, String, String) -> Void

    @State private var contactName = ""
    @State private var note = ""
    @State private var pack = packOptions.first ?? "精美礼盒"
    @State private var hint: String?

    private var total: Double {
        LedgerCalc.round2(items.reduce(0.0) { $0 + $1.price * Double($1.qty) })
    }

    var body: some View {
        ZStack {
            LedgerBottomSheet(onDismiss: onDismiss) {
                HStack {
                    Text("送出礼物")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x333333))
                    Spacer()
                    LedgerSheetCloseButton(onDismiss: onDismiss)
                }
                Spacer().frame(height: 12)
                Text("送给谁")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0x888888))
                Spacer().frame(height: 6)
                if contacts.isEmpty {
                    Text("暂无联系人，先去添加联系人账本吧")
                        .font(.system(size: 12))
                        .foregroundStyle(Color(hex: 0x999999))
                } else {
                    FlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(contacts) { contact in
                            let active = contact.name == contactName
                            Button {
                                contactName = contact.name
                            } label: {
                                Text(contact.name)
                                    .font(.system(size: 13))
                                    .foregroundStyle(active ? Color.white : Color(hex: 0xF76D8D))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(active ? theme.palette.primary : Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(active ? theme.palette.primary : Color(hex: 0xF5D4DF), lineWidth: 1.5)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Spacer().frame(height: 12)
                LedgerLabeledInput(label: "礼物备注（可选）", value: $note, placeholder: "写一句想对 TA 说的话…", maxLength: 40)
                Spacer().frame(height: 12)
                Text("打包方式")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0x888888))
                Spacer().frame(height: 6)
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(packOptions, id: \.self) { option in
                        let active = option == pack
                        Button {
                            pack = option
                        } label: {
                            Text(option)
                                .font(.system(size: 13))
                                .foregroundStyle(active ? Color.white : Color(hex: 0xF76D8D))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(active ? theme.palette.primary : Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(active ? theme.palette.primary : Color(hex: 0xF5D4DF), lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer().frame(height: 12)
                HStack {
                    Text("礼物合计")
                        .font(.system(size: 15))
                        .foregroundStyle(Color(hex: 0x333333))
                    Spacer()
                    Text("¥\(shopMoney(total))")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color(hex: 0xE05555))
                }
                Spacer().frame(height: 12)
                Button {
                    if contactName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        showHint("请选择送给谁")
                    } else if items.isEmpty {
                        onDismiss()
                    } else {
                        onConfirm(contactName, note.trimmingCharacters(in: .whitespacesAndNewlines), pack)
                    }
                } label: {
                    Text("确认送出")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .modifier(ShopDeepButtonStyle())
                }
                .buttonStyle(.plain)
            }
            if let hint {
                VStack {
                    Spacer()
                    Text(hint)
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.72), in: Capsule())
                        .padding(.bottom, 80)
                }
                .zIndex(2)
                .allowsHitTesting(false)
            }
        }
    }

    private func showHint(_ text: String) {
        hint = text
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if hint == text { hint = nil }
        }
    }
}

// MARK: - 送礼记录

private struct ShopGiftListSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    let gifts: [ShopGift]
    let onDismiss: () -> Void
    let onReceive: () -> Void
    let onDelete: (ShopGift) -> Void

    var body: some View {
        LedgerBottomSheet(onDismiss: onDismiss) {
            HStack(spacing: 6) {
                Text("送礼记录")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                Button(action: onReceive) {
                    Text("＋ 收礼")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.palette.primary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                LedgerSheetCloseButton(onDismiss: onDismiss)
            }
            Spacer().frame(height: 8)
            if gifts.isEmpty {
                Text("还没有送礼或收礼记录呢")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0x999999))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                ForEach(gifts) { gift in
                    let received = gift.direction == "received"
                    HStack(alignment: .top, spacing: 0) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(received ? "来自 \(gift.fromContact)" : "送给 \(gift.toContact)")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color(hex: 0x333333))
                            Spacer().frame(height: 3)
                            Text(received ? gift.content : gift.items.map { "\($0.name)×\($0.qty)" }.joined(separator: "、"))
                                .font(.system(size: 13))
                                .foregroundStyle(Color(hex: 0x777777))
                                .multilineTextAlignment(.leading)
                            if !gift.note.isEmpty {
                                Spacer().frame(height: 3)
                                Text("“\(gift.note)”")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Color(hex: 0xB0788C))
                            }
                            if !received && !gift.pack.isEmpty {
                                Spacer().frame(height: 5)
                                Text(gift.pack)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color(hex: 0xF76D8D))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if gift.total > 0 {
                            Text("¥\(shopMoney(gift.total))")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Color(hex: 0xE05555))
                        }
                        Spacer().frame(width: 8)
                        Button {
                            onDelete(gift)
                        } label: {
                            Text("✕")
                                .font(.system(size: 16))
                                .foregroundStyle(Color(hex: 0xBBBBBB))
                                .padding(2)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 0.5)
                    )
                    .padding(.bottom, 10)
                }
            }
        }
    }
}

// MARK: - 收到礼物

private struct ShopReceiveSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    let contacts: [Contact]
    let onDismiss: () -> Void
    let onSave: (String, String, Double, String) -> Void

    @State private var contactName = ""
    @State private var content = ""
    @State private var amountText = ""
    @State private var note = ""
    @State private var hint: String?

    var body: some View {
        ZStack {
            LedgerBottomSheet(onDismiss: onDismiss) {
                HStack {
                    Text("收到礼物")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x333333))
                    Spacer()
                    LedgerSheetCloseButton(onDismiss: onDismiss)
                }
                Spacer().frame(height: 12)
                Text("谁送的")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0x888888))
                Spacer().frame(height: 6)
                if contacts.isEmpty {
                    Text("暂无联系人，先去添加联系人账本吧")
                        .font(.system(size: 12))
                        .foregroundStyle(Color(hex: 0x999999))
                } else {
                    FlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(contacts) { contact in
                            let active = contact.name == contactName
                            Button {
                                contactName = contact.name
                            } label: {
                                Text(contact.name)
                                    .font(.system(size: 13))
                                    .foregroundStyle(active ? Color.white : Color(hex: 0xF76D8D))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(active ? theme.palette.primary : Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(active ? theme.palette.primary : Color(hex: 0xF5D4DF), lineWidth: 1.5)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Spacer().frame(height: 12)
                LedgerLabeledInput(label: "礼物内容", value: $content, placeholder: "如：一束玫瑰花", maxLength: 30)
                Spacer().frame(height: 12)
                LedgerLabeledInput(label: "价值（元，可选）", value: $amountText, placeholder: "0", maxLength: 12, numeric: true)
                Spacer().frame(height: 12)
                LedgerLabeledInput(label: "备注（可选）", value: $note, placeholder: "写一句对方说的话…", maxLength: 40)
                Spacer().frame(height: 14)
                Button {
                    if contactName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        showHint("请选择谁送的")
                    } else if content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        showHint("请填写礼物内容")
                    } else {
                        onSave(
                            contactName,
                            content.trimmingCharacters(in: .whitespacesAndNewlines),
                            LedgerCalc.round2(Double(amountText) ?? 0.0),
                            note.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                    }
                } label: {
                    Text("保存记录")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .modifier(ShopDeepButtonStyle())
                }
                .buttonStyle(.plain)
            }
            if let hint {
                VStack {
                    Spacer()
                    Text(hint)
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.72), in: Capsule())
                        .padding(.bottom, 80)
                }
                .zIndex(2)
                .allowsHitTesting(false)
            }
        }
    }

    private func showHint(_ text: String) {
        hint = text
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if hint == text { hint = nil }
        }
    }
}
