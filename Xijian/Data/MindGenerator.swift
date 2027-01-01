import Foundation

/// 联系人消息下方的「想法 / 情绪」生成规则（移植自 Android 版 MindGenerator.kt）：
/// - 每个联系人独立计时，15 分钟内最多生成一次；
/// - 是否出现按联系人设置的 thoughtProb / moodProb 概率；
/// - 池子取「想法情绪字卡」里的自定义内容，为空时回退到默认池。
enum MindGenerator {
    private static let intervalMs: Int64 = 15 * 60 * 1000

    static func generate(contactId: Int64) -> (thought: String, mood: String) {
        let probability = ProbabilityStore.shared.contact(contactId)
        let cardStore = CardStore.shared
        let thoughtPool = cardStore.mindCards(MindCardDefaults.thought).isEmpty
            ? MindCardDefaults.thoughts
            : cardStore.mindCards(MindCardDefaults.thought)
        let moodPool = cardStore.mindCards(MindCardDefaults.emotion).isEmpty
            ? MindCardDefaults.emotions
            : cardStore.mindCards(MindCardDefaults.emotion)

        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let defaults = UserDefaults.standard
        let thoughtKey = "xijian.mind.thought.\(contactId)"
        let moodKey = "xijian.mind.mood.\(contactId)"

        var thought = ""
        var mood = ""

        let lastThought = Int64(defaults.integer(forKey: thoughtKey))
        if probability.thoughtProb > 0, now - lastThought >= intervalMs,
           Double.random(in: 0..<100) < Double(probability.thoughtProb),
           let picked = thoughtPool.randomElement() {
            thought = picked
            defaults.set(Int(now), forKey: thoughtKey)
        }
        let lastMood = Int64(defaults.integer(forKey: moodKey))
        if probability.moodProb > 0, now - lastMood >= intervalMs,
           Double.random(in: 0..<100) < Double(probability.moodProb),
           let picked = moodPool.randomElement() {
            mood = picked
            defaults.set(Int(now), forKey: moodKey)
        }
        return (thought, mood)
    }
}
