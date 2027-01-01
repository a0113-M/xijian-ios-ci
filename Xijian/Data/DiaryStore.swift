import Foundation
import Combine

/// 日记数据（移植自 Android 版 data/DiaryStore.kt + DiaryScreen.kt 的保存逻辑 + DiaryMomentSync）。
@MainActor
final class DiaryStore: ObservableObject {
    static let shared = DiaryStore()

    @Published private(set) var entries: [DiaryEntry] = []
    @Published private(set) var categories: [String] = ["生活"]

    private struct DiaryFile: Codable {
        var entries: [DiaryEntry] = []
        var categories: [String] = ["生活"]
    }

    private let fileName = "diary.json"
    private var loaded = false

    private init() {}

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            let seed = DemoData.buildDiary()
            entries = seed.entries
            categories = seed.categories
            return
        }
        guard let file = LocalJSON.load(fileName, as: DiaryFile.self) else { return }
        entries = file.entries
        let cleanCategories = file.categories.filter { !$0.isEmpty }
        categories = cleanCategories.isEmpty ? ["生活"] : cleanCategories
    }

    private func persist() {
        LocalJSON.save(DiaryFile(entries: entries, categories: categories), to: fileName)
    }

    func sortedEntries() -> [DiaryEntry] {
        entries.sorted { $0.date > $1.date }
    }

    func entry(_ id: Int64) -> DiaryEntry? {
        entries.first { $0.id == id }
    }

    // MARK: - 增删改

    @discardableResult
    func add(content: String, category: String, visibility: String, tags: [String], images: [String]) -> DiaryEntry {
        loadIfNeeded()
        let now = ChatStore.nowMs()
        let entry = DiaryEntry(
            id: now,
            content: content,
            date: now,
            category: category,
            visibility: visibility,
            tags: tags,
            images: images
        )
        entries.insert(entry, at: 0)
        persist()
        syncMoment(entry)
        return entry
    }

    func updateEntry(_ entry: DiaryEntry) {
        loadIfNeeded()
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index] = entry
        persist()
        syncMoment(entry)
    }

    /// 详情页里的评论/点赞修改只更新日记本身（与 Android 一致，不再反向覆盖已同步的朋友圈动态）。
    func updateEntryComment(_ entryId: Int64, _ transform: (inout [DiaryComment]) -> Void) {
        guard let index = entries.firstIndex(where: { $0.id == entryId }) else { return }
        transform(&entries[index].comments)
        persist()
    }

    func toggleFavorite(_ id: Int64) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].favorite.toggle()
        persist()
    }

    func toggleVisibility(_ id: Int64) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].visibility = entries[index].visibility == "public" ? "private" : "public"
        persist()
        syncMoment(entries[index])
    }

    func delete(_ id: Int64) {
        entries.removeAll { $0.id == id }
        persist()
        MomentStore.shared.removeDiaryMoment(diaryId: id)
    }

    /// 打开日记模块时把公开日记同步进朋友圈。
    func syncPublicOnOpen() {
        loadIfNeeded()
        for entry in entries where entry.visibility == "public" {
            syncMoment(entry)
        }
    }

    private func syncMoment(_ entry: DiaryEntry) {
        MomentStore.shared.syncDiaryMoment(entry: entry, profile: UserProfileStore.shared.read())
    }

    // MARK: - 评论

    func addComment(entryId: Int64, author: String, text: String, replyTo: String = "") {
        let now = ChatStore.nowMs()
        updateEntryComment(entryId) { comments in
            comments.append(DiaryComment(author: author, text: text, date: now, id: now, replyTo: replyTo))
        }
    }

    func toggleCommentLike(entryId: Int64, index: Int) {
        updateEntryComment(entryId) { comments in
            guard comments.indices.contains(index) else { return }
            let liked = !comments[index].likedByMe
            comments[index].likedByMe = liked
            comments[index].likes = max(comments[index].likes + (liked ? 1 : -1), 0)
        }
    }

    func editComment(entryId: Int64, index: Int, text: String) {
        updateEntryComment(entryId) { comments in
            guard comments.indices.contains(index) else { return }
            comments[index].text = text
        }
    }

    func deleteComment(entryId: Int64, index: Int) {
        updateEntryComment(entryId) { comments in
            guard comments.indices.contains(index) else { return }
            comments.remove(at: index)
        }
    }

    // MARK: - 分类

    func addCategory(_ name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !categories.contains(clean) else { return }
        categories.append(clean)
        persist()
    }

    func deleteCategory(_ name: String) {
        let remaining = categories.filter { $0 != name }
        guard !remaining.isEmpty else { return }
        categories = remaining
        let fallback = remaining[0]
        for index in entries.indices where entries[index].category == name {
            entries[index].category = fallback
        }
        persist()
    }
}
