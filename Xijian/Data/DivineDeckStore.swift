import Foundation
import Combine
import UIKit

/// 占卜自定义牌组（移植自 Android data/DivineDeckStore.kt）。
/// 牌组元数据存 divine_decks.json；牌面 / 牌背图片存 xijian/divine_custom/<mode>/<deckId>/。
@MainActor
final class DivineDeckStore: ObservableObject {
    static let shared = DivineDeckStore()

    @Published private(set) var revision = 0

    private struct DeckFile: Codable {
        var decks: [String: [DivineDeckInfo]] = [:]
        var active: [String: String] = [:]
    }

    private var loaded = false
    private var file = DeckFile()

    private init() {}

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if let saved = LocalJSON.load("divine_decks.json", as: DeckFile.self) {
            file = saved
        }
    }

    private func persist() {
        LocalJSON.save(file, to: "divine_decks.json")
        revision += 1
    }

    private func bump() {
        revision += 1
    }

    // MARK: - 牌组管理

    func decks(_ mode: String) -> [DivineDeckInfo] {
        loadIfNeeded()
        return file.decks[mode] ?? []
    }

    func activeDeckId(_ mode: String) -> String? {
        loadIfNeeded()
        guard let id = file.active[mode] else { return nil }
        return decks(mode).contains { $0.id == id } ? id : nil
    }

    func activeDeck(_ mode: String) -> DivineDeckInfo? {
        guard let id = activeDeckId(mode) else { return nil }
        return decks(mode).first { $0.id == id }
    }

    func setActiveDeck(_ mode: String, _ id: String?) {
        loadIfNeeded()
        if let id {
            file.active[mode] = id
        } else {
            file.active.removeValue(forKey: mode)
        }
        persist()
    }

    func createDeck(_ mode: String, name: String? = nil) -> DivineDeckInfo {
        loadIfNeeded()
        var existing = file.decks[mode] ?? []
        let id = "d\(Int64(Date().timeIntervalSince1970 * 1000))_\(Int.random(in: 1000...9999))"
        let defaultName = mode == "leno" ? "雷诺曼牌组 \(existing.count + 1)" : "塔罗牌组 \(existing.count + 1)"
        let cleanName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let deck = DivineDeckInfo(id: id, name: cleanName.isEmpty ? defaultName : cleanName)
        existing.append(deck)
        file.decks[mode] = existing
        persist()
        setActiveDeck(mode, id)
        return deck
    }

    func renameDeck(_ mode: String, id: String, name: String) {
        loadIfNeeded()
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let list = decks(mode).map { item -> DivineDeckInfo in
            var copy = item
            if item.id == id { copy.name = clean }
            return copy
        }
        file.decks[mode] = list
        persist()
    }

    func deleteDeck(_ mode: String, id: String) {
        loadIfNeeded()
        let remaining = decks(mode).filter { $0.id != id }
        file.decks[mode] = remaining
        try? FileManager.default.removeItem(at: deckDir(mode, id))
        if file.active[mode] == id {
            if let first = remaining.first {
                file.active[mode] = first.id
            } else {
                file.active.removeValue(forKey: mode)
            }
        }
        persist()
    }

    // MARK: - 图片文件

    private var rootDir: URL {
        LocalJSON.directory.appendingPathComponent("divine_custom", isDirectory: true)
    }

    private func deckDir(_ mode: String, _ deckId: String) -> URL {
        rootDir
            .appendingPathComponent(mode, isDirectory: true)
            .appendingPathComponent(deckId, isDirectory: true)
    }

    private func faceURL(_ mode: String, _ deckId: String, _ index: Int) -> URL {
        deckDir(mode, deckId).appendingPathComponent("face_\(index).img")
    }

    private func backURL(_ mode: String, _ deckId: String) -> URL {
        deckDir(mode, deckId).appendingPathComponent("back.img")
    }

    private func fileExistsNonEmpty(_ url: URL) -> Bool {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else { return false }
        let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
        return size > 0
    }

    func hasFace(mode: String, deckId: String, index: Int) -> Bool {
        index >= 0 && fileExistsNonEmpty(faceURL(mode, deckId, index))
    }

    func hasBack(mode: String, deckId: String) -> Bool {
        fileExistsNonEmpty(backURL(mode, deckId))
    }

    func faceCount(mode: String, deckId: String) -> Int {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: deckDir(mode, deckId),
            includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }
        return files.filter { url in
            guard url.lastPathComponent.hasPrefix("face_") else { return false }
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return size > 0
        }.count
    }

    func importFace(mode: String, deckId: String, index: Int, data: Data) -> Bool {
        guard !AppEnvironment.isDemo else { return false }
        let url = faceURL(mode, deckId, index)
        do {
            try FileManager.default.createDirectory(at: deckDir(mode, deckId), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            bump()
            return true
        } catch {
            return false
        }
    }

    func importFaces(mode: String, deckId: String, datas: [Data], startIndex: Int, limit: Int) -> Int {
        guard !datas.isEmpty, limit > 0, !AppEnvironment.isDemo else { return 0 }
        let dir = deckDir(mode, deckId)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            return 0
        }
        var count = 0
        for (offset, data) in datas.prefix(limit).enumerated() {
            let url = faceURL(mode, deckId, startIndex + offset)
            if (try? data.write(to: url, options: .atomic)) != nil { count += 1 }
        }
        if count > 0 { bump() }
        return count
    }

    func importBack(mode: String, deckId: String, data: Data) -> Bool {
        guard !AppEnvironment.isDemo else { return false }
        let url = backURL(mode, deckId)
        do {
            try FileManager.default.createDirectory(at: deckDir(mode, deckId), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            bump()
            return true
        } catch {
            return false
        }
    }

    func removeFace(mode: String, deckId: String, index: Int) {
        try? FileManager.default.removeItem(at: faceURL(mode, deckId, index))
        bump()
    }

    func removeBack(mode: String, deckId: String) {
        try? FileManager.default.removeItem(at: backURL(mode, deckId))
        bump()
    }

    func clearFaces(mode: String, deckId: String) {
        let dir = deckDir(mode, deckId)
        if let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            for url in files where url.lastPathComponent.hasPrefix("face_") {
                try? FileManager.default.removeItem(at: url)
            }
        }
        bump()
    }

    func clearBack(mode: String, deckId: String) {
        removeBack(mode: mode, deckId: deckId)
    }

    func clearAll(mode: String, deckId: String) {
        clearFaces(mode: mode, deckId: deckId)
        clearBack(mode: mode, deckId: deckId)
    }

    // MARK: - 图片读取

    func activeFaceImage(mode: String, index: Int) -> UIImage? {
        guard let id = activeDeckId(mode), hasFace(mode: mode, deckId: id, index: index) else { return nil }
        return UIImage(contentsOfFile: faceURL(mode, id, index).path)
    }

    func activeBackImage(mode: String) -> UIImage? {
        guard let id = activeDeckId(mode), hasBack(mode: mode, deckId: id) else { return nil }
        return UIImage(contentsOfFile: backURL(mode, id).path)
    }
}
