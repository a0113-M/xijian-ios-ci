import Foundation
import Combine

/// 商店数据（移植自 Android data/ShopStore.kt）：商品 / 购物车 / 送礼记录。
@MainActor
final class ShopStore: ObservableObject {
    static let shared = ShopStore()

    @Published private(set) var goods: [ShopGood] = []
    @Published private(set) var cart: [ShopCartLine] = []
    @Published private(set) var gifts: [ShopGift] = []

    private var loaded = false

    private struct FileData: Codable {
        var goods: [ShopGood]? = nil
        var cart: [ShopCartLine]? = nil
        var gifts: [ShopGift]? = nil
    }

    private init() {}

    // MARK: - 读写

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            let seed = DemoData.buildShop()
            goods = seed.goods.isEmpty ? ShopStore.defaultGoods() : seed.goods
            cart = seed.cart
            gifts = seed.gifts
            return
        }
        if let saved = LocalJSON.load("shop.json", as: FileData.self) {
            if let savedGoods = saved.goods {
                goods = savedGoods
            } else {
                goods = ShopStore.defaultGoods()
                persist()
            }
            cart = saved.cart ?? []
            gifts = saved.gifts ?? []
        } else {
            goods = ShopStore.defaultGoods()
            persist()
        }
    }

    private func persist() {
        guard !AppEnvironment.isDemo else { return }
        LocalJSON.save(FileData(goods: goods, cart: cart, gifts: gifts), to: "shop.json")
    }

    // MARK: - 商品

    func addGood(_ good: ShopGood) {
        loadIfNeeded()
        goods.append(good)
        persist()
    }

    // MARK: - 购物车

    func addToCart(_ goodId: String) {
        loadIfNeeded()
        var list = cart
        if let index = list.firstIndex(where: { $0.goodId == goodId }) {
            list[index].qty += 1
        } else {
            list.append(ShopCartLine(goodId: goodId, qty: 1))
        }
        cart = list
        persist()
    }

    func changeQty(_ goodId: String, delta: Int) {
        loadIfNeeded()
        guard let index = cart.firstIndex(where: { $0.goodId == goodId }) else { return }
        var list = cart
        let next = list[index].qty + delta
        if next <= 0 {
            list.remove(at: index)
        } else {
            list[index].qty = next
        }
        cart = list
        persist()
    }

    func removeFromCart(_ goodId: String) {
        loadIfNeeded()
        cart = cart.filter { $0.goodId != goodId }
        persist()
    }

    func saveCart(_ list: [ShopCartLine]) {
        loadIfNeeded()
        cart = list
        persist()
    }

    func cartCount() -> Int {
        loadIfNeeded()
        return cart.reduce(0) { $0 + $1.qty }
    }

    // MARK: - 送礼记录

    func addGift(_ gift: ShopGift) {
        loadIfNeeded()
        gifts.insert(gift, at: 0)
        persist()
    }

    func deleteGift(_ id: String) {
        loadIfNeeded()
        gifts.removeAll { $0.id == id }
        persist()
    }

    // MARK: - 默认商品

    static func newId() -> String {
        "gd_\(Int64(Date().timeIntervalSince1970 * 1000))_\(Int.random(in: 100000...999999))"
    }

    static func defaultGoods() -> [ShopGood] {
        let raw: [(String, String, Double, String, String, String)] = [
            ("gd_f1", "奶茶", 18.0, "food", "🧋", "香醇丝滑，甜度自选"),
            ("gd_f2", "巧克力", 128.0, "food", "🍫", "入口即化，甜在心头"),
            ("gd_f3", "蛋糕", 188.0, "food", "🎂", "新鲜现做，一口满足"),
            ("gd_f4", "冰淇淋", 15.0, "food", "🍦", "冰凉清甜，美味治愈"),
            ("gd_f5", "草莓", 45.0, "food", "🍓", "当季鲜果，酸甜多汁"),
            ("gd_f6", "火锅", 200.0, "food", "🍲", "热辣滚烫，暖心暖胃"),
            ("gd_f7", "寿司", 88.0, "food", "🍣", "新鲜现做，精致美味"),
            ("gd_cl1", "连衣裙", 399.0, "clothes", "👗", "温柔飘逸，仙气满满"),
            ("gd_cl2", "卫衣", 259.0, "clothes", "🧥", "软糯舒适，日常百搭"),
            ("gd_cl3", "毛衣", 299.0, "clothes", "🧶", "温暖亲肤，秋冬必备"),
            ("gd_cl4", "衬衫", 199.0, "clothes", "👔", "干净利落，气质加分"),
            ("gd_cl5", "帽子", 89.0, "clothes", "🧢", "遮阳凹造型两不误"),
            ("gd_cl6", "围巾", 129.0, "clothes", "🧣", "柔软保暖，冬日温柔"),
            ("gd_t1", "玩偶", 168.0, "toy", "🧸", "软乎乎，治愈陪伴"),
            ("gd_t2", "积木", 99.0, "toy", "🧱", "动手动脑，乐趣无穷"),
            ("gd_t3", "遥控车", 199.0, "toy", "🚗", "酷炫遥控，停不下来"),
            ("gd_t4", "拼图", 79.0, "toy", "🧩", "静心专注，拼出成就感"),
            ("gd_t5", "泡泡机", 39.0, "toy", "🫧", "梦幻泡泡，快乐翻倍"),
            ("gd_t6", "风筝", 49.0, "toy", "🪁", "乘风而起，放飞心情"),
            ("gd_k1", "和好券", 0.0, "coupon", "🤝", "吵架了？凭券和好如初"),
            ("gd_k2", "抱抱券", 0.0, "coupon", "🤗", "随时换取一个大大的拥抱"),
            ("gd_k3", "免生气券", 0.0, "coupon", "😌", "犯了小错，凭券免生气一次"),
            ("gd_k4", "陪伴券", 0.0, "coupon", "💑", "专属陪伴一天，随叫随到"),
            ("gd_k5", "道歉券", 0.0, "coupon", "🙏", "真诚道歉，原谅我一次"),
            ("gd_k6", "电影券", 50.0, "coupon", "🎬", "一起看场电影，浪漫一晚"),
            ("gd_s1", "口红", 299.0, "small", "💄", "显白提气色，一抹心动"),
            ("gd_s2", "香水", 520.0, "small", "🧴", "前调清新，尾调温柔"),
            ("gd_s3", "项链", 899.0, "small", "💎", "精致闪耀，倾心之选"),
            ("gd_s4", "戒指", 666.0, "small", "💍", "一生承诺，戴在指尖"),
            ("gd_s5", "发夹", 39.0, "small", "🎀", "甜美点缀，元气满满"),
            ("gd_s6", "手链", 199.0, "small", "📿", "简约精致，腕间小心机"),
            ("gd_s7", "钥匙扣", 29.0, "small", "🔑", "随身小物，可爱满分"),
            ("gd_o1", "玫瑰花", 99.0, "other", "🌹", "当季玫瑰，浪漫心意"),
            ("gd_o2", "盲盒", 69.0, "other", "🎁", "未知惊喜，拆盒上头"),
            ("gd_o3", "贺卡", 19.0, "other", "💌", "手写心意，一纸深情"),
            ("gd_o4", "门票", 399.0, "other", "🎫", "现场Live，一起嗨"),
            ("gd_o5", "机票", 999.0, "other", "✈️", "说走就走，去看世界"),
            ("gd_o6", "绿植", 79.0, "other", "🪴", "一抹新绿，治愈心情"),
            ("gd_o7", "红包", 520.0, "other", "🧧", "心意满满，红运当头")
        ]
        return raw.map { ShopGood(id: $0.0, name: $0.1, price: $0.2, cat: $0.3, emoji: $0.4, desc: $0.5) }
    }
}
