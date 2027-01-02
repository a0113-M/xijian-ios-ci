import Foundation
import Combine

/// 互动库 / 回应记录 / 触发统计（移植自 Android data/InteractionStore.kt）。
/// 默认种子 117 条（提醒 / 选项提问 / 填写提问）见 InteractionDefaults.swift。
@MainActor
final class InteractionStore: ObservableObject {
    static let shared = InteractionStore()

    @Published private(set) var items: [Interaction] = []
    @Published private(set) var responses: [InteractionResponse] = []
    @Published private(set) var usage: [InteractionUsage] = []

    private var loaded = false

    private struct FileData: Codable {
        var items: [Interaction]? = nil
        var responses: [InteractionResponse] = []
        var usage: [InteractionUsage] = []
    }

    private init() {}

    // MARK: - 读写

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            let seed = DemoData.buildInteractionDemo()
            items = interactionSeedItems
            responses = seed.responses
            usage = seed.usage
            return
        }
        if let saved = LocalJSON.load("interaction.json", as: FileData.self),
           let savedItems = saved.items,
           !savedItems.isEmpty {
            items = savedItems.map { item in
                var copy = item
                copy.options = item.options
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                if copy.kind.isEmpty { copy.kind = "choice" }
                return copy
            }
            responses = saved.responses
            usage = saved.usage
        } else {
            items = interactionSeedItems
            persist()
        }
    }

    private func persist() {
        guard !AppEnvironment.isDemo else { return }
        LocalJSON.save(FileData(items: items, responses: responses, usage: usage), to: "interaction.json")
    }

    // MARK: - 互动库

    func save(_ list: [Interaction]) {
        loadIfNeeded()
        items = list
        persist()
    }

    func add(_ item: Interaction) {
        loadIfNeeded()
        var list = items
        list.removeAll { $0.id == item.id }
        list.insert(item, at: 0)
        items = list
        persist()
    }

    func update(_ item: Interaction) {
        loadIfNeeded()
        items = items.map { $0.id == item.id ? item : $0 }
        persist()
    }

    func delete(_ id: String) {
        loadIfNeeded()
        items = items.filter { $0.id != id }
        persist()
    }

    // MARK: - 回应 / 使用统计

    func addResponse(_ response: InteractionResponse) {
        loadIfNeeded()
        var list = responses
        list.append(response)
        while list.count > 100 {
            list.removeFirst()
        }
        responses = list
        persist()
    }

    func recordUsage(contact: Contact, interaction: Interaction) {
        loadIfNeeded()
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        var list = usage
        if let index = list.firstIndex(where: { $0.contactId == contact.id && $0.interactionId == interaction.id }) {
            let old = list[index]
            list[index] = InteractionUsage(
                contactId: old.contactId,
                contactName: contact.name,
                interactionId: old.interactionId,
                title: interaction.title,
                content: interaction.content,
                kind: interaction.kind,
                count: old.count + 1,
                lastTimestamp: now
            )
        } else {
            list.append(InteractionUsage(
                contactId: contact.id,
                contactName: contact.name,
                interactionId: interaction.id,
                title: interaction.title,
                content: interaction.content,
                kind: interaction.kind,
                count: 1,
                lastTimestamp: now
            ))
        }
        usage = list
        persist()
    }

    @discardableResult
    func renameContact(contactId: Int64, newName: String) -> Bool {
        loadIfNeeded()
        let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard contactId > 0, !clean.isEmpty else { return false }
        var changed = false
        var newResponses = responses
        for index in newResponses.indices where newResponses[index].contactId == contactId && newResponses[index].contactName != clean {
            newResponses[index].contactName = clean
            changed = true
        }
        var newUsage = usage
        for index in newUsage.indices where newUsage[index].contactId == contactId && newUsage[index].contactName != clean {
            newUsage[index].contactName = clean
            changed = true
        }
        if changed {
            responses = newResponses
            usage = newUsage
            persist()
        }
        return changed
    }
}
