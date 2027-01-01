import Foundation
import Combine

/// 朋友圈数据与逻辑（移植自 Android 版 data/MomentStore.kt + MomentsScreen.kt 里的状态逻辑）。
@MainActor
final class MomentStore: ObservableObject {
    static let shared = MomentStore()

    @Published private(set) var moments: [Moment] = []
    @Published private(set) var coverBg: String = ""

    private struct MomentFile: Codable {
        var moments: [Moment] = []
        var coverBg: String = ""
        var lastAutoAt: Int64 = 0
        var lastInteractAt: Int64 = 0
    }

    private let fileName = "moments.json"
    private var lastAutoAt: Int64 = 0
    private var lastInteractAt: Int64 = 0
    private var loaded = false

    private init() {}

    // MARK: - 读写

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        if AppEnvironment.isDemo {
            moments = DemoData.buildMoments()
            return
        }
        guard let file = LocalJSON.load(fileName, as: MomentFile.self) else { return }
        moments = file.moments
        coverBg = file.coverBg
        lastAutoAt = file.lastAutoAt
        lastInteractAt = file.lastInteractAt
    }

    private func persist() {
        LocalJSON.save(
            MomentFile(moments: moments, coverBg: coverBg, lastAutoAt: lastAutoAt, lastInteractAt: lastInteractAt),
            to: fileName
        )
    }

    func sortedMoments() -> [Moment] {
        moments.sorted { ($0.createdAt > 0 ? $0.createdAt : $0.id) > ($1.createdAt > 0 ? $1.createdAt : $1.id) }
    }

    func moment(_ id: Int64) -> Moment? {
        moments.first { $0.id == id }
    }

    static func isMine(_ moment: Moment, myName: String) -> Bool {
        if moment.isContactPost { return false }
        return moment.name == "我" || moment.name == myName || moment.name.isEmpty
    }

    // MARK: - 发布 / 编辑 / 删除

    @discardableResult
    func publish(text: String, images: [String], profile: UserProfile) -> Moment? {
        loadIfNeeded()
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty && images.isEmpty { return nil }
        let myName = profile.name.isEmpty ? "我" : profile.name
        let now = ChatStore.nowMs()
        let moment = Moment(
            id: now,
            name: myName,
            text: clean,
            time: "刚刚",
            avatar: profile.avatar.isEmpty ? String(myName.prefix(1)) : profile.avatar,
            images: images,
            avatarImage: profile.avatarImage,
            createdAt: now,
            isContactPost: false
        )
        moments.insert(moment, at: 0)
        persist()
        return moment
    }

    func update(_ id: Int64, _ transform: (inout Moment) -> Void) {
        loadIfNeeded()
        guard let index = moments.firstIndex(where: { $0.id == id }) else { return }
        transform(&moments[index])
        persist()
    }

    func toggleLike(_ id: Int64, myName: String) {
        loadIfNeeded()
        guard let index = moments.firstIndex(where: { $0.id == id }) else { return }
        var moment = moments[index]
        var names = moment.likeNames
        let liked = names.contains(myName)
        if liked {
            names.removeAll { $0 == myName }
        } else {
            names.append(myName)
        }
        let newLikes = liked
            ? max(moment.likes - 1, names.count)
            : max(moment.likes + 1, names.count)
        moment.likeNames = names
        moment.likedByMe = !liked
        moment.likes = newLikes
        moments[index] = moment
        persist()
    }

    func addLike(_ id: Int64, name: String) {
        loadIfNeeded()
        guard let index = moments.firstIndex(where: { $0.id == id }) else { return }
        if moments[index].likeNames.contains(name) { return }
        moments[index].likeNames.append(name)
        moments[index].likes += 1
        persist()
    }

    func addComment(_ id: Int64, author: String, text: String, replyTo: String = "") {
        loadIfNeeded()
        guard let index = moments.firstIndex(where: { $0.id == id }) else { return }
        moments[index].comments.append(
            MomentComment(author: author, text: text, replyTo: replyTo, createdAt: ChatStore.nowMs())
        )
        persist()
    }

    func delete(_ id: Int64) {
        loadIfNeeded()
        guard let moment = moments.first(where: { $0.id == id }) else { return }
        moment.images.forEach { ImageFiles.delete($0) }
        moments.removeAll { $0.id == id }
        persist()
    }

    func clearAuthor(_ author: String, myName: String) {
        loadIfNeeded()
        let targets = moments.filter { $0.name == author && !Self.isMine($0, myName: myName) }
        targets.forEach { moment in moment.images.forEach { ImageFiles.delete($0) } }
        moments.removeAll { $0.name == author && !Self.isMine($0, myName: myName) }
        persist()
    }

    func setCover(_ path: String) {
        loadIfNeeded()
        let old = coverBg
        coverBg = path
        if !old.isEmpty && old != path { ImageFiles.delete(old) }
        persist()
    }

    func resetCover() {
        loadIfNeeded()
        if !coverBg.isEmpty { ImageFiles.delete(coverBg) }
        coverBg = ""
        persist()
    }

    // MARK: - 日记 → 朋友圈 同步（对应 Android DiaryMomentSync.kt）

    func syncDiaryMoment(entry: DiaryEntry, profile: UserProfile) {
        loadIfNeeded()
        let diaryIndex = moments.firstIndex { $0.isDiary && $0.diaryId == entry.id }
        let legacyIndex = diaryIndex == nil ? moments.firstIndex { !$0.isDiary && $0.id == entry.id } : nil
        let index = diaryIndex ?? legacyIndex
        if entry.visibility != "public" {
            if let index {
                moments.remove(at: index)
                persist()
            }
            return
        }
        let existing = index.map { moments[$0] }
        let momentId: Int64
        if let existing {
            momentId = existing.id
        } else {
            var candidate = entry.id
            if moments.contains(where: { $0.id == candidate }) {
                candidate = ChatStore.nowMs()
                while moments.contains(where: { $0.id == candidate }) { candidate += 1 }
            }
            momentId = candidate
        }
        let myName = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = myName.isEmpty ? "我" : myName
        let mood = Moment(
            id: momentId,
            name: name,
            text: entry.content,
            time: existing?.time ?? "刚刚",
            avatar: profile.avatar.isEmpty ? "我" : profile.avatar,
            likes: existing?.likes ?? entry.likes,
            likedByMe: existing?.likedByMe ?? entry.liked,
            comments: existing?.comments ?? entry.comments.map {
                MomentComment(author: $0.author, text: $0.text, replyTo: $0.replyTo, createdAt: $0.date)
            },
            images: entry.images,
            avatarImage: profile.avatarImage,
            createdAt: existing?.createdAt ?? ChatStore.nowMs(),
            likeNames: existing?.likeNames ?? [],
            isDiary: true,
            diaryId: entry.id
        )
        if let index {
            moments[index] = mood
        } else {
            moments.insert(mood, at: 0)
        }
        persist()
    }

    func removeDiaryMoment(diaryId: Int64) {
        loadIfNeeded()
        let before = moments.count
        moments.removeAll { ($0.isDiary && $0.diaryId == diaryId) || (!$0.isDiary && $0.id == diaryId) }
        if moments.count != before { persist() }
    }

    // MARK: - 发布后联系人陆续点赞 / 评论（含兜底）

    private struct ReactionResult: Sendable {
        var liked: Bool
        var commented: Bool
    }

    func scheduleReactions(momentId: Int64, contacts: [Contact]) {
        let persons = contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" }
        guard !persons.isEmpty else { return }
        Task { [weak self] in
            guard let self else { return }
            let results = await withTaskGroup(of: ReactionResult.self) { group -> [ReactionResult] in
                for person in persons {
                    group.addTask { [weak self] in
                        let probability = await MainActor.run { ProbabilityStore.shared.contact(person.id) }
                        var liked = false
                        var commented = false
                        let likeIntent = await MainActor.run { Double.random(in: 0..<100) < Double(probability.likeMomentProb) }
                        let likeDelay = Int64.random(in: 2000...5000)
                        if likeIntent {
                            try? await Task.sleep(nanoseconds: UInt64(likeDelay) * 1_000_000)
                            await self?.addLike(momentId, name: person.name)
                            liked = true
                        }
                        let commentIntent = await MainActor.run { Double.random(in: 0..<100) < Double(probability.replyMomentProb) }
                        if commentIntent {
                            let commentDelay = Int64.random(in: 5000...10000)
                            let remain = commentDelay - (liked ? likeDelay : 0)
                            if remain > 0 { try? await Task.sleep(nanoseconds: UInt64(remain) * 1_000_000) }
                            let card = await MainActor.run {
                                CardStore.shared.randomCardText(contactName: person.name, messageCardProb: probability.messageCardProb)
                            }
                            if !card.isEmpty {
                                await self?.addComment(momentId, author: person.name, text: card)
                                commented = true
                            }
                        }
                        return ReactionResult(liked: liked, commented: commented)
                    }
                }
                var collected: [ReactionResult] = []
                for await result in group { collected.append(result) }
                return collected
            }
            let anyLike = results.contains { $0.liked }
            let anyComment = results.contains { $0.commented }
            if !anyLike, let person = persons.randomElement() {
                self.addLike(momentId, name: person.name)
            }
            if !anyComment, let person = persons.randomElement() {
                let probability = ProbabilityStore.shared.contact(person.id)
                let card = CardStore.shared.randomCardText(contactName: person.name, messageCardProb: probability.messageCardProb)
                if !card.isEmpty {
                    self.addComment(momentId, author: person.name, text: card)
                }
            }
        }
    }

    // MARK: - 后台自动行为：随机发朋友圈 / 点赞评论（对应 maybeGenerate / maybeInteract）

    func autoTick(contacts: [Contact]) {
        loadIfNeeded()
        if AppEnvironment.isDemo { return }
        let now = ChatStore.nowMs()
        let persons = contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" }
        guard !persons.isEmpty else { return }

        // 随机联系人发一条朋友圈
        if let sender = persons.randomElement() {
            let probability = ProbabilityStore.shared.contact(sender.id)
            let interval = Int64(probability.momentInterval) * 60 * 1000
            if now - lastAutoAt >= interval {
                lastAutoAt = now
                persist()
                if Double.random(in: 0..<100) < Double(probability.momentProb) {
                    let card = CardStore.shared.randomCardText(contactName: sender.name)
                    if !card.isEmpty {
                        var moment = Moment(
                            id: now,
                            name: sender.name,
                            text: card,
                            time: "刚刚",
                            avatar: sender.avatar,
                            createdAt: now,
                            isContactPost: true
                        )
                        moment.avatarImage = sender.avatarImage
                        moments.insert(moment, at: 0)
                        persist()
                    }
                }
            }
        }

        // 随机联系人给已有动态点赞 / 评论
        if now - lastInteractAt >= 10 * 60 * 1000 {
            lastInteractAt = now
            persist()
            guard Double.random(in: 0..<1) < 0.7, !moments.isEmpty, let contact = persons.randomElement() else { return }
            let probability = ProbabilityStore.shared.contact(contact.id)
            let index = Int.random(in: 0..<moments.count)
            var moment = moments[index]
            var changed = false
            if Double.random(in: 0..<100) < Double(probability.likeMomentProb), !moment.likeNames.contains(contact.name) {
                moment.likeNames.append(contact.name)
                moment.likes += 1
                changed = true
            }
            if Double.random(in: 0..<100) < Double(probability.replyMomentProb) {
                let card = CardStore.shared.randomCardText(contactName: contact.name)
                if !card.isEmpty {
                    moment.comments.append(MomentComment(author: contact.name, text: card, createdAt: now))
                    changed = true
                }
            }
            if changed {
                moments[index] = moment
                persist()
            }
        }
    }
}
