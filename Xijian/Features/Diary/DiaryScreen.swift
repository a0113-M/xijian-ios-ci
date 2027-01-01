import SwiftUI
import PhotosUI
import UIKit

/// 日记模块入口（移植自 Android 版 ui/screens/DiaryScreen.kt）。
/// 内部用 route 切换：列表 / 编辑 / 详情 / 收藏。
struct DiaryScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = DiaryStore.shared

    let onBack: () -> Void

    @State private var route: DiaryRoute = .list
    @State private var loaded = false
    @State private var appliedDemo = false

    var body: some View {
        ZStack {
            switch route {
            case .list:
                DiaryListPage(
                    onBack: onBack,
                    onWrite: { route = .editor(nil) },
                    onOpen: { route = .detail($0) },
                    onEdit: { route = .editor($0) },
                    onFavorites: { route = .favorites },
                    onPersona: { route = .persona }
                )
            case .persona:
                PersonaScreen(
                    onBack: { route = .list },
                    onOpenDiary: { route = .detail($0) }
                )
            case .editor(let id):
                DiaryEditorPage(
                    entryId: id,
                    onBack: { route = .list },
                    onSaved: { route = .list }
                )
            case .detail(let id):
                DiaryDetailPage(
                    entryId: id,
                    onBack: { route = .list },
                    onEdit: {
                        route = .editor(id)
                    }
                )
            case .favorites:
                DiaryFavoritesPage(
                    onBack: { route = .list },
                    onOpen: { route = .detail($0) }
                )
            }
        }
        .onAppear {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
                store.syncPublicOnOpen()
            }
            if !appliedDemo {
                appliedDemo = true
                switch AppEnvironment.demoMode {
                case "diary-editor":
                    route = .editor(nil)
                case "diary-detail":
                    if let target = store.sortedEntries().first(where: { !$0.comments.isEmpty }) ?? store.sortedEntries().first {
                        route = .detail(target.id)
                    }
                case "diary-favorites":
                    route = .favorites
                case "persona":
                    route = .persona
                default:
                    break
                }
            }
        }
    }
}

enum DiaryRoute: Equatable {
    case list
    case editor(Int64?)
    case detail(Int64)
    case favorites
    case persona
}

// MARK: - 列表页

private struct DiaryListPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = DiaryStore.shared

    let onBack: () -> Void
    let onWrite: () -> Void
    let onOpen: (Int64) -> Void
    let onEdit: (Int64) -> Void
    let onFavorites: () -> Void
    let onPersona: () -> Void

    @State private var categoryFilter = "all"
    @State private var search = ""
    @State private var searchOpen = false
    @State private var deletingId: Int64?
    @State private var visibilityConfirmId: Int64?
    @State private var showCategoryDialog = false
    @State private var pendingDeleteCategory: String?
    @State private var toastText: String?
    @FocusState private var searchFocused: Bool

    private var trimmedSearch: String {
        search.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filtered: [DiaryEntry] {
        let keyword = trimmedSearch
        return store.sortedEntries()
            .filter { categoryFilter == "all" || $0.category == categoryFilter }
            .filter { entry in
                keyword.isEmpty ||
                    entry.content.localizedCaseInsensitiveContains(keyword) ||
                    entry.tags.contains { $0.localizedCaseInsensitiveContains(keyword) }
            }
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                if searchOpen {
                    searchBar
                }
                categoryBar
                ScrollView {
                    LazyVStack(spacing: 0) {
                        DiaryHeroCard(
                            totalCount: store.entries.count,
                            categoryCount: store.categories.count,
                            onWrite: onWrite
                        )
                        if filtered.isEmpty {
                            DiaryEmptyView(searching: !trimmedSearch.isEmpty, onWrite: onWrite)
                        } else {
                            ForEach(filtered) { entry in
                                DiaryCardView(
                                    entry: entry,
                                    onOpen: { onOpen(entry.id) },
                                    onFavorite: { store.toggleFavorite(entry.id) },
                                    onToggleVisibility: { visibilityConfirmId = entry.id }
                                )
                            }
                        }
                        Spacer().frame(height: 100)
                    }
                    .padding(.horizontal, 14)
                }
            }

            if showCategoryDialog {
                CardDialogContainer(onDismiss: { showCategoryDialog = false }) {
                    DiaryCategoryCard(
                        categories: store.categories,
                        onAdd: { name in
                            store.addCategory(name)
                            showCategoryDialog = false
                        },
                        onRequestDelete: { name in pendingDeleteCategory = name },
                        onDismiss: { showCategoryDialog = false }
                    )
                }
                .zIndex(3)
            }

            if let target = pendingDeleteCategory {
                CardDialogContainer(onDismiss: { pendingDeleteCategory = nil }) {
                    ConfirmCardView(
                        title: "删除分类「\(target)」？",
                        text: "该分类下的日记会移动到其他分类，此操作无法撤销。",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            store.deleteCategory(target)
                            if categoryFilter == target { categoryFilter = "all" }
                            pendingDeleteCategory = nil
                        },
                        onDismiss: { pendingDeleteCategory = nil }
                    )
                }
                .zIndex(4)
            }

            if let id = deletingId, store.entry(id) != nil {
                CardDialogContainer(onDismiss: { deletingId = nil }) {
                    ConfirmCardView(
                        title: "确认删除",
                        text: "删除后无法恢复，确定要删除吗？",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            store.delete(id)
                            deletingId = nil
                        },
                        onDismiss: { deletingId = nil }
                    )
                }
                .zIndex(4)
            }

            if let id = visibilityConfirmId, let entry = store.entry(id) {
                let makePublic = entry.visibility != "public"
                CardDialogContainer(onDismiss: { visibilityConfirmId = nil }) {
                    ConfirmCardView(
                        title: makePublic ? "公开这篇日记？" : "设为私密？",
                        text: makePublic
                            ? "公开后会作为日记发表到朋友圈，日记里的评论也会一起显示。"
                            : "设为私密后，朋友圈里的这篇日记也会一起移除。",
                        confirmText: makePublic ? "公开" : "设为私密",
                        danger: !makePublic,
                        onConfirm: {
                            store.toggleVisibility(id)
                            visibilityConfirmId = nil
                        },
                        onDismiss: { visibilityConfirmId = nil }
                    )
                }
                .zIndex(4)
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
                .zIndex(5)
            }
        }
        .onChange(of: searchOpen) { _, open in
            if open {
                DispatchQueue.main.async { searchFocused = true }
            }
        }
    }

    private var topBar: some View {
        ZStack {
            HStack {
                Button(action: onBack) {
                    MaterialIcon(name: "ic_chevron_left", size: 24)
                        .foregroundStyle(theme.palette.deep)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                HStack(spacing: 0) {
                    headerIcon("ic_search") { searchOpen.toggle() }
                    headerIcon("ic_person") { onPersona() }
                    headerIcon("ic_star_border") { onFavorites() }
                }
            }
            Text("日记")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .frame(height: 52)
        .padding(.horizontal, 4)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private func headerIcon(_ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            MaterialIcon(name: name, size: 17)
                .foregroundStyle(theme.palette.primary)
                .frame(width: 34, height: 34)
                .padding(7)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var searchBar: some View {
        HStack(spacing: 6) {
            MaterialIcon(name: "ic_search", size: 15)
                .foregroundStyle(theme.palette.muted)
            TextField("搜索日记内容或 #标签", text: $search)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.text)
                .focused($searchFocused)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    MaterialIcon(name: "ic_close", size: 15)
                        .foregroundStyle(theme.palette.muted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 14)
        .padding(.vertical, 2)
    }

    private var categoryBar: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    DiaryCategoryChip(label: "全部", selected: categoryFilter == "all") {
                        categoryFilter = "all"
                    }
                    ForEach(store.categories, id: \.self) { category in
                        DiaryCategoryChip(label: category, selected: categoryFilter == category) {
                            categoryFilter = category
                        }
                    }
                }
            }
            Button {
                showCategoryDialog = true
            } label: {
                MaterialIcon(name: "ic_settings", size: 17)
                    .foregroundStyle(theme.palette.muted)
                    .frame(width: 32, height: 32)
                    .background(Color.white, in: Circle())
                    .overlay(Circle().stroke(theme.palette.line, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func showToast(_ text: String) {
        toastText = text
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if toastText == text { toastText = nil }
        }
    }
}

private struct DiaryCategoryChip: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    let selected: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(selected ? .white : theme.palette.muted)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(selected ? theme.palette.primary : Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(selected ? theme.palette.primary : theme.palette.line, lineWidth: 0.8)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct DiaryHeaderIconButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            MaterialIcon(name: name, size: 20)
                .foregroundStyle(Color(hex: 0x333333))
                .frame(width: 40, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct DiaryHeroCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let totalCount: Int
    let categoryCount: Int
    let onWrite: () -> Void

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 5 { return "夜深了" }
        if hour < 11 { return "早上好" }
        if hour < 14 { return "中午好" }
        if hour < 18 { return "下午好" }
        return "晚上好"
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("MY LITTLE DAYS")
                    .font(.system(size: 9, weight: .medium))
                    .kerning(1.6)
                    .foregroundStyle(theme.palette.primary.opacity(0.65))
                Spacer().frame(height: 6)
                Text("\(greeting)，今天也值得被记住")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(theme.palette.text)
                Spacer().frame(height: 3)
                Text(totalCount > 0 ? "共 \(totalCount) 篇日记 · \(categoryCount) 个分类" : "还没有日记，写下第一篇吧")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.muted)
            }
            Spacer(minLength: 0)
            Button(action: onWrite) {
                Text("写一篇")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [theme.palette.soft, theme.palette.bg, Color.white],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .padding(.top, 4)
        .padding(.bottom, 14)
    }
}

private struct DiaryEmptyView: View {
    @EnvironmentObject private var theme: ThemeStore
    let searching: Bool
    let onWrite: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle().fill(theme.palette.soft)
                MaterialIcon(name: "ic_edit", size: 34)
                    .foregroundStyle(theme.palette.primary)
            }
            .frame(width: 78, height: 78)
            Spacer().frame(height: 14)
            Text(searching ? "没有找到相关日记" : "还没有日记")
                .font(.system(size: 15))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 4)
            Text(searching ? "换个关键词，或者清除搜索再看看" : "把今天的小事写下来，日子就有了形状")
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted.opacity(0.7))
                .multilineTextAlignment(.center)
            if !searching {
                Spacer().frame(height: 14)
                Button(action: onWrite) {
                    Text("写第一篇")
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

private struct DiaryCardView: View {
    @EnvironmentObject private var theme: ThemeStore
    let entry: DiaryEntry
    let onOpen: () -> Void
    let onFavorite: () -> Void
    let onToggleVisibility: () -> Void

    @State private var expanded = false

    var body: some View {
        let parts = DiaryDateFormat.parts(entry.date)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                VStack(spacing: 0) {
                    Text(parts.day)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(theme.palette.primary)
                    Text(parts.month)
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.muted)
                    Text(parts.week)
                        .font(.system(size: 9))
                        .foregroundStyle(theme.palette.muted)
                }
                .frame(minWidth: 34)
                HStack(spacing: 6) {
                    Text(entry.category)
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.deep)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Button(action: onToggleVisibility) {
                        HStack(spacing: 3) {
                            MaterialIcon(name: entry.visibility == "private" ? "ic_lock" : "ic_visibility", size: 10)
                            Text(entry.visibility == "private" ? "私密" : "公开")
                                .font(.system(size: 10))
                        }
                        .foregroundStyle(entry.visibility == "private" ? Color(hex: 0x999999) : Color(hex: 0x3F9978))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(
                            entry.visibility == "private" ? Color(hex: 0xF0F0F0) : Color(hex: 0xE8F4EC),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                }
            }

            Spacer().frame(height: 10)
            Text(entry.content)
                .font(.system(size: 15))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(6)
                .lineLimit(expanded ? nil : 6)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            if entry.content.count > 140 {
                Button {
                    expanded.toggle()
                } label: {
                    Text(expanded ? "收起" : "展开")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.primary)
                        .padding(.top, 3)
                }
                .buttonStyle(.plain)
            }

            if !entry.images.isEmpty {
                Spacer().frame(height: 8)
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(Array(entry.images.prefix(9)), id: \.self) { path in
                        DiaryThumbView(path: path, size: 86)
                    }
                }
            }

            if !entry.tags.isEmpty {
                Spacer().frame(height: 8)
                FlowLayout(spacing: 6, lineSpacing: 4) {
                    ForEach(entry.tags, id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.palette.primary)
                    }
                }
            }

            Spacer().frame(height: 10)
            HStack(spacing: 0) {
                Button(action: onFavorite) {
                    MaterialIcon(name: entry.favorite ? "ic_favorite_filled" : "ic_favorite_border", size: 18)
                        .foregroundStyle(entry.favorite ? Color(hex: 0xE55A5A) : theme.palette.muted)
                        .frame(width: 26, height: 22, alignment: .leading)
                }
                .buttonStyle(.plain)
                Spacer().frame(width: 8)
                MaterialIcon(name: "ic_chat_bubble_outline", size: 17)
                    .foregroundStyle(theme.palette.muted)
                if !entry.comments.isEmpty {
                    Spacer().frame(width: 3)
                    Text("\(entry.comments.count)")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                }
                Spacer()
                Text(formatDiaryTime(entry.date))
                    .font(.system(size: 10))
                    .foregroundStyle(theme.palette.muted)
            }
        }
        .padding(16)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: onOpen)
        .padding(.bottom, 12)
    }
}

struct DiaryThumbView: View {
    @EnvironmentObject private var theme: ThemeStore
    let path: String
    let size: CGFloat
    var onClick: (() -> Void)? = nil

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(theme.palette.soft)
            if let image = ImageFiles.load(path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            onClick?()
        }
    }
}

// MARK: - 编辑页

private struct DiaryEditorPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = DiaryStore.shared

    let entryId: Int64?
    let onBack: () -> Void
    let onSaved: () -> Void

    @State private var content = ""
    @State private var category = "生活"
    @State private var visibility = "private"
    @State private var tags: [String] = []
    @State private var images: [String] = []
    @State private var tagInput = ""
    @State private var initialized = false
    @State private var showCategoryMenu = false
    @State private var viewingImage: String?
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var toastText: String?

    private var canSave: Bool {
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !images.isEmpty
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topBar
                Rectangle()
                    .fill(theme.palette.line)
                    .frame(height: 0.5)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        categoryBlock
                        Spacer().frame(height: 14)
                        tagBlock
                        Spacer().frame(height: 14)
                        contentBlock
                        Spacer().frame(height: 10)
                        imageBlock
                        Spacer().frame(height: 40)
                    }
                    .padding(16)
                }
            }

            if let viewingImage {
                ZoomableImageOverlay(path: viewingImage, onDismiss: { self.viewingImage = nil })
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
                .zIndex(5)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .onAppear {
            guard !initialized else { return }
            initialized = true
            if let entryId, let existing = store.entry(entryId) {
                content = existing.content
                category = existing.category
                visibility = existing.visibility
                tags = existing.tags
                images = existing.images
            } else {
                category = store.categories.first ?? "生活"
            }
        }
    }

    private var topBar: some View {
        ZStack {
            HStack {
                Button(action: onBack) {
                    MaterialIcon(name: "ic_chevron_left", size: 22)
                        .foregroundStyle(Color(hex: 0x333333))
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                Button(action: save) {
                    Text(entryId == nil ? "发布" : "保存")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            canSave ? theme.palette.primary : theme.palette.primary.opacity(0.4),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canSave)
            }
            Text(entryId == nil ? "写日记" : "编辑日记")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(Color.white.ignoresSafeArea(edges: .top))
    }

    private var categoryBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("分类")
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
            Button {
                showCategoryMenu = true
            } label: {
                HStack {
                    Text(category)
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.text)
                    Spacer()
                    Text("▾")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.palette.muted)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(theme.palette.line, lineWidth: 0.8)
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            .confirmationDialog("选择分类", isPresented: $showCategoryMenu, titleVisibility: .hidden) {
                ForEach(store.categories, id: \.self) { option in
                    Button(option) { category = option }
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private var tagBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("标签")
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 4)
            HStack(spacing: 8) {
                TextField("输入 #标签", text: $tagInput)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.text)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 0.8)
                    )
                Button(action: addTag) {
                    MaterialIcon(name: "ic_add", size: 17)
                        .foregroundStyle(theme.palette.primary)
                        .frame(width: 34, height: 34)
                        .background(theme.palette.soft, in: Circle())
                }
                .buttonStyle(.plain)
            }
            if !tags.isEmpty {
                Spacer().frame(height: 6)
                FlowLayout(spacing: 6, lineSpacing: 4) {
                    ForEach(tags, id: \.self) { tag in
                        HStack(spacing: 3) {
                            Text("#\(tag)")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.deep)
                            Button {
                                tags.removeAll { $0 == tag }
                            } label: {
                                Text("×")
                                    .font(.system(size: 12))
                                    .foregroundStyle(theme.palette.deep.opacity(0.6))
                                    .padding(.horizontal, 2)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.leading, 8)
                        .padding(.trailing, 4)
                        .padding(.vertical, 3)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
    }

    private var contentBlock: some View {
        TextField("记录此刻的心情...", text: $content, axis: .vertical)
            .font(.system(size: 15))
            .foregroundStyle(theme.palette.text)
            .lineSpacing(6)
            .padding(10)
            .frame(height: 260, alignment: .topLeading)
            .background(Color(hex: 0xFCFBFD), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.palette.line, lineWidth: 0.8)
            )
    }

    private var imageBlock: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(images, id: \.self) { path in
                ZStack(alignment: .topTrailing) {
                    DiaryThumbView(path: path, size: 86, onClick: { viewingImage = path })
                    Button {
                        images.removeAll { $0 == path }
                    } label: {
                        Text("×")
                            .font(.system(size: 11))
                            .foregroundStyle(.white)
                            .frame(width: 18, height: 18)
                            .background(Color.black.opacity(0.6), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .frame(width: 86, height: 86)
            }
            if images.count < 9 {
                PhotosPicker(
                    selection: $pickerItems,
                    maxSelectionCount: max(1, 9 - images.count),
                    matching: .images
                ) {
                    MaterialIcon(name: "ic_add", size: 22)
                        .foregroundStyle(theme.palette.muted)
                        .frame(width: 86, height: 86)
                        .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(theme.palette.line, lineWidth: 0.8)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            let picked = items
            Task {
                var saved: [String] = []
                for (index, item) in picked.enumerated() {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data),
                       let path = ImageFiles.saveImage(
                        image,
                        prefix: "diary_\(entryId ?? ChatStore.nowMs())_\(index)",
                        maxWidth: 1440
                       ) {
                        saved.append(path)
                    }
                }
                pickerItems = []
                if !saved.isEmpty {
                    images = Array((images + saved).prefix(9))
                }
            }
        }
    }

    private func addTag() {
        let value = tagInput.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.isEmpty && !tags.contains(value) {
            tags.append(value)
        }
        tagInput = ""
    }

    private func save() {
        guard canSave else { return }
        let clean = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if let entryId, var existing = store.entry(entryId) {
            existing.content = clean
            existing.category = category
            existing.visibility = visibility
            existing.tags = tags
            existing.images = images
            store.updateEntry(existing)
        } else {
            store.add(content: clean, category: category, visibility: visibility, tags: tags, images: images)
        }
        onSaved()
    }
}

// MARK: - 详情页

private struct DiaryDetailPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = DiaryStore.shared

    let entryId: Int64
    let onBack: () -> Void
    let onEdit: () -> Void

    @State private var comment = ""
    @State private var replyTo = ""
    @State private var editingCommentIndex: Int?
    @State private var deletingCommentIndex: Int?
    @State private var viewingImage: String?
    @State private var showDeleteEntryConfirm = false
    @FocusState private var inputFocused: Bool

    var body: some View {
        ZStack {
            if let entry = store.entry(entryId) {
                content(entry)
            } else {
                Color.clear.onAppear(perform: onBack)
            }

            if let index = editingCommentIndex,
               let entry = store.entry(entryId),
               entry.comments.indices.contains(index) {
                CardDialogContainer(onDismiss: { editingCommentIndex = nil }) {
                    CommentEditCard(
                        initial: entry.comments[index].text,
                        onSave: { updated in
                            store.editComment(entryId: entryId, index: index, text: updated)
                            editingCommentIndex = nil
                        },
                        onDismiss: { editingCommentIndex = nil }
                    )
                }
                .zIndex(4)
            }

            if deletingCommentIndex != nil {
                CardDialogContainer(onDismiss: { deletingCommentIndex = nil }) {
                    ConfirmCardView(
                        title: "删除评论",
                        text: "删除后这条评论将不再显示。",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            if let index = deletingCommentIndex {
                                store.deleteComment(entryId: entryId, index: index)
                            }
                            deletingCommentIndex = nil
                        },
                        onDismiss: { deletingCommentIndex = nil }
                    )
                }
                .zIndex(4)
            }

            if showDeleteEntryConfirm {
                CardDialogContainer(onDismiss: { showDeleteEntryConfirm = false }) {
                    ConfirmCardView(
                        title: "确认删除",
                        text: "删除后无法恢复，确定要删除吗？",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            showDeleteEntryConfirm = false
                            store.delete(entryId)
                            onBack()
                        },
                        onDismiss: { showDeleteEntryConfirm = false }
                    )
                }
                .zIndex(4)
            }

            if let viewingImage {
                ZoomableImageOverlay(path: viewingImage, onDismiss: { self.viewingImage = nil })
                    .zIndex(5)
            }
        }
        .background(theme.palette.bg.ignoresSafeArea())
    }

    private func content(_ entry: DiaryEntry) -> some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Button(action: onBack) {
                        MaterialIcon(name: "ic_chevron_left", size: 22)
                            .foregroundStyle(Color(hex: 0x333333))
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                Text("日记详情")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
            }
            .padding(.horizontal, 14)
            .frame(height: 52)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(formatDiaryDate(entry.date))
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                    Spacer().frame(height: 12)

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 6) {
                            Text(entry.category)
                                .font(.system(size: 10))
                                .foregroundStyle(theme.palette.deep)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            Text(entry.visibility == "private" ? "私密" : "公开")
                                .font(.system(size: 10))
                                .foregroundStyle(theme.palette.muted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color(hex: 0xF0F0F0), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        Spacer().frame(height: 12)
                        Text(entry.content)
                            .font(.system(size: 16))
                            .foregroundStyle(theme.palette.text)
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                        if !entry.images.isEmpty {
                            Spacer().frame(height: 10)
                            FlowLayout(spacing: 6, lineSpacing: 6) {
                                ForEach(entry.images, id: \.self) { path in
                                    DiaryThumbView(path: path, size: 96, onClick: { viewingImage = path })
                                }
                            }
                        }
                        if !entry.tags.isEmpty {
                            Spacer().frame(height: 10)
                            FlowLayout(spacing: 6, lineSpacing: 4) {
                                ForEach(entry.tags, id: \.self) { tag in
                                    Text("#\(tag)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(theme.palette.primary)
                                }
                            }
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Spacer().frame(height: 12)
                    HStack(spacing: 12) {
                        Spacer()
                        Button(action: onEdit) {
                            Text("编辑")
                                .font(.system(size: 12))
                                .foregroundStyle(theme.palette.primary)
                        }
                        .buttonStyle(.plain)
                        Button {
                            showDeleteEntryConfirm = true
                        } label: {
                            Text("删除")
                                .font(.system(size: 12))
                                .foregroundStyle(Color(hex: 0xC75B6E))
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer().frame(height: 12)
                    Text("评论 \(entry.comments.count)")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.muted)
                    Spacer().frame(height: 6)

                    ForEach(Array(entry.comments.enumerated()), id: \.offset) { index, item in
                        VStack(alignment: .leading, spacing: 0) {
                            (
                                Text("\(item.author)")
                                    .foregroundStyle(theme.palette.deep)
                                    .fontWeight(.semibold)
                                + Text(item.replyTo.isEmpty ? "" : " 回复 @\(item.replyTo)").foregroundStyle(theme.palette.primary)
                                + Text("：").foregroundStyle(theme.palette.deep)
                                + Text(item.text).foregroundStyle(theme.palette.text)
                            )
                            .font(.system(size: 12))
                            .lineSpacing(4)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Spacer().frame(height: 3)
                            HStack(spacing: 0) {
                                Text(formatDiaryTime(item.date))
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(theme.palette.muted)
                                Spacer().frame(width: 10)
                                Button {
                                    store.toggleCommentLike(entryId: entryId, index: index)
                                } label: {
                                    MaterialIcon(
                                        name: item.likedByMe ? "ic_favorite_filled" : "ic_favorite_border",
                                        size: 13
                                    )
                                    .foregroundStyle(item.likedByMe ? Color(hex: 0xE55A5A) : theme.palette.muted)
                                }
                                .buttonStyle(.plain)
                                if item.likes > 0 {
                                    Spacer().frame(width: 3)
                                    Text("\(item.likes)")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(theme.palette.muted)
                                }
                                Spacer().frame(width: 12)
                                Button {
                                    replyTo = item.author
                                    inputFocused = true
                                } label: {
                                    Text("回复")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(theme.palette.primary)
                                        .padding(.vertical, 2)
                                }
                                .buttonStyle(.plain)
                                if item.author == "我" {
                                    Spacer().frame(width: 12)
                                    Button {
                                        editingCommentIndex = index
                                    } label: {
                                        Text("编辑")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(theme.palette.muted)
                                            .padding(.vertical, 2)
                                    }
                                    .buttonStyle(.plain)
                                    Spacer().frame(width: 12)
                                    Button {
                                        deletingCommentIndex = index
                                    } label: {
                                        Text("删除")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(Color(hex: 0xC75B6E))
                                            .padding(.vertical, 2)
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer(minLength: 0)
                            }
                            Spacer().frame(height: 6)
                            Rectangle()
                                .fill(theme.palette.line.opacity(0.7))
                                .frame(height: 0.5)
                        }
                        .padding(.vertical, 6)
                    }
                    Spacer().frame(height: 30)
                }
                .padding(.horizontal, 16)
            }
            .scrollDismissesKeyboard(.interactively)

            inputBar
        }
        .background(theme.palette.bg.ignoresSafeArea())
    }

    private var inputBar: some View {
        VStack(spacing: 0) {
            if !replyTo.isEmpty {
                HStack {
                    Text("回复 @\(replyTo)")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.primary)
                    Spacer()
                    Button {
                        replyTo = ""
                    } label: {
                        Text("取消回复")
                            .font(.system(size: 10.5))
                            .foregroundStyle(theme.palette.muted)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 6)
            }
            HStack(spacing: 8) {
                TextField(replyTo.isEmpty ? "写评论..." : "回复 @\(replyTo)：", text: $comment)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.text)
                    .focused($inputFocused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                Button(action: sendComment) {
                    Text("发送")
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
    }

    private func sendComment() {
        let text = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        store.addComment(entryId: entryId, author: "我", text: text, replyTo: replyTo)
        comment = ""
        replyTo = ""
    }
}

private struct CommentEditCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let onSave: (String) -> Void
    let onDismiss: () -> Void

    @State private var text: String

    init(initial: String, onSave: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
        self.onSave = onSave
        self.onDismiss = onDismiss
        _text = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("编辑评论")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 10)
            TextField("", text: $text, axis: .vertical)
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.text)
                .lineSpacing(4)
                .padding(10)
                .frame(minHeight: 100, alignment: .topLeading)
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
                    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty { onSave(clean) }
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

// MARK: - 收藏页

private struct DiaryFavoritesPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = DiaryStore.shared

    let onBack: () -> Void
    let onOpen: (Int64) -> Void

    @State private var expandedEntryId: Int64?
    @State private var expandedCommentKey: String?

    private var favoriteEntries: [DiaryEntry] {
        store.entries.filter { $0.favorite }.sorted { $0.date > $1.date }
    }

    private var likedComments: [(entry: DiaryEntry, comment: DiaryComment)] {
        var result: [(DiaryEntry, DiaryComment)] = []
        for entry in store.sortedEntries() {
            for comment in entry.comments where comment.likedByMe {
                result.append((entry, comment))
            }
        }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Button(action: onBack) {
                        MaterialIcon(name: "ic_chevron_left", size: 22)
                            .foregroundStyle(Color(hex: 0x333333))
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                Text("我的收藏")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.palette.text)
            }
            .padding(.horizontal, 14)
            .frame(height: 52)

            if favoriteEntries.isEmpty && likedComments.isEmpty {
                Text("还没有收藏的日记或评论")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if !favoriteEntries.isEmpty {
                            Text("收藏的日记 · \(favoriteEntries.count)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(theme.palette.muted)
                                .padding(.bottom, 6)
                            ForEach(favoriteEntries) { entry in
                                let expanded = expandedEntryId == entry.id
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(formatDiaryDate(entry.date))
                                        .font(.system(size: 10))
                                        .foregroundStyle(theme.palette.muted)
                                    Spacer().frame(height: 6)
                                    Text(entry.content)
                                        .font(.system(size: 14))
                                        .foregroundStyle(theme.palette.text)
                                        .lineSpacing(5)
                                        .lineLimit(expanded ? nil : 3)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    if !entry.tags.isEmpty {
                                        Spacer().frame(height: 6)
                                        Text(entry.tags.map { "#\($0)" }.joined(separator: " "))
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(theme.palette.primary)
                                    }
                                    Spacer().frame(height: 5)
                                    Text(expanded ? "双击查看日记详情" : "点击展开 · 双击查看详情")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(theme.palette.muted.opacity(0.7))
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .onTapGesture(count: 2) { onOpen(entry.id) }
                                .onTapGesture {
                                    expandedEntryId = expanded ? nil : entry.id
                                }
                                .padding(.bottom, 10)
                            }
                        }

                        if !likedComments.isEmpty {
                            Text("赞过的评论 · \(likedComments.count)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(theme.palette.muted)
                                .padding(.top, 8)
                                .padding(.bottom, 6)
                            let comments = likedComments
                            ForEach(Array(comments.enumerated()), id: \.offset) { index, pair in
                                let key = "\(pair.entry.id)_\(pair.comment.id)_\(index)"
                                let expanded = expandedCommentKey == key
                                VStack(alignment: .leading, spacing: 0) {
                                    HStack(spacing: 0) {
                                        Text(pair.comment.author)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(theme.palette.deep)
                                        if !pair.comment.replyTo.isEmpty {
                                            Text(" 回复 @\(pair.comment.replyTo)")
                                                .font(.system(size: 10.5))
                                                .foregroundStyle(theme.palette.primary)
                                        }
                                        Spacer()
                                        MaterialIcon(name: "ic_favorite_filled", size: 13)
                                            .foregroundStyle(Color(hex: 0xE55A5A))
                                        if pair.comment.likes > 0 {
                                            Spacer().frame(width: 2)
                                            Text("\(pair.comment.likes)")
                                                .font(.system(size: 9.5))
                                                .foregroundStyle(theme.palette.muted)
                                        }
                                    }
                                    Spacer().frame(height: 4)
                                    Text(pair.comment.text)
                                        .font(.system(size: 13))
                                        .foregroundStyle(theme.palette.text)
                                        .lineSpacing(4)
                                        .lineLimit(expanded ? nil : 2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Spacer().frame(height: 6)
                                    Text("原日记 · \(pair.entry.content)")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(theme.palette.muted)
                                        .lineSpacing(3)
                                        .lineLimit(expanded ? 6 : 2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Spacer().frame(height: 5)
                                    Text("\(formatDiaryTime(pair.comment.date)) · " + (expanded ? "双击查看日记详情" : "点击展开 · 双击查看详情"))
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(theme.palette.muted.opacity(0.7))
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .onTapGesture(count: 2) { onOpen(pair.entry.id) }
                                .onTapGesture {
                                    expandedCommentKey = expanded ? nil : key
                                }
                                .padding(.bottom, 10)
                            }
                        }
                    }
                    .padding(14)
                }
            }
        }
        .background(theme.palette.bg.ignoresSafeArea())
    }
}

// MARK: - 分类管理卡片

private struct DiaryCategoryCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let categories: [String]
    let onAdd: (String) -> Void
    let onRequestDelete: (String) -> Void
    let onDismiss: () -> Void

    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("分类管理")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.palette.text)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 10)
            if categories.count > 1 {
                Text("长按分类可删除")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.palette.muted.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
            }
            ForEach(categories, id: \.self) { category in
                Text(category)
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                    .onLongPressGesture {
                        if categories.count > 1 { onRequestDelete(category) }
                    }
                    .padding(.vertical, 3)
            }
            Spacer().frame(height: 8)
            HStack(spacing: 8) {
                TextField("输入新分类名称", text: $name)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.text)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .background(Color(hex: 0xFAFAFA), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 0.8)
                    )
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
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 12)
            Button(action: onDismiss) {
                Text("完成")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.deep)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 日期格式（对应 Android DiaryScreen.kt 底部工具函数）

enum DiaryDateFormat {
    static func weekdayName(_ weekday: Int) -> String {
        switch weekday {
        case 1: return "周日"
        case 2: return "周一"
        case 3: return "周二"
        case 4: return "周三"
        case 5: return "周四"
        case 6: return "周五"
        default: return "周六"
        }
    }

    static func parts(_ timestamp: Int64) -> (day: String, month: String, week: String) {
        let date = Date(timeIntervalSince1970: Double(timestamp) / 1000)
        let calendar = Calendar.current
        let day = String(format: "%02d", calendar.component(.day, from: date))
        let month = "\(calendar.component(.month, from: date))月"
        let week = weekdayName(calendar.component(.weekday, from: date))
        return (day, month, week)
    }
}

func formatDiaryTime(_ timestamp: Int64) -> String {
    let date = Date(timeIntervalSince1970: Double(timestamp) / 1000)
    let calendar = Calendar.current
    let hm = String(format: "%02d:%02d", calendar.component(.hour, from: date), calendar.component(.minute, from: date))
    if calendar.isDateInToday(date) { return hm }
    let comps = calendar.dateComponents([.year, .month, .day], from: date)
    let nowYear = calendar.component(.year, from: Date())
    let month = comps.month ?? 0
    let day = comps.day ?? 0
    if comps.year == nowYear {
        return "\(month)月\(day)日 \(hm)"
    }
    return "\(comps.year ?? 0)年\(month)月\(day)日 \(hm)"
}

func formatDiaryDate(_ timestamp: Int64) -> String {
    let date = Date(timeIntervalSince1970: Double(timestamp) / 1000)
    let calendar = Calendar.current
    let week = DiaryDateFormat.weekdayName(calendar.component(.weekday, from: date))
    let hm = String(format: "%02d:%02d", calendar.component(.hour, from: date), calendar.component(.minute, from: date))
    return "\(calendar.component(.year, from: date))年\(calendar.component(.month, from: date))月\(calendar.component(.day, from: date))日 \(week) \(hm)"
}
