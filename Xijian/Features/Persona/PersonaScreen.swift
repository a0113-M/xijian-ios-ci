import SwiftUI
import PhotosUI
import UIKit

// MARK: - 字段定义（移植自 PersonaScreen.kt）

struct PersonaField: Identifiable, Equatable {
    let key: String
    let label: String
    let hint: String
    var id: String { key }
}

let personaIdFields: [PersonaField] = [
    PersonaField(key: "who.nickname", label: "姓名", hint: "例如：沈星回"),
    PersonaField(key: "who.birthday", label: "生日", hint: "例如：10月16日"),
    PersonaField(key: "who.age", label: "年龄", hint: "例如：未知或者十九岁左右"),
    PersonaField(key: "who.identity", label: "身份", hint: "例如：学生")
]

let personaFields: [PersonaField] = personaIdFields + [
    PersonaField(key: "who.personality", label: "性格", hint: "例如：温柔、慢热、其实很在意"),
    PersonaField(key: "who.look", label: "外貌", hint: "头发、眼睛、身材、穿搭风格")
]

let personaIdPhotoKey = "id.photo"

// MARK: - 人物档案（移植自 ui/screens/PersonaScreen.kt）

struct PersonaScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = PersonaStore.shared
    @ObservedObject private var diary = DiaryStore.shared
    @ObservedObject private var chat = ChatStore.shared

    let onBack: () -> Void
    let onOpenDiary: (Int64) -> Void

    @State private var loaded = false
    @State private var selectedId: Int64?
    @State private var view: String?
    @State private var showManage = false
    @State private var pendingDeletePersona: Persona?
    @State private var editingField: PersonaFieldEdit?
    @State private var editingSummary: PersonaSummaryEdit?
    @State private var showTags = false
    @State private var albumImage: String?
    @State private var toastText: String?

    private var selected: Persona? {
        store.personas.first { $0.id == selectedId } ?? store.personas.first
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if store.personas.isEmpty {
                    emptyState
                } else {
                    personaTabs
                    if let selected {
                        let related = relatedEntries(selected)
                        let images = related.flatMap { $0.images }
                        let tags = relatedTags(selected)
                        Group {
                            switch view {
                            case "basic":
                                PersonaBasicView(
                                    persona: selected,
                                    summaries: selected.summaries,
                                    onEditField: { field in
                                        editingField = PersonaFieldEdit(personaId: selected.id, field: field)
                                    },
                                    onGenerateSummaries: { showToast("AI 总结将在阶段 4（账号与 AI 解读）开放") },
                                    onEditSummary: { summary in
                                        editingSummary = PersonaSummaryEdit(personaId: selected.id, summary: summary)
                                    },
                                    onOpenImage: { albumImage = $0 },
                                    onIdPhotoPicked: { path in
                                        let old = selected.fields[personaIdPhotoKey] ?? ""
                                        store.update(selected.id) { current in
                                            current.fields[personaIdPhotoKey] = path
                                        }
                                        if !old.isEmpty && old != path { ImageFiles.delete(old) }
                                    },
                                    onToast: { showToast($0) }
                                )
                            case "related":
                                PersonaRelatedView(tags: tags, related: related, onOpenDiary: onOpenDiary)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            case "album":
                                PersonaAlbumView(name: nameOf(selected), images: images, onOpenImage: { albumImage = $0 })
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            default:
                                PersonaHomeView(
                                    persona: selected,
                                    name: nameOf(selected),
                                    contact: contactFor(selected),
                                    relatedCount: related.count,
                                    imageCount: images.count,
                                    images: images,
                                    tags: tags,
                                    onOpenBasic: { view = "basic" },
                                    onOpenRelated: { view = "related" },
                                    onOpenTags: { showTags = true },
                                    onOpenAlbum: { view = "album" },
                                    onOpenImage: { albumImage = $0 }
                                )
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }

            if showManage {
                CardDialogContainer(onDismiss: { showManage = false }) {
                    PersonaManageCard(
                        personas: store.personas,
                        onAdd: { name in
                            let persona = store.add(name: name)
                            selectedId = persona.id
                            view = nil
                            showManage = false
                        },
                        onRequestDelete: { pendingDeletePersona = $0 },
                        onDismiss: { showManage = false }
                    )
                }
                .zIndex(3)
            }

            if let target = pendingDeletePersona {
                CardDialogContainer(onDismiss: { pendingDeletePersona = nil }) {
                    ConfirmCardView(
                        title: "删除人物「\(nameOf(target))」？",
                        text: "TA 的资料、标签和 AI 总结会一起删除，此操作无法撤销。",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            store.delete(target.id)
                            if selectedId == target.id {
                                selectedId = store.personas.first?.id
                                view = nil
                            }
                            pendingDeletePersona = nil
                        },
                        onDismiss: { pendingDeletePersona = nil }
                    )
                }
                .zIndex(4)
            }

            if let edit = editingField, let persona = store.persona(edit.personaId) {
                CardDialogContainer(onDismiss: { editingField = nil }) {
                    PersonaFieldEditCard(
                        title: edit.field.label,
                        placeholder: edit.field.hint,
                        initial: persona.fields[edit.field.key] ?? "",
                        onSave: { value in
                            store.update(edit.personaId) { current in
                                current.fields[edit.field.key] = value
                                if edit.field.key == "who.nickname" {
                                    current.name = value
                                }
                            }
                            editingField = nil
                        },
                        onDismiss: { editingField = nil }
                    )
                }
                .zIndex(4)
            }

            if let edit = editingSummary {
                CardDialogContainer(onDismiss: { editingSummary = nil }) {
                    PersonaFieldEditCard(
                        title: "修改总结",
                        placeholder: "一句话总结",
                        initial: edit.summary.text,
                        onSave: { value in
                            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty {
                                store.update(edit.personaId) { current in
                                    for index in current.summaries.indices where current.summaries[index].id == edit.summary.id {
                                        current.summaries[index].text = trimmed
                                    }
                                }
                            }
                            editingSummary = nil
                        },
                        onDismiss: { editingSummary = nil }
                    )
                }
                .zIndex(4)
            }

            if showTags, let selected {
                CardDialogContainer(onDismiss: { showTags = false }) {
                    PersonaTagsCard(
                        tags: relatedTags(selected),
                        onSave: { list in
                            store.update(selected.id) { $0.tags = list }
                            showTags = false
                        },
                        onDismiss: { showTags = false }
                    )
                }
                .zIndex(4)
            }

            if let albumImage {
                ZoomableImageOverlay(path: albumImage, onDismiss: { self.albumImage = nil })
                    .zIndex(5)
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
            }
        }
        .onAppear {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
            }
            if selectedId == nil {
                selectedId = store.personas.first?.id
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 0) {
            Button {
                if view != nil {
                    view = nil
                } else {
                    onBack()
                }
            } label: {
                MaterialIcon(name: "ic_chevron_left", size: 22)
                    .foregroundStyle(theme.palette.deep)
                    .frame(width: 42, height: 42)
                    .background(theme.palette.bg, in: Circle())
            }
            .buttonStyle(.plain)
            Text("人物档案")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Button {
                showManage = true
            } label: {
                MaterialIcon(name: "ic_more_horiz", size: 22)
                    .foregroundStyle(theme.palette.deep)
                    .frame(width: 42, height: 42)
                    .background(theme.palette.bg, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            Spacer()
            MaterialIcon(name: "ic_person", size: 64)
                .foregroundStyle(theme.palette.soft)
            Spacer().frame(height: 12)
            Text("还没有人物档案")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 5)
            Text("记录 TA 的名字、喜好、习惯\n还有你们之间发生的小事")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
            Spacer().frame(height: 16)
            Button {
                showManage = true
            } label: {
                Text("＋ 新建人物")
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var personaTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(store.personas) { persona in
                    let active = persona.id == selected?.id
                    Button {
                        selectedId = persona.id
                        view = nil
                    } label: {
                        Text(nameOf(persona))
                            .font(.system(size: 12, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? .white : theme.palette.muted)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(
                                active ? theme.palette.primary : Color(red: 0, green: 0, blue: 0, opacity: 0.07),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    // MARK: - 数据辅助

    private func nameOf(_ persona: Persona) -> String {
        let nickname = (persona.fields["who.nickname"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !nickname.isEmpty { return nickname }
        let trimmed = persona.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名" : trimmed
    }

    private func relatedTags(_ persona: Persona) -> [String] {
        var seen = Set<String>()
        let tags = persona.tags
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "#")) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
        return tags.isEmpty ? [nameOf(persona)] : tags
    }

    private func relatedEntries(_ persona: Persona) -> [DiaryEntry] {
        let tags = Set(relatedTags(persona))
        return diary.entries
            .filter { entry in entry.tags.contains { tags.contains($0) } }
            .sorted { $0.date > $1.date }
    }

    private func contactFor(_ persona: Persona) -> Contact? {
        var names = Set<String>()
        for raw in [nameOf(persona), persona.name] {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { names.insert(trimmed) }
        }
        return chat.contacts.first {
            names.contains($0.name.trimmingCharacters(in: .whitespacesAndNewlines))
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

private struct PersonaFieldEdit: Equatable {
    let personaId: Int64
    let field: PersonaField
}

private struct PersonaSummaryEdit: Equatable {
    let personaId: Int64
    let summary: PersonaSummary
}

// MARK: - 总览页

private struct PersonaHomeView: View {
    @EnvironmentObject private var theme: ThemeStore

    let persona: Persona
    let name: String
    let contact: Contact?
    let relatedCount: Int
    let imageCount: Int
    let images: [String]
    let tags: [String]
    let onOpenBasic: () -> Void
    let onOpenRelated: () -> Void
    let onOpenTags: () -> Void
    let onOpenAlbum: () -> Void
    let onOpenImage: (String) -> Void

    private var metaText: String {
        let parts = ["who.birthday", "who.identity", "who.age"].compactMap { key -> String? in
            let value = (persona.fields[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        let joined = parts.joined(separator: " · ")
        return joined.isEmpty ? "点「基本资料」补全 TA 的档案" : joined
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 12)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 12) {
                        avatarView
                        VStack(alignment: .leading, spacing: 3) {
                            Text(name)
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(theme.palette.text)
                            Text(metaText)
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.muted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    Spacer().frame(height: 10)
                    HStack(spacing: 6) {
                        ForEach(Array(tags.prefix(4)), id: \.self) { tag in
                            Text("#\(tag)")
                                .font(.system(size: 10))
                                .foregroundStyle(theme.palette.primary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    }
                    Spacer().frame(height: 12)
                    HStack(spacing: 0) {
                        PersonaStatView(value: "\(relatedCount)", label: "篇日记")
                        PersonaStatView(value: "\(imageCount)", label: "张图片")
                        PersonaStatView(value: "\(tags.count)", label: "个标签")
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(
                        colors: [theme.palette.soft, theme.palette.bg, Color.white],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )

                Spacer().frame(height: 14)
                PersonaSectionRow(icon: "ic_person", title: "基本资料", subtitle: "TA 的基本信息", onClick: onOpenBasic)
                PersonaSectionRow(icon: "ic_menu_book", title: "与他有关", subtitle: "标记了 TA 的日记 · \(relatedCount) 篇", onClick: onOpenRelated)
                PersonaSectionRow(
                    icon: "ic_local_offer",
                    title: "关联标签",
                    subtitle: "写日记打这些 #标签 就关联到 TA",
                    value: tags.prefix(2).map { "#\($0)" }.joined(separator: " "),
                    onClick: onOpenTags
                )
                if !images.isEmpty {
                    PersonaAlbumPreview(images: images, onOpenAlbum: onOpenAlbum, onOpenImage: onOpenImage)
                }
                Spacer().frame(height: 24)
            }
            .padding(.horizontal, 14)
        }
    }

    @ViewBuilder
    private var avatarView: some View {
        if let contact {
            ContactAvatar(
                avatarText: contact.avatar.isEmpty ? String(contact.name.prefix(1)) : contact.avatar,
                imagePath: contact.avatarImage,
                size: 54,
                corner: 27,
                backgroundColor: theme.palette.primary,
                fontSize: 18
            )
        } else {
            Text(name.prefix(2).isEmpty ? "?" : String(name.prefix(2)))
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(theme.palette.primary, in: Circle())
        }
    }
}

private struct PersonaStatView: View {
    @EnvironmentObject private var theme: ThemeStore
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(theme.palette.deep)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct PersonaSectionRow: View {
    @EnvironmentObject private var theme: ThemeStore
    let icon: String
    let title: String
    let subtitle: String
    var value: String = ""
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            HStack(spacing: 12) {
                MaterialIcon(name: icon, size: 21)
                    .foregroundStyle(theme.palette.primary)
                    .frame(width: 42, height: 42)
                    .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.palette.text)
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.palette.muted)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                if !value.isEmpty {
                    Text(value)
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.primary)
                        .lineLimit(1)
                    Spacer().frame(width: 6)
                }
                Text("›")
                    .font(.system(size: 16))
                    .foregroundStyle(theme.palette.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.bottom, 8)
    }
}

private struct PersonaAlbumPreview: View {
    @EnvironmentObject private var theme: ThemeStore
    let images: [String]
    let onOpenAlbum: () -> Void
    let onOpenImage: (String) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onOpenAlbum) {
                HStack(spacing: 12) {
                    MaterialIcon(name: "ic_photo_library", size: 21)
                        .foregroundStyle(theme.palette.primary)
                        .frame(width: 42, height: 42)
                        .background(theme.palette.soft.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("相册")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.palette.text)
                        Text("\(images.count) 张照片 · 标记了 TA 的日记图片")
                            .font(.system(size: 10.5))
                            .foregroundStyle(theme.palette.muted)
                    }
                    Spacer()
                    Text("›")
                        .font(.system(size: 16))
                        .foregroundStyle(theme.palette.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer().frame(height: 10)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(images.prefix(6)), id: \.self) { path in
                    Button {
                        onOpenImage(path)
                    } label: {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(
                                Group {
                                    if let image = ImageFiles.load(path) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                    } else {
                                        theme.palette.soft
                                    }
                                }
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.bottom, 8)
    }
}

// MARK: - 基本资料页

private struct PersonaBasicView: View {
    @EnvironmentObject private var theme: ThemeStore

    let persona: Persona
    let summaries: [PersonaSummary]
    let onEditField: (PersonaField) -> Void
    let onGenerateSummaries: () -> Void
    let onEditSummary: (PersonaSummary) -> Void
    let onOpenImage: (String) -> Void
    let onIdPhotoPicked: (String) -> Void
    let onToast: (String) -> Void

    @State private var idPhotoItem: PhotosPickerItem?

    private var idPhotoPath: String {
        (persona.fields[personaIdPhotoKey] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var idPhotoReady: Bool {
        !idPhotoPath.isEmpty && ImageFiles.exists(idPhotoPath)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("基本资料")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(theme.palette.text)
                    Text("TA 的基本信息")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                }
                Spacer()
                Button(action: onGenerateSummaries) {
                    Text("AI 总结")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            Spacer().frame(height: 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    idCard
                    ForEach(personaFields.dropFirst(personaIdFields.count)) { field in
                        let value = (persona.fields[field.key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        Button {
                            onEditField(field)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(field.label)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(theme.palette.muted)
                                Text(value.isEmpty ? field.hint : value)
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(value.isEmpty ? theme.palette.muted.opacity(0.55) : theme.palette.text)
                                    .lineSpacing(4)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.bottom, 8)

                        if field.key == "who.look" {
                            PersonaSummaryListView(
                                summaries: summaries,
                                loading: false,
                                onEditSummary: onEditSummary
                            )
                        }
                    }
                    Spacer().frame(height: 24)
                }
                .padding(.horizontal, 16)
            }
        }
        .onChange(of: idPhotoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data),
                   let path = ImageFiles.saveImage(image, prefix: "persona_idphoto", maxWidth: 1080) {
                    idPhotoItem = nil
                    onIdPhotoPicked(path)
                } else {
                    idPhotoItem = nil
                    onToast("图片读取失败，请换一张试试")
                }
            }
        }
    }

    private var idCard: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(spacing: 0) {
                ForEach(Array(personaIdFields.enumerated()), id: \.offset) { index, field in
                    let value = (persona.fields[field.key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    Button {
                        onEditField(field)
                    } label: {
                        HStack(spacing: 0) {
                            Text(field.label)
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.muted)
                                .frame(width: 42, alignment: .leading)
                            Text(value.isEmpty ? "待补充" : value)
                                .font(.system(size: 13.5, weight: field.key == "who.nickname" ? .semibold : .regular))
                                .foregroundStyle(value.isEmpty ? theme.palette.muted.opacity(0.55) : theme.palette.text)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 7)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if index != personaIdFields.count - 1 {
                        Rectangle()
                            .fill(theme.palette.line.opacity(0.6))
                            .frame(height: 0.8)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            photoBox
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(theme.palette.line, lineWidth: 0.8)
        )
        .padding(.bottom, 10)
    }

    private var photoBox: some View {
        ZStack(alignment: .bottomTrailing) {
            if idPhotoReady, let image = ImageFiles.load(idPhotoPath) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 96, height: 134)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                    .onTapGesture { onOpenImage(idPhotoPath) }
                PhotosPicker(selection: $idPhotoItem, matching: .images) {
                    Text("更换")
                        .font(.system(size: 9))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(4)
            } else {
                PhotosPicker(selection: $idPhotoItem, matching: .images) {
                    VStack(spacing: 0) {
                        MaterialIcon(name: "ic_add", size: 22)
                            .foregroundStyle(theme.palette.primary)
                        Spacer().frame(height: 4)
                        Text("上传大头照")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(theme.palette.primary)
                        Spacer().frame(height: 2)
                        Text("一寸照片")
                            .font(.system(size: 8.5))
                            .foregroundStyle(theme.palette.muted)
                    }
                    .frame(width: 96, height: 134)
                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 96, height: 134)
    }
}

private struct PersonaSummaryListView: View {
    @EnvironmentObject private var theme: ThemeStore
    let summaries: [PersonaSummary]
    let loading: Bool
    let onEditSummary: (PersonaSummary) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("关于 TA 的总结")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
                Spacer()
                if loading {
                    Text("正在读日记…")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.primary)
                }
            }
            Spacer().frame(height: 4)
            if summaries.isEmpty && !loading {
                Text("点右上角「AI 总结」，让 AI 读一读和 TA 有关的日记")
                    .font(.system(size: 10.5))
                    .foregroundStyle(theme.palette.muted)
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("长按总结可修改 · 相似内容不会重复出现")
                    .font(.system(size: 9.5))
                    .foregroundStyle(theme.palette.muted.opacity(0.8))
                Spacer().frame(height: 6)
                ForEach(summaries) { summary in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(summary.text)
                            .font(.system(size: 13))
                            .foregroundStyle(theme.palette.text)
                            .lineSpacing(4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(PersonaSummaryListView.sourceLine(summary))
                            .font(.system(size: 10))
                            .foregroundStyle(theme.palette.muted)
                            .lineSpacing(3)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .contentShape(Rectangle())
                    .onLongPressGesture { onEditSummary(summary) }
                    .padding(.bottom, 6)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.soft.opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.bottom, 8)
    }

    static func sourceLine(_ summary: PersonaSummary) -> String {
        var text = "—— 来自 "
        if summary.diaryDate > 0 { text += formatDiaryTime(summary.diaryDate) }
        if summary.diaryDate > 0 && !summary.sourceText.isEmpty { text += " · " }
        if !summary.sourceText.isEmpty { text += summary.sourceText }
        return text == "—— 来自 " ? "—— 来自日记" : text
    }
}

// MARK: - 与他有关 / 相册

private struct PersonaRelatedView: View {
    @EnvironmentObject private var theme: ThemeStore
    let tags: [String]
    let related: [DiaryEntry]
    let onOpenDiary: (Int64) -> Void

    private var tagText: String {
        tags.map { "#\($0)" }.joined(separator: " ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("与他有关")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 2)
            Text("打了 \(tagText) 标签的日记")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 10)
            if related.isEmpty {
                Text("还没有打 \(tagText) 标签的日记")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(related) { entry in
                            Button {
                                onOpenDiary(entry.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(entry.content.isEmpty ? (entry.images.isEmpty ? "(无内容)" : "[图片日记]") : entry.content)
                                        .font(.system(size: 13))
                                        .foregroundStyle(theme.palette.text)
                                        .lineSpacing(5)
                                        .lineLimit(3)
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(formatDiaryTime(entry.date))
                                        .font(.system(size: 10))
                                        .foregroundStyle(theme.palette.muted)
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Spacer().frame(height: 8)
                        }
                        Spacer().frame(height: 20)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }
}

private struct PersonaAlbumView: View {
    @EnvironmentObject private var theme: ThemeStore
    let name: String
    let images: [String]
    let onOpenImage: (String) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("相册")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(theme.palette.text)
            Spacer().frame(height: 2)
            Text("标记了「\(name)」的日记图片")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 10)
            ScrollView {
                LazyVGrid(columns: columns, spacing: 5) {
                    ForEach(images, id: \.self) { path in
                        Button {
                            onOpenImage(path)
                        } label: {
                            Color.clear
                                .frame(height: 110)
                                .overlay(
                                    Group {
                                        if let image = ImageFiles.load(path) {
                                            Image(uiImage: image)
                                                .resizable()
                                                .scaledToFill()
                                        } else {
                                            theme.palette.soft
                                        }
                                    }
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer().frame(height: 20)
            }
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - 人物档案管理

private struct PersonaManageCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let personas: [Persona]
    let onAdd: (String) -> Void
    let onRequestDelete: (Persona) -> Void
    let onDismiss: () -> Void

    @State private var name = ""

    private func displayName(_ persona: Persona) -> String {
        let nickname = (persona.fields["who.nickname"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !nickname.isEmpty { return nickname }
        let trimmed = persona.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名" : trimmed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("人物档案管理")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 10)
            if personas.isEmpty {
                Text("还没有人物档案")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else {
                Text("长按人物可删除")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.palette.muted.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
                ForEach(personas) { persona in
                    Text(displayName(persona))
                        .font(.system(size: 14))
                        .foregroundStyle(theme.palette.text)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                        .onLongPressGesture { onRequestDelete(persona) }
                        .padding(.vertical, 3)
                }
            }
            Spacer().frame(height: 8)
            HStack(spacing: 8) {
                TextField("新建人物昵称", text: $name)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.text)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 0.8)
                    )
                    .onChange(of: name) { _, newValue in
                        if newValue.count > 20 { name = String(newValue.prefix(20)) }
                    }
                Button {
                    let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty {
                        onAdd(clean)
                        name = ""
                    }
                } label: {
                    Text("添加")
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 编辑字段 / 标签 弹窗卡片

private struct PersonaFieldEditCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let onSave: (String) -> Void
    let onDismiss: () -> Void

    private let title: String
    private let placeholder: String
    @State private var text: String

    init(title: String, placeholder: String, initial: String, onSave: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
        self.title = title
        self.placeholder = placeholder
        self.onSave = onSave
        self.onDismiss = onDismiss
        _text = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 10)
            TextField(placeholder, text: $text, axis: .vertical)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(4)
                .padding(10)
                .frame(minHeight: 90, alignment: .topLeading)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.line, lineWidth: 0.8)
                )
            Spacer().frame(height: 12)
            HStack(spacing: 10) {
                Button(action: onDismiss) {
                    Text("取消")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0x333333))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color(hex: 0xF0F0F0), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                Button {
                    onSave(text.trimmingCharacters(in: .whitespacesAndNewlines))
                } label: {
                    Text("保存")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PersonaTagsCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let onSave: ([String]) -> Void
    let onDismiss: () -> Void

    @State private var text: String

    init(tags: [String], onSave: @escaping ([String]) -> Void, onDismiss: @escaping () -> Void) {
        self.onSave = onSave
        self.onDismiss = onDismiss
        _text = State(initialValue: tags.joined(separator: "\n"))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("关联标签")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 4)
            Text("每行一个标签，写日记打这些 #标签 就会关联到 TA")
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 10)
            TextField("", text: $text, axis: .vertical)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(4)
                .padding(10)
                .frame(minHeight: 140, alignment: .topLeading)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.line, lineWidth: 0.8)
                )
            Spacer().frame(height: 12)
            HStack(spacing: 10) {
                Button(action: onDismiss) {
                    Text("取消")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0x333333))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color(hex: 0xF0F0F0), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                Button {
                    var seen = Set<String>()
                    let list = text
                        .components(separatedBy: "\n")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "#")) }
                        .filter { !$0.isEmpty && seen.insert($0).inserted }
                    onSave(list)
                } label: {
                    Text("保存")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
