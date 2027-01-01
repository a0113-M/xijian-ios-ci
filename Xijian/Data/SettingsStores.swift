import Foundation
import Combine

/// 联系人概率设置（对应 Android SettingsStore.kt 的 contact(contactId)）。阶段 1 先给默认值，阶段 4 接入设置页。
final class ProbabilityStore {
    static let shared = ProbabilityStore()
    private var overrides: [String: ContactProbability] = [:]

    private init() {
        if let saved = LocalJSON.load("probabilities.json", as: [String: ContactProbability].self) {
            overrides = saved
        }
    }

    func contact(_ contactId: Int64) -> ContactProbability {
        overrides[String(contactId)] ?? ContactProbability()
    }

    func update(_ contactId: Int64, _ value: ContactProbability) {
        overrides[String(contactId)] = value
        LocalJSON.save(overrides, to: "probabilities.json")
    }
}

/// 按联系人保存的聊天设置（Android ChatSettingsStore.kt）。
@MainActor
final class ChatSettingsStore: ObservableObject {
    static let shared = ChatSettingsStore()

    @Published private var all: [String: ChatSettings] = [:]

    private init() {
        if let saved = LocalJSON.load("chat_settings.json", as: [String: ChatSettings].self) {
            all = saved
        }
    }

    func read(_ contactId: Int64) -> ChatSettings {
        all[String(contactId)] ?? ChatSettings()
    }

    func update(_ contactId: Int64, _ settings: ChatSettings) {
        all[String(contactId)] = settings
        LocalJSON.save(all, to: "chat_settings.json")
    }

    func togglePin(_ contactId: Int64) {
        var current = read(contactId)
        current.pinned.toggle()
        update(contactId, current)
    }
}

/// 群聊成员关系（Android GroupStore.kt）。
final class GroupStore {
    static let shared = GroupStore()

    private var all: [String: [Int64]] = [:]

    private init() {
        if let saved = LocalJSON.load("groups.json", as: [String: [Int64]].self) {
            all = saved
        }
    }

    func members(of groupId: Int64) -> [Int64] {
        all[String(groupId)] ?? []
    }

    func save(_ groupId: Int64, memberIds: [Int64]) {
        var seen = Set<Int64>()
        all[String(groupId)] = memberIds.filter { seen.insert($0).inserted }
        LocalJSON.save(all, to: "groups.json")
    }

    func remove(_ groupId: Int64) {
        all.removeValue(forKey: String(groupId))
        LocalJSON.save(all, to: "groups.json")
    }
}

/// 用户自己的昵称 / 头像（Android UserProfileStore.kt）。
@MainActor
final class UserProfileStore: ObservableObject {
    static let shared = UserProfileStore()

    @Published private(set) var profile: UserProfile = UserProfile()

    private init() {
        if let saved = LocalJSON.load("profile.json", as: UserProfile.self) {
            profile = saved
        }
    }

    func read() -> UserProfile { profile }

    func save(_ value: UserProfile) {
        var clean = value
        clean.name = clean.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.name.isEmpty { clean.name = "我" }
        if clean.avatar.isEmpty { clean.avatar = String(clean.name.prefix(1)) }
        profile = clean
        LocalJSON.save(clean, to: "profile.json")
    }
}

/// 聊天顶部字卡（天气 / 时间 / 对方状态 / 空闲状态 / 心情状态）。
/// 简化版 TopBarStateStore：每个联系人首次进入时从字卡池里各抽一张并保存，时间每 60 秒刷新一次。
@MainActor
final class TopBarStore: ObservableObject {
    static let shared = TopBarStore()

    @Published private(set) var states: [String: TopBarState] = [:]
    private var loaded = false

    private init() {}

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if let saved = LocalJSON.load("topbar.json", as: [String: TopBarState].self) {
            states = saved
        }
    }

    private func persist() {
        LocalJSON.save(states, to: "topbar.json")
    }

    func ensure(_ contact: Contact) -> TopBarState {
        loadIfNeeded()
        if let existing = states[String(contact.id)] { return existing }
        let pools = CardStore.shared.topBarPools()
        func pick(_ name: String) -> String { pools[name]?.randomElement() ?? "" }
        let state = TopBarState(
            weather: pick("天气"),
            time: pick("时间"),
            status: pick("对方状态"),
            idle: pick("空闲状态"),
            mood: pick("心情状态")
        )
        states[String(contact.id)] = state
        persist()
        return state
    }

    /// 每分钟 tick 一次：刷新「时间」字卡；心情等保持不变。
    func tick(_ contact: Contact) -> TopBarState {
        loadIfNeeded()
        var state = states[String(contact.id)] ?? ensure(contact)
        let pools = CardStore.shared.topBarPools()
        if let nextTime = pools["时间"]?.randomElement(), nextTime != state.time {
            state.time = nextTime
            states[String(contact.id)] = state
            persist()
        }
        return state
    }
}
