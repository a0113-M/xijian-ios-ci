import Foundation
import Combine

/// 人物档案数据（移植自 Android 版 data/PersonaStore.kt）。
@MainActor
final class PersonaStore: ObservableObject {
    static let shared = PersonaStore()

    @Published private(set) var personas: [Persona] = []

    private let fileName = "personas.json"
    private var loaded = false

    private init() {}

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            personas = DemoData.buildPersonas()
            return
        }
        personas = LocalJSON.load(fileName, as: [Persona].self) ?? []
    }

    private func persist() {
        LocalJSON.save(personas, to: fileName)
    }

    @discardableResult
    func add(name: String) -> Persona {
        loadIfNeeded()
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let persona = Persona(
            id: ChatStore.nowMs(),
            name: clean,
            fields: ["who.nickname": clean]
        )
        personas.append(persona)
        persist()
        return persona
    }

    func update(_ id: Int64, _ transform: (inout Persona) -> Void) {
        loadIfNeeded()
        guard let index = personas.firstIndex(where: { $0.id == id }) else { return }
        transform(&personas[index])
        persist()
    }

    func delete(_ id: Int64) {
        loadIfNeeded()
        personas.removeAll { $0.id == id }
        persist()
    }

    func persona(_ id: Int64) -> Persona? {
        personas.first { $0.id == id }
    }
}
