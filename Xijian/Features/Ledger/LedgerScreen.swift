import SwiftUI

// MARK: - 记账模块常量与工具（移植自 Android 版 ui/screens/LedgerScreen.kt）

let ledgerRed = Color(hex: 0xE05555)
let ledgerGreen = Color(hex: 0x3AA876)

struct LedgerCatInfo: Identifiable {
    let name: String
    let color: Color
    var id: String { name }
}

let ledgerExpenseCats: [LedgerCatInfo] = [
    LedgerCatInfo(name: "餐饮", color: Color(hex: 0xF08A5D)),
    LedgerCatInfo(name: "交通", color: Color(hex: 0x4AA8D8)),
    LedgerCatInfo(name: "购物", color: Color(hex: 0xE88EC4)),
    LedgerCatInfo(name: "娱乐", color: Color(hex: 0xA98FD9)),
    LedgerCatInfo(name: "日用", color: Color(hex: 0x6DBF9C)),
    LedgerCatInfo(name: "医疗", color: Color(hex: 0xE55A5A)),
    LedgerCatInfo(name: "居住", color: Color(hex: 0xD49A6A)),
    LedgerCatInfo(name: "红包", color: Color(hex: 0xE05555)),
    LedgerCatInfo(name: "其他", color: Color(hex: 0x9AA0A6))
]

let ledgerIncomeCats: [LedgerCatInfo] = [
    LedgerCatInfo(name: "工资", color: Color(hex: 0x4AAA80)),
    LedgerCatInfo(name: "奖金", color: Color(hex: 0xE88EC4)),
    LedgerCatInfo(name: "红包", color: Color(hex: 0xE55A5A)),
    LedgerCatInfo(name: "理财", color: Color(hex: 0x5A96C8)),
    LedgerCatInfo(name: "兼职", color: Color(hex: 0xD49A6A)),
    LedgerCatInfo(name: "其他", color: Color(hex: 0x9AA0A6))
]

func ledgerCatsFor(_ type: String) -> [LedgerCatInfo] {
    type == "income" ? ledgerIncomeCats : ledgerExpenseCats
}

func ledgerCatColor(_ type: String, _ name: String) -> Color {
    ledgerCatsFor(type).first { $0.name == name }?.color ?? Color(hex: 0x9AA0A6)
}

func ledgerMoney(_ value: Double) -> String {
    LedgerCalc.formatMoney(value)
}

enum LedgerPage: Equatable {
    case main, books, budget, shop
}

private struct LedgerSlice: Identifiable {
    let name: String
    let amount: Double
    var id: String { name }
}

private func ledgerSlices(_ data: [String: Double]) -> [LedgerSlice] {
    data.map { LedgerSlice(name: $0.key, amount: $0.value) }.sorted { $0.amount > $1.amount }
}

// MARK: - 通用弹窗 / 输入组件

struct LedgerBottomSheet<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        BottomSheetContainer(maxHeight: 720, onDismiss: onDismiss) {
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct LedgerSheetCloseButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let onDismiss: () -> Void

    var body: some View {
        Button(action: onDismiss) {
            MaterialIcon(name: "ic_close", size: 16)
                .foregroundStyle(Color(hex: 0x999999))
                .frame(width: 28, height: 28)
                .background(theme.palette.bg, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

struct LedgerLabeledInput: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    @Binding var value: String
    let placeholder: String
    var maxLength: Int = 12
    var numeric: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(Color(hex: 0x888888))
            Spacer().frame(height: 6)
            TextField(
                "",
                text: Binding(get: { value }, set: { input in
                    if numeric {
                        var filtered = String(input.filter { $0.isNumber || $0 == "." })
                        if let firstDot = filtered.firstIndex(of: ".") {
                            let head = String(filtered[...firstDot])
                            let tail = filtered[filtered.index(after: firstDot)...].filter { $0 != "." }
                            filtered = head + String(tail)
                        }
                        value = String(filtered.prefix(maxLength))
                    } else {
                        value = String(input.prefix(maxLength))
                    }
                }),
                prompt: Text(placeholder).foregroundStyle(Color(hex: 0xBBBBBB))
            )
            .font(.system(size: 14))
            .foregroundStyle(Color(hex: 0x333333))
            .keyboardType(numeric ? .decimalPad : .default)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.palette.primary.opacity(0.22), lineWidth: 1.5)
            )
        }
    }
}

private struct LedgerHeaderPill: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let background: Color
    let foreground: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(foreground)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 记账主页面

struct LedgerScreen: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var store = LedgerStore.shared

    let contacts: [Contact]
    let onBack: () -> Void

    @State private var loaded = false
    @State private var appliedDemo = false
    @State private var page: LedgerPage = .main
    @State private var viewYear: Int = Calendar.current.component(.year, from: Date())
    @State private var viewMonth: Int = Calendar.current.component(.month, from: Date())

    @State private var showEntrySheet = false
    @State private var editingEntry: LedgerEntry?
    @State private var showMonthlyBudget = false
    @State private var budgetCatName: String?
    @State private var showBudgetCatSheet = false
    @State private var showBookSheet = false
    @State private var editingBook: LedgerBook?
    @State private var showContactBookSheet = false
    @State private var editingContactBook: LedgerBook?

    private var personContacts: [Contact] {
        contacts.filter { !$0.isGroup && $0.chatType != "ai" && $0.name != "占卜聊天" }
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()

            switch page {
            case .main:
                LedgerMainPage(
                    store: store,
                    viewYear: viewYear,
                    viewMonth: viewMonth,
                    onBack: onBack,
                    onPrevMonth: {
                        if viewMonth == 1 {
                            viewMonth = 12
                            viewYear -= 1
                        } else {
                            viewMonth -= 1
                        }
                    },
                    onNextMonth: {
                        if viewMonth == 12 {
                            viewMonth = 1
                            viewYear += 1
                        } else {
                            viewMonth += 1
                        }
                    },
                    onAddEntry: {
                        editingEntry = nil
                        showEntrySheet = true
                    },
                    onEditEntry: { entry in
                        editingEntry = entry
                        showEntrySheet = true
                    },
                    onOpenBooks: { page = .books },
                    onOpenBudget: { page = .budget },
                    onOpenShop: { page = .shop }
                )
            case .books:
                LedgerBooksPage(
                    store: store,
                    contacts: personContacts,
                    onBack: { page = .main },
                    onAddBook: {
                        editingBook = nil
                        showBookSheet = true
                    },
                    onEditBook: { book in
                        editingBook = book
                        showBookSheet = true
                    },
                    onAddContactBook: {
                        editingContactBook = nil
                        showContactBookSheet = true
                    },
                    onEditContactBook: { book in
                        editingContactBook = book
                        showContactBookSheet = true
                    }
                )
            case .budget:
                LedgerBudgetPage(
                    store: store,
                    viewYear: viewYear,
                    viewMonth: viewMonth,
                    onBack: { page = .main },
                    onSetMonthly: { showMonthlyBudget = true },
                    onAddCat: {
                        budgetCatName = nil
                        showBudgetCatSheet = true
                    },
                    onEditCat: { name in
                        budgetCatName = name
                        showBudgetCatSheet = true
                    }
                )
            case .shop:
                LedgerShopPage(contacts: personContacts, onBack: {
                    page = .main
                })
            }

            if showEntrySheet {
                LedgerEntrySheet(
                    entry: editingEntry,
                    books: store.books,
                    onDismiss: {
                        showEntrySheet = false
                        editingEntry = nil
                    },
                    onSave: { entry in
                        if editingEntry == nil {
                            store.addEntry(entry)
                        } else {
                            store.updateEntry(entry)
                        }
                        if let p = LedgerCalc.parseDateParts(entry.date) {
                            viewYear = p.year
                            viewMonth = p.month
                        }
                        showEntrySheet = false
                        editingEntry = nil
                    },
                    onDelete: {
                        if let editingEntry { store.deleteEntry(editingEntry.id) }
                        showEntrySheet = false
                        self.editingEntry = nil
                    }
                )
                .zIndex(2)
            }

            if showMonthlyBudget {
                CardDialogContainer(onDismiss: { showMonthlyBudget = false }) {
                    LedgerAmountDialog(
                        title: "设置月预算",
                        initial: store.budget.monthly > 0 ? store.budget.monthly : nil,
                        onDismiss: { showMonthlyBudget = false },
                        onSave: { amount in
                            var budget = store.budget
                            budget.monthly = amount
                            store.saveBudget(budget)
                            showMonthlyBudget = false
                        }
                    )
                }
                .zIndex(4)
            }

            if showBudgetCatSheet {
                LedgerBudgetCatSheet(
                    initialCat: budgetCatName,
                    currentAmount: budgetCatName.flatMap { store.budget.cats[$0] },
                    isEditing: budgetCatName != nil,
                    onDismiss: { showBudgetCatSheet = false },
                    onDelete: {
                        if let budgetCatName {
                            var budget = store.budget
                            budget.cats.removeValue(forKey: budgetCatName)
                            budget.catOrder.removeAll { $0 == budgetCatName }
                            store.saveBudget(budget)
                            showBudgetCatSheet = false
                        }
                    },
                    onSave: { cat, amount in
                        var budget = store.budget
                        budget.cats[cat] = amount
                        if !budget.catOrder.contains(cat) { budget.catOrder.append(cat) }
                        store.saveBudget(budget)
                        showBudgetCatSheet = false
                    }
                )
                .zIndex(4)
            }

            if showBookSheet {
                LedgerBookSheet(
                    book: editingBook,
                    onDismiss: {
                        showBookSheet = false
                        editingBook = nil
                    },
                    onDelete: {
                        if let editingBook {
                            store.saveBooks(store.books.filter { $0.id != editingBook.id })
                        }
                        showBookSheet = false
                        self.editingBook = nil
                    },
                    onSave: { book in
                        var books = store.books
                        if let index = books.firstIndex(where: { $0.id == book.id }) {
                            books[index] = book
                        } else {
                            books.insert(book, at: 0)
                        }
                        store.saveBooks(books)
                        showBookSheet = false
                        self.editingBook = nil
                    }
                )
                .zIndex(4)
            }

            if showContactBookSheet {
                LedgerContactBookSheet(
                    book: editingContactBook,
                    contacts: personContacts,
                    onDismiss: {
                        showContactBookSheet = false
                        editingContactBook = nil
                    },
                    onDelete: {
                        if let editingContactBook {
                            store.saveBooks(store.books.filter { $0.id != editingContactBook.id })
                        }
                        showContactBookSheet = false
                        self.editingContactBook = nil
                    },
                    onSave: { book in
                        var books = store.books
                        if let index = books.firstIndex(where: { $0.id == book.id }) {
                            books[index] = book
                        } else {
                            books.insert(book, at: 0)
                        }
                        store.saveBooks(books)
                        showContactBookSheet = false
                        self.editingContactBook = nil
                    }
                )
                .zIndex(4)
            }
        }
        .onAppear {
            if !loaded {
                loaded = true
                store.loadIfNeeded()
            }
            if !appliedDemo {
                appliedDemo = true
                if AppEnvironment.demoMode.hasPrefix("ledger-shop") {
                    page = .shop
                } else {
                    switch AppEnvironment.demoMode {
                    case "ledger-entry":
                        showEntrySheet = true
                    case "ledger-books":
                        page = .books
                    case "ledger-budget":
                        page = .budget
                    default:
                        break
                    }
                }
            }
        }
    }
}

// MARK: - 主页

private struct LedgerMainPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject var store: LedgerStore
    let viewYear: Int
    let viewMonth: Int
    let onBack: () -> Void
    let onPrevMonth: () -> Void
    let onNextMonth: () -> Void
    let onAddEntry: () -> Void
    let onEditEntry: (LedgerEntry) -> Void
    let onOpenBooks: () -> Void
    let onOpenBudget: () -> Void
    let onOpenShop: () -> Void

    private var summary: LedgerSummary {
        store.summaryForMonth(year: viewYear, month: viewMonth)
    }

    private var budget: LedgerBudget { store.budget }

    private var computation: BudgetComputation {
        LedgerCalc.computeBudget(year: viewYear, month: viewMonth, entries: summary.entries, budget: budget)
    }

    private var totalBalance: Double { store.bookTotal() }

    private var groups: [LedgerDayGroupData] {
        let sorted = summary.entries.sorted { a, b in
            if a.date != b.date { return a.date > b.date }
            return a.ts > b.ts
        }
        var order: [String] = []
        var map: [String: [LedgerEntry]] = [:]
        for entry in sorted {
            if map[entry.date] == nil { order.append(entry.date) }
            map[entry.date, default: []].append(entry)
        }
        return order.map { LedgerDayGroupData(date: $0, entries: map[$0] ?? []) }
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(spacing: 0) {
                        LedgerShopEntry(onClick: onOpenShop)
                        LedgerBudgetCard(summary: summary, computation: computation, onOpenBudget: onOpenBudget)
                        Spacer().frame(height: 4)
                        monthSwitcher
                        if summary.entries.isEmpty {
                            emptyState
                        } else {
                            ForEach(groups) { group in
                                LedgerDayGroupView(date: group.date, entries: group.entries, books: store.books, onEdit: onEditEntry)
                            }
                        }
                        Spacer().frame(height: 12)
                    }
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                bottomBar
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
                Text("总账 ¥\(ledgerMoney(totalBalance))")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.primary)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.trailing, 6)
            }
            Text("记账")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.text)
        }
        .padding(.horizontal, 4)
        .frame(height: 52)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var monthSwitcher: some View {
        HStack(spacing: 0) {
            Button(action: onPrevMonth) {
                MaterialIcon(name: "ic_chevron_left", size: 18)
                    .foregroundStyle(Color(hex: 0x888888))
                    .frame(width: 30, height: 30)
                    .background(theme.palette.surface, in: Circle())
            }
            .buttonStyle(.plain)
            Text(verbatim: "\(viewYear)年\(viewMonth)月")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(hex: 0x333333))
                .frame(minWidth: 100)
                .padding(.horizontal, 16)
            Button(action: onNextMonth) {
                MaterialIcon(name: "ic_chevron_right", size: 18)
                    .foregroundStyle(Color(hex: 0x888888))
                    .frame(width: 30, height: 30)
                    .background(theme.palette.surface, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            MaterialIcon(name: "ic_receipt_long", size: 48)
                .foregroundStyle(theme.palette.primary.opacity(0.35))
            Spacer().frame(height: 12)
            Text("本月还没有账目，点下方「记一笔」开始记录")
                .font(.system(size: 14))
                .foregroundStyle(Color(hex: 0xBBBBBB))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            Button(action: onAddEntry) {
                Text("+ 记一笔")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            Button(action: onOpenBooks) {
                Text("账本")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.palette.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.primary, lineWidth: 1.5)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(theme.palette.surface.ignoresSafeArea(edges: .bottom))
    }
}

private struct LedgerDayGroupData: Identifiable {
    let date: String
    let entries: [LedgerEntry]
    var id: String { date }
}

private struct LedgerBudgetCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let summary: LedgerSummary
    let computation: BudgetComputation
    let onOpenBudget: () -> Void

    var body: some View {
        Button(action: onOpenBudget) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    LedgerSummaryItem(label: "本月支出", amount: summary.expense, color: ledgerRed)
                    LedgerSummaryItem(label: "本月收入", amount: summary.income, color: ledgerGreen)
                    LedgerSummaryItem(label: "本月结余", amount: summary.balance, color: theme.palette.text)
                }
                Spacer().frame(height: 12)
                Rectangle()
                    .fill(theme.palette.line)
                    .frame(height: 1)
                Spacer().frame(height: 10)

                HStack(alignment: .bottom, spacing: 0) {
                    Text("月度预算")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x999999))
                    Spacer().frame(width: 6)
                    if !computation.has {
                        Text("未设置")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0x666666))
                    } else {
                        Text("已用 ")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0x666666))
                        Text("¥\(ledgerMoney(computation.spent))")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(ledgerRed)
                        Text(" / ¥\(ledgerMoney(computation.monthly))")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0x666666))
                    }
                    Spacer(minLength: 4)
                    if computation.has {
                        Text(computation.rest >= 0 ? "剩余 ¥\(ledgerMoney(computation.rest))" : "超支 ¥\(ledgerMoney(-computation.rest))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(theme.palette.primary)
                            .lineLimit(1)
                    }
                }
                Spacer().frame(height: 7)

                GeometryReader { geo in
                    let pct: CGFloat = computation.monthly > 0
                        ? CGFloat(min(max(computation.spent / computation.monthly, 0.0), 1.0))
                        : 0
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(theme.palette.bg)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: computation.rest < 0
                                        ? [Color(hex: 0xF76D6D), ledgerRed]
                                        : [theme.palette.primary, theme.palette.purpleMuted],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geo.size.width * pct)
                    }
                }
                .frame(height: 6)
                Spacer().frame(height: 6)

                HStack(spacing: 4) {
                    Text(
                        !computation.has
                            ? "点击设置月预算"
                            : "预算进度 \(min(max(Int((computation.spent / computation.monthly) * 100), 0), 100))%"
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.purpleMuted)
                    Spacer(minLength: 4)
                    if computation.has {
                        Text(
                            computation.todayOver
                                ? "今日超支 ¥\(ledgerMoney(computation.todayOverAmount))"
                                : "今日可用 ¥\(ledgerMoney(computation.todayAvailable))"
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(computation.todayOver ? ledgerRed : theme.palette.muted)
                        .lineLimit(1)
                    }
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }
}

private struct LedgerSummaryItem: View {
    @EnvironmentObject private var theme: ThemeStore
    let label: String
    let amount: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Color(hex: 0x999999))
            Spacer().frame(height: 4)
            Text("¥\(ledgerMoney(amount))")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct LedgerDayGroupView: View {
    @EnvironmentObject private var theme: ThemeStore
    let date: String
    let entries: [LedgerEntry]
    let books: [LedgerBook]
    let onEdit: (LedgerEntry) -> Void

    private var dayNet: Double {
        entries.reduce(0.0) { $0 + ($1.type == "income" ? $1.amount : -$1.amount) }
    }

    private var label: String {
        guard let p = LedgerCalc.parseDateParts(date) else { return date }
        let cal = Calendar.current
        let now = Date()
        let isToday = cal.component(.year, from: now) == p.year
            && cal.component(.month, from: now) == p.month
            && cal.component(.day, from: now) == p.day
        return "\(p.month)月\(p.day)日\(isToday ? " 今天" : "")"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(label)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0x999999))
                Spacer()
                Text("\(dayNet >= 0 ? "收" : "支") ¥\(ledgerMoney(abs(dayNet)))")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0xBBBBBB))
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 5)
            ForEach(entries) { entry in
                LedgerEntryRow(
                    entry: entry,
                    bookName: books.first { $0.id == entry.bookId }?.name ?? "",
                    onClick: { onEdit(entry) }
                )
                Spacer().frame(height: 6)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 3)
    }
}

private struct LedgerEntryRow: View {
    @EnvironmentObject private var theme: ThemeStore
    let entry: LedgerEntry
    let bookName: String
    let onClick: () -> Void

    var body: some View {
        let color = ledgerCatColor(entry.type, entry.cat)
        let isIncome = entry.type == "income"
        Button(action: onClick) {
            HStack(spacing: 0) {
                ZStack {
                    Circle().fill(color)
                    Text(String((entry.cat.isEmpty ? "未" : entry.cat).prefix(1)))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 34, height: 34)
                Spacer().frame(width: 10)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        Text(entry.cat.isEmpty ? "未分类" : entry.cat)
                            .font(.system(size: 14))
                            .foregroundStyle(Color(hex: 0x333333))
                        if !bookName.isEmpty {
                            Text(" · \(bookName)")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.muted)
                                .lineLimit(1)
                        }
                    }
                    if !entry.note.isEmpty {
                        Spacer().frame(height: 2)
                        Text(entry.note)
                            .font(.system(size: 11))
                            .foregroundStyle(theme.palette.muted)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(isIncome ? "+" : "-")¥\(ledgerMoney(entry.amount))")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isIncome ? ledgerGreen : Color(hex: 0x333333))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 账本页

private struct LedgerBooksPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject var store: LedgerStore
    let contacts: [Contact]
    let onBack: () -> Void
    let onAddBook: () -> Void
    let onEditBook: (LedgerBook) -> Void
    let onAddContactBook: () -> Void
    let onEditContactBook: (LedgerBook) -> Void

    @State private var orderedBooks: [LedgerBook] = []
    @State private var draggingId: String?
    @State private var dragOffsetY: CGFloat = 0
    @State private var dragStartIndex: Int?
    @State private var initialized = false

    private let itemHeight: CGFloat = 76

    private var totalBalance: Double { store.bookTotal() }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                totalCard
                if store.books.isEmpty {
                    VStack(spacing: 0) {
                        MaterialIcon(name: "ic_account_balance_wallet", size: 48)
                            .foregroundStyle(theme.palette.primary.opacity(0.35))
                        Spacer().frame(height: 12)
                        Text("还没有账本，点右上「添加」新建")
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: 0xBBBBBB))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                    Spacer()
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(orderedBooks) { book in
                                LedgerBookRow(
                                    book: book,
                                    onEdit: {
                                        if book.isContact { onEditContactBook(book) } else { onEditBook(book) }
                                    },
                                    onToggle: {
                                        let list = store.books.map { item in
                                            var copy = item
                                            if item.id == book.id { copy.includeTotal.toggle() }
                                            return copy
                                        }
                                        store.saveBooks(list)
                                    }
                                )
                                .offset(y: draggingId == book.id ? dragOffsetY : 0)
                                .zIndex(draggingId == book.id ? 1 : 0)
                                .gesture(
                                    LongPressGesture(minimumDuration: 0.3)
                                        .sequenced(before: DragGesture(minimumDistance: 0))
                                        .onChanged { value in
                                            switch value {
                                            case .first(true):
                                                draggingId = book.id
                                                dragOffsetY = 0
                                                dragStartIndex = orderedBooks.firstIndex { $0.id == book.id }
                                            case .second(true, let drag):
                                                guard let drag else { return }
                                                if draggingId == nil {
                                                    draggingId = book.id
                                                    dragStartIndex = orderedBooks.firstIndex { $0.id == book.id }
                                                }
                                                guard let startIndex = dragStartIndex else { return }
                                                dragOffsetY = drag.translation.height
                                                let shift = Int((drag.translation.height / itemHeight).rounded())
                                                guard orderedBooks.count > 1 else { return }
                                                let target = min(max(startIndex + shift, 0), orderedBooks.count - 1)
                                                if let current = orderedBooks.firstIndex(where: { $0.id == book.id }), current != target {
                                                    var list = orderedBooks
                                                    let moved = list.remove(at: current)
                                                    list.insert(moved, at: target)
                                                    orderedBooks = list
                                                }
                                            default:
                                                break
                                            }
                                        }
                                        .onEnded { _ in
                                            if draggingId != nil {
                                                draggingId = nil
                                                dragOffsetY = 0
                                                dragStartIndex = nil
                                                store.saveBooks(orderedBooks)
                                            }
                                        }
                                )
                            }
                            Spacer().frame(height: 24)
                        }
                        .padding(.top, 6)
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .onAppear {
            if !initialized {
                initialized = true
                orderedBooks = store.books
            }
        }
        .onChange(of: store.books) { _, newValue in
            if draggingId == nil { orderedBooks = newValue }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Button(action: onBack) {
                MaterialIcon(name: "ic_chevron_left", size: 23)
                    .foregroundStyle(Color(hex: 0x333333))
                    .frame(width: 30, height: 36, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text("账本")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color(hex: 0x333333))
            Spacer(minLength: 0)
            LedgerHeaderPill(text: "＋ 添加", background: theme.palette.soft, foreground: theme.palette.primary, action: onAddBook)
            Spacer().frame(width: 6)
            LedgerHeaderPill(
                text: "联系人账本",
                background: Color(hex: 0xFDEEF3),
                foreground: Color(hex: 0xF76D8D),
                action: onAddContactBook
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(theme.palette.surface.ignoresSafeArea(edges: .top))
    }

    private var totalCard: some View {
        let includeCount = store.books.filter { $0.includeTotal }.count
        let contactCount = store.books.filter { $0.isContact }.count
        return VStack(alignment: .leading, spacing: 0) {
            Text("总账（所有账本汇总）")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.85))
            Spacer().frame(height: 4)
            Text("¥\(ledgerMoney(totalBalance))")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.white)
            Text("\(store.books.count) 个账本 · \(includeCount) 个计入总账" + (contactCount > 0 ? " · \(contactCount) 个联系人" : ""))
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.8))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }
}

private struct LedgerBookRow: View {
    @EnvironmentObject private var theme: ThemeStore
    let book: LedgerBook
    let onEdit: () -> Void
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Text(book.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x333333))
                            .lineLimit(1)
                        if book.isContact {
                            Text("\(book.contactName.isEmpty ? "联系人" : book.contactName)的账本")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Color(hex: 0xF76D8D))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 1)
                                .background(Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                    Spacer().frame(height: 3)
                    Text("¥\(ledgerMoney(book.balance))")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(book.isContact ? Color(hex: 0xF76D8D) : theme.palette.primary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if !book.isContact {
                Text("计入总账")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0x999999))
                Spacer().frame(width: 6)
                LedgerBookSwitch(checked: book.includeTotal, onToggle: onToggle)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }
}

private struct LedgerBookSwitch: View {
    @EnvironmentObject private var theme: ThemeStore
    let checked: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            ZStack(alignment: checked ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(checked ? theme.palette.primary : theme.palette.purpleMuted)
                Circle()
                    .fill(Color.white)
                    .frame(width: 18, height: 18)
                    .padding(3)
            }
            .frame(width: 40, height: 24)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 预算页

private struct LedgerBudgetPage: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject var store: LedgerStore
    let viewYear: Int
    let viewMonth: Int
    let onBack: () -> Void
    let onSetMonthly: () -> Void
    let onAddCat: () -> Void
    let onEditCat: (String) -> Void

    @State private var weekBar = false
    @State private var monthBar = false
    @State private var showHistory = false

    private var budget: LedgerBudget { store.budget }

    private var summary: LedgerSummary {
        store.summaryForMonth(year: viewYear, month: viewMonth)
    }

    private var computation: BudgetComputation {
        LedgerCalc.computeBudget(year: viewYear, month: viewMonth, entries: summary.entries, budget: budget)
    }

    private var spentByCat: [String: Double] {
        var map: [String: Double] = [:]
        for entry in summary.entries where entry.type != "income" {
            let cat = entry.cat.isEmpty ? "其他" : entry.cat
            map[cat, default: 0] += entry.amount
        }
        return map.mapValues { LedgerCalc.round2($0) }
    }

    var body: some View {
        ZStack {
            theme.palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Button(action: onBack) {
                        MaterialIcon(name: "ic_chevron_left", size: 23)
                            .foregroundStyle(Color(hex: 0x333333))
                            .frame(width: 30, height: 36, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Text("预算")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x333333))
                    Spacer(minLength: 0)
                    LedgerHeaderPill(text: "设置月预算", background: theme.palette.soft, foreground: theme.palette.primary, action: onSetMonthly)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(theme.palette.surface.ignoresSafeArea(edges: .top))
                ScrollView {
                    VStack(spacing: 0) {
                        BudgetMonthCard(computation: computation)
                        Spacer().frame(height: 12)
                        BudgetCategorySection(
                            budget: budget,
                            computation: computation,
                            spentByCat: spentByCat,
                            onAdd: onAddCat,
                            onEdit: onEditCat,
                            onDelete: { cat in
                                var next = store.budget
                                next.cats.removeValue(forKey: cat)
                                next.catOrder.removeAll { $0 == cat }
                                store.saveBudget(next)
                            }
                        )
                        Spacer().frame(height: 12)
                        BudgetCalendarSection(
                            year: viewYear,
                            month: viewMonth,
                            computation: computation,
                            entries: summary.entries
                        )
                        Spacer().frame(height: 12)
                        BudgetChartCard(
                            title: "本周购物类型",
                            subtitle: LedgerCalc.weekRangeLabel(),
                            data: LedgerCalc.expenseData(entries: store.entries, start: LedgerCalc.weekStart(), end: LedgerCalc.weekEnd()),
                            bar: weekBar,
                            onToggle: { weekBar.toggle() },
                            onHistory: nil
                        )
                        Spacer().frame(height: 12)
                        BudgetChartCard(
                            title: "本月购物类型",
                            subtitle: "\(viewYear)年\(viewMonth)月",
                            data: currentMonthData,
                            bar: monthBar,
                            onToggle: { monthBar.toggle() },
                            onHistory: { showHistory = true }
                        )
                        Spacer().frame(height: 12)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 20)
                }
                .scrollIndicators(.hidden)
            }

            if showHistory {
                BudgetHistorySheet(
                    store: store,
                    viewYear: viewYear,
                    viewMonth: viewMonth,
                    onDismiss: { showHistory = false }
                )
                .zIndex(3)
            }
        }
    }

    private var currentMonthData: [String: Double] {
        let range = LedgerCalc.monthRange(year: viewYear, month: viewMonth)
        return LedgerCalc.expenseData(entries: store.entries, start: range.start, end: range.end)
    }
}

private struct BudgetMonthCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let computation: BudgetComputation

    var body: some View {
        let pct: CGFloat = computation.monthly > 0
            ? CGFloat(min(max(computation.spent / computation.monthly, 0.0), 1.0))
            : 0
        let ratio: CGFloat = computation.todayDynamic > 0
            ? CGFloat(min(max(computation.todayAvailable / computation.todayDynamic, 0.0), 1.0))
            : 0
        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("月预算剩余")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.9))
                Spacer().frame(height: 4)
                Text(
                    !computation.has
                        ? "未设置月预算"
                        : (computation.rest >= 0 ? "剩余 ¥\(ledgerMoney(computation.rest))" : "超支 ¥\(ledgerMoney(-computation.rest))")
                )
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Spacer().frame(height: 10)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white.opacity(0.3))
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white)
                            .frame(width: geo.size.width * pct)
                    }
                }
                .frame(height: 6)
                Spacer().frame(height: 6)
                Text(
                    !computation.has
                        ? "点击右上「设置月预算」开启"
                        : "预算 ¥\(ledgerMoney(computation.monthly)) · 已用 ¥\(ledgerMoney(computation.spent))"
                )
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(width: 16)
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: ratio)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 1) {
                    Text(computation.todayOver ? "今日超支" : "今日可用")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("¥\(ledgerMoney(computation.todayOver ? computation.todayOverAmount : computation.todayAvailable))")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                }
                .padding(.horizontal, 6)
            }
            .frame(width: 76, height: 76)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }
}

private struct BudgetCategorySection: View {
    @EnvironmentObject private var theme: ThemeStore
    let budget: LedgerBudget
    let computation: BudgetComputation
    let spentByCat: [String: Double]
    let onAdd: () -> Void
    let onEdit: (String) -> Void
    let onDelete: (String) -> Void

    var body: some View {
        let ordered = budget.orderedCats()
        let totalCat = budget.cats.values.reduce(0.0, +)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("分类预算")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                Text("本月支出共 ¥\(ledgerMoney(computation.spent))")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.palette.primary)
            }
            Spacer().frame(height: 8)

            if !computation.has {
                Text("设置月预算后查看")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.purpleMuted)
            } else if budget.cats.isEmpty {
                Text("未设置分类预算")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.purpleMuted)
            } else {
                let over = totalCat > computation.monthly
                let denom = over ? totalCat : computation.monthly
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        ForEach(Array(ordered.enumerated()), id: \.offset) { _, item in
                            if denom > 0 && item.amount > 0 {
                                Rectangle()
                                    .fill(ledgerCatColor("expense", item.name))
                                    .frame(width: geo.size.width * CGFloat(item.amount / denom))
                            }
                        }
                    }
                    .background(theme.palette.soft)
                }
                .frame(height: 8)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                Spacer().frame(height: 6)
                FlowLayout(spacing: 8, lineSpacing: 3) {
                    ForEach(Array(ordered.enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 3) {
                            Circle()
                                .fill(ledgerCatColor("expense", item.name))
                                .frame(width: 6, height: 6)
                            Text("\(item.name) ¥\(ledgerMoney(item.amount))")
                                .font(.system(size: 10))
                                .foregroundStyle(theme.palette.muted)
                        }
                    }
                }
                Text(
                    over
                        ? "分类合计 ¥\(ledgerMoney(totalCat)) · 超出月预算"
                        : "已分配 ¥\(ledgerMoney(totalCat)) / 未分配 ¥\(ledgerMoney(max(0.0, computation.monthly - totalCat)))"
                )
                .font(.system(size: 10))
                .foregroundStyle(theme.palette.muted)
            }

            Spacer().frame(height: 8)
            if budget.cats.isEmpty {
                Text("还没有分类预算，点下方添加")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0xBBBBBB))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            } else {
                ForEach(Array(ordered.enumerated()), id: \.offset) { _, item in
                    let cat = item.name
                    let amount = item.amount
                    let spent = spentByCat[cat] ?? 0.0
                    let pct: CGFloat = amount > 0 ? CGFloat(min(max(spent / amount, 0.0), 1.0)) : 0
                    let over = spent > amount
                    HStack(spacing: 0) {
                        ZStack {
                            Circle().fill(ledgerCatColor("expense", cat))
                            Text(String(cat.prefix(1)))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(width: 28, height: 28)
                        Spacer().frame(width: 10)
                        Button {
                            onEdit(cat)
                        } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(cat)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Color(hex: 0x333333))
                                Spacer().frame(height: 4)
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(theme.palette.soft)
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(over ? ledgerRed : theme.palette.primary)
                                            .frame(width: geo.size.width * pct)
                                    }
                                }
                                .frame(height: 4)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Spacer().frame(width: 8)
                        Text("¥\(ledgerMoney(spent)) / ¥\(ledgerMoney(amount))")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(hex: 0x999999))
                            .lineLimit(1)
                        Spacer().frame(width: 4)
                        Button {
                            onDelete(cat)
                        } label: {
                            MaterialIcon(name: "ic_close", size: 20)
                                .foregroundStyle(Color(hex: 0xCCCCCC))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 6)
                }
            }
            Spacer().frame(height: 6)
            Button(action: onAdd) {
                Text("＋ 添加分类预算")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct BudgetCalendarSection: View {
    @EnvironmentObject private var theme: ThemeStore
    let year: Int
    let month: Int
    let computation: BudgetComputation
    let entries: [LedgerEntry]

    private let weekdays = ["日", "一", "二", "三", "四", "五", "六"]

    private var isCurrent: Bool {
        let now = Date()
        return Calendar.current.component(.year, from: now) == year && Calendar.current.component(.month, from: now) == month
    }

    private var spentByDay: [Int: Double] {
        var map: [Int: Double] = [:]
        for entry in entries where entry.type != "income" {
            guard let p = LedgerCalc.parseDateParts(entry.date) else { continue }
            map[p.day, default: 0] += entry.amount
        }
        return map.mapValues { LedgerCalc.round2($0) }
    }

    private var cells: [Int?] {
        let first = LedgerCalc.firstWeekdayOfMonth(year: year, month: month)
        var list: [Int?] = Array(repeating: nil, count: max(first - 1, 0))
        let days = LedgerCalc.daysInMonth(year, month)
        if days > 0 {
            for day in 1...days { list.append(day) }
        }
        while list.count % 7 != 0 { list.append(nil) }
        return list
    }

    private var rightText: String {
        if !computation.has { return "动态日预算 ¥0.00" }
        if isCurrent && computation.todayOver { return "已超日预算 ¥\(ledgerMoney(computation.todayOverAmount))" }
        if isCurrent { return "今日可用 ¥\(ledgerMoney(computation.todayAvailable)) / 日预算 ¥\(ledgerMoney(computation.todayDynamic))" }
        return "日均 ¥\(ledgerMoney(computation.dayAvg))"
    }

    var body: some View {
        let rowCount = cells.count / 7
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("动态日预算")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer(minLength: 4)
                Text(rightText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isCurrent && computation.todayOver ? ledgerRed : theme.palette.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer().frame(height: 8)
            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 11))
                        .foregroundStyle(Color(hex: 0xAAAAAA))
                        .frame(maxWidth: .infinity)
                }
            }
            Spacer().frame(height: 4)
            if rowCount > 0 {
                ForEach(0..<rowCount, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { col in
                            let idx = row * 7 + col
                            if idx < cells.count, let day = cells[idx] {
                                dayCell(day)
                            } else {
                                Color.clear.frame(maxWidth: .infinity).frame(height: 46)
                            }
                        }
                    }
                    Spacer().frame(height: 4)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func dayCell(_ day: Int) -> some View {
        let spent = spentByDay[day] ?? 0.0
        let dayBudget = computation.calBudgets[day] ?? computation.dayAvg
        let today = isCurrent && Calendar.current.component(.day, from: Date()) == day
        let over = computation.has && spent > dayBudget
        VStack(spacing: 1) {
            Text("\(day)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(today ? Color.white : Color(hex: 0x444444))
            Text(spent > 0 ? ledgerMoney(spent) : "")
                .font(.system(size: 9))
                .foregroundStyle(today ? Color.white.opacity(0.85) : (over ? ledgerRed : theme.palette.purpleMuted))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .frame(height: 46)
        .background(
            today ? theme.palette.primary : (over ? Color(hex: 0xFDECEC) : theme.palette.bg),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
    }
}

private struct BudgetChartCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let subtitle: String
    let data: [String: Double]
    let bar: Bool
    let onToggle: () -> Void
    let onHistory: (() -> Void)?

    var body: some View {
        let total = data.values.reduce(0.0, +)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                if let onHistory {
                    Button(action: onHistory) {
                        Text("往期")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.palette.muted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Button(action: onToggle) {
                    Text(bar ? "饼图" : "柱状图")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.primary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 4)
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(theme.palette.muted)
            Spacer().frame(height: 10)

            if data.isEmpty || total <= 0 {
                Text("暂无购物记录")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0xBBBBBB))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else if bar {
                let slices = ledgerSlices(data)
                let maxValue = slices.first?.amount ?? 1
                VStack(spacing: 0) {
                    ForEach(slices) { item in
                        HStack(spacing: 0) {
                            Text(item.name)
                                .font(.system(size: 12))
                                .foregroundStyle(Color(hex: 0x333333))
                                .frame(width: 48, alignment: .leading)
                            GeometryReader { geo in
                                let fraction = max(min(CGFloat(item.amount / max(maxValue, 0.0001)), 1.0), 0.05)
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(theme.palette.soft)
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(ledgerCatColor("expense", item.name))
                                        .frame(width: geo.size.width * fraction)
                                }
                            }
                            .frame(height: 6)
                            Spacer().frame(width: 8)
                            Text("¥\(ledgerMoney(item.amount))")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.palette.muted)
                                .frame(width: 64, alignment: .trailing)
                        }
                        .padding(.vertical, 5)
                    }
                }
            } else {
                let slices = ledgerSlices(data)
                HStack(alignment: .center, spacing: 0) {
                    ZStack {
                        LedgerPieChart(slices: slices, total: total)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 112 * 0.6, height: 112 * 0.6)
                        VStack(spacing: 1) {
                            Text("¥\(ledgerMoney(total))")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Color(hex: 0x333333))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Text("支出")
                                .font(.system(size: 9))
                                .foregroundStyle(theme.palette.muted)
                        }
                        .padding(.horizontal, 10)
                    }
                    .frame(width: 112, height: 112)
                    Spacer().frame(width: 16)
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(slices.prefix(6).enumerated()), id: \.offset) { _, item in
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(ledgerCatColor("expense", item.name))
                                    .frame(width: 7, height: 7)
                                Text(item.name)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color(hex: 0x666666))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text("¥\(ledgerMoney(item.amount))")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Color(hex: 0x333333))
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct LedgerPieChart: View {
    let slices: [LedgerSlice]
    let total: Double

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2
            var start = Angle.degrees(-90)
            for item in slices {
                let sweepDeg = 360.0 * (total > 0 ? item.amount / total : 0)
                let end = start + Angle.degrees(sweepDeg)
                var path = Path()
                path.move(to: center)
                path.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
                path.closeSubpath()
                context.fill(path, with: .color(ledgerCatColor("expense", item.name)))
                start = end
            }
        }
    }
}

private struct LedgerHistoryMonth: Identifiable {
    let id: String
    let label: String
    let total: Double
    let data: [String: Double]
}

private struct BudgetHistorySheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject var store: LedgerStore
    let viewYear: Int
    let viewMonth: Int
    let onDismiss: () -> Void

    @State private var bar = false

    private var months: [LedgerHistoryMonth] {
        let cal = Calendar.current
        let now = Date()
        var result: [LedgerHistoryMonth] = []
        for offset in 1...6 {
            guard let base = cal.date(byAdding: .month, value: -offset, to: now) else { continue }
            let year = cal.component(.year, from: base)
            let month = cal.component(.month, from: base)
            let range = LedgerCalc.monthRange(year: year, month: month)
            let data = LedgerCalc.expenseData(entries: store.entries, start: range.start, end: range.end)
            let total = LedgerCalc.round2(data.values.reduce(0.0, +))
            if total > 0 {
                result.append(LedgerHistoryMonth(id: "\(year)-\(month)", label: "\(year)年\(month)月", total: total, data: data))
            }
        }
        return result
    }

    var body: some View {
        LedgerBottomSheet(onDismiss: onDismiss) {
            HStack {
                Text("往期购物类型")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                LedgerSheetCloseButton(onDismiss: onDismiss)
            }
            Spacer().frame(height: 10)
            HStack(spacing: 0) {
                historyTab("饼图", selected: !bar) { bar = false }
                historyTab("柱状图", selected: bar) { bar = true }
            }
            .padding(3)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Spacer().frame(height: 12)

            if months.isEmpty {
                Text("还没有往期购物记录")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0x999999))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                ForEach(months) { item in
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(item.label)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color(hex: 0x333333))
                            Spacer()
                            Text("¥\(ledgerMoney(item.total))")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: 0x333333))
                        }
                        Spacer().frame(height: 8)
                        CompactHistoryChart(data: item.data, bar: bar)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.line, lineWidth: 0.5)
                    )
                    .padding(.bottom, 10)
                }
            }
        }
    }

    private func historyTab(_ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(selected ? .white : theme.palette.muted)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(selected ? theme.palette.primary : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct CompactHistoryChart: View {
    @EnvironmentObject private var theme: ThemeStore
    let data: [String: Double]
    let bar: Bool

    var body: some View {
        let slices = ledgerSlices(data)
        let total = data.values.reduce(0.0, +)
        if bar {
            let maxValue = slices.first?.amount ?? 1
            VStack(spacing: 0) {
                ForEach(Array(slices.prefix(5).enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 0) {
                        Text(item.name)
                            .font(.system(size: 11))
                            .foregroundStyle(Color(hex: 0x666666))
                            .frame(width: 48, alignment: .leading)
                        GeometryReader { geo in
                            let fraction = max(min(CGFloat(item.amount / max(maxValue, 0.0001)), 1.0), 0.05)
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(theme.palette.soft)
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(ledgerCatColor("expense", item.name))
                                    .frame(width: geo.size.width * fraction)
                            }
                        }
                        .frame(height: 5)
                        Spacer().frame(width: 8)
                        Text("¥\(ledgerMoney(item.amount))")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.palette.muted)
                            .frame(width: 64, alignment: .trailing)
                    }
                    .padding(.vertical, 3)
                }
            }
        } else {
            HStack(alignment: .center, spacing: 0) {
                ZStack {
                    LedgerPieChart(slices: slices, total: total)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 86 * 0.6, height: 86 * 0.6)
                    Text("支出")
                        .font(.system(size: 9))
                        .foregroundStyle(theme.palette.muted)
                }
                .frame(width: 86, height: 86)
                Spacer().frame(width: 14)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(slices.prefix(4).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(ledgerCatColor("expense", item.name))
                                .frame(width: 6, height: 6)
                            Text(item.name)
                                .font(.system(size: 11))
                                .foregroundStyle(Color(hex: 0x666666))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("¥\(ledgerMoney(item.amount))")
                                .font(.system(size: 11))
                                .foregroundStyle(Color(hex: 0x333333))
                        }
                        .padding(.vertical, 2)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - 记一笔 / 编辑账单

private struct LedgerEntrySheet: View {
    @EnvironmentObject private var theme: ThemeStore
    let entry: LedgerEntry?
    let books: [LedgerBook]
    let onDismiss: () -> Void
    let onSave: (LedgerEntry) -> Void
    let onDelete: (() -> Void)?

    @State private var showDeleteConfirm = false
    @State private var type: String
    @State private var amountText: String
    @State private var cat: String
    @State private var note: String
    @State private var date: String
    @State private var bookId: String?
    @State private var showCalendar = false

    init(
        entry: LedgerEntry?,
        books: [LedgerBook],
        onDismiss: @escaping () -> Void,
        onSave: @escaping (LedgerEntry) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.entry = entry
        self.books = books
        self.onDismiss = onDismiss
        self.onSave = onSave
        self.onDelete = onDelete
        _type = State(initialValue: entry?.type ?? "expense")
        let initialAmount: String
        if let amount = entry?.amount {
            initialAmount = amount.truncatingRemainder(dividingBy: 1.0) == 0.0 ? String(Int(amount)) : ledgerMoney(amount)
        } else {
            initialAmount = ""
        }
        _amountText = State(initialValue: initialAmount)
        _cat = State(initialValue: entry?.cat ?? ledgerExpenseCats.first?.name ?? "餐饮")
        _note = State(initialValue: entry?.note ?? "")
        _date = State(initialValue: entry?.date ?? LedgerCalc.todayString())
        let initialBook = entry?.bookId ?? books.first?.id
        _bookId = State(initialValue: initialBook)
    }

    var body: some View {
        ZStack {
            LedgerBottomSheet(onDismiss: onDismiss) {
                header
                Spacer().frame(height: 12)
                HStack(spacing: 8) {
                    LedgerTypeTab(text: "支出", active: type == "expense", isExpense: true) {
                        type = "expense"
                        cat = ledgerExpenseCats.first?.name ?? "餐饮"
                    }
                    LedgerTypeTab(text: "收入", active: type == "income", isExpense: false) {
                        type = "income"
                        cat = ledgerIncomeCats.first?.name ?? "工资"
                    }
                }
                Spacer().frame(height: 12)
                amountRow
                Rectangle()
                    .fill(theme.palette.line)
                    .frame(height: 1)
                Spacer().frame(height: 12)
                categoryGrid
                Spacer().frame(height: 8)

                Text("账本")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0x888888))
                Spacer().frame(height: 6)
                bookRow
                Spacer().frame(height: 14)

                Text("日期")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0x888888))
                Spacer().frame(height: 6)
                Button {
                    showCalendar = true
                } label: {
                    HStack {
                        Text(date.isEmpty ? "选择日期" : LedgerCalc.formatDateCN(date))
                            .font(.system(size: 14))
                            .foregroundStyle(date.isEmpty ? Color(hex: 0xBBBBBB) : Color(hex: 0x333333))
                        Spacer()
                        MaterialIcon(name: "ic_calendar_today", size: 16)
                            .foregroundStyle(theme.palette.muted)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(theme.palette.primary.opacity(0.22), lineWidth: 1.5)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer().frame(height: 14)

                TextField(
                    "",
                    text: Binding(get: { note }, set: { note = String($0.prefix(30)) }),
                    prompt: Text("备注（可选）").foregroundStyle(Color(hex: 0xBBBBBB))
                )
                .font(.system(size: 14))
                .foregroundStyle(Color(hex: 0x333333))
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.palette.primary.opacity(0.22), lineWidth: 1.5)
                )
                Spacer().frame(height: 14)

                Button {
                    if let amount = Double(amountText), amount > 0 {
                        let rounded = LedgerCalc.round2(amount)
                        onSave(LedgerEntry(
                            id: entry?.id ?? LedgerStore.newId(),
                            type: type,
                            amount: rounded,
                            cat: cat,
                            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                            ts: Int64(Date().timeIntervalSince1970 * 1000),
                            date: date.isEmpty ? LedgerCalc.todayString() : date,
                            bookId: bookId
                        ))
                    }
                } label: {
                    Text("保存")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

                if entry != nil && onDelete != nil {
                    Spacer().frame(height: 10)
                    Button {
                        showDeleteConfirm = true
                    } label: {
                        Text("删除这笔账单")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color(hex: 0xC75B6E))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color(hex: 0xFBE9EC), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            if showCalendar {
                CardDialogContainer(onDismiss: { showCalendar = false }) {
                    LedgerCalendarCard(selected: date, onDismiss: { showCalendar = false }, onPick: { picked in
                        date = picked
                        showCalendar = false
                    })
                }
                .zIndex(2)
            }

            if showDeleteConfirm {
                CardDialogContainer(onDismiss: { showDeleteConfirm = false }) {
                    ConfirmCardView(
                        title: "删除这笔账单？",
                        text: "删除后将无法恢复",
                        confirmText: "删除",
                        danger: true,
                        onConfirm: {
                            showDeleteConfirm = false
                            onDelete?()
                        },
                        onDismiss: { showDeleteConfirm = false }
                    )
                }
                .zIndex(3)
            }
        }
    }

    private var header: some View {
        HStack {
            Text(entry == nil ? "记一笔" : "编辑账单")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color(hex: 0x333333))
            Spacer()
            LedgerSheetCloseButton(onDismiss: onDismiss)
        }
    }

    private var amountRow: some View {
        HStack(spacing: 4) {
            Text("¥")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color(hex: 0x333333))
            TextField(
                "",
                text: Binding(get: { amountText }, set: { value in
                    let filtered = String(value.filter { $0.isNumber || $0 == "." })
                    let parts = filtered.split(separator: ".", omittingEmptySubsequences: false)
                    if parts.count > 2 {
                        amountText = String(parts[0]) + "." + parts.dropFirst().joined()
                    } else {
                        amountText = String(filtered.prefix(12))
                    }
                }),
                prompt: Text("0.00").foregroundStyle(Color(hex: 0xCCCCCC))
            )
            .font(.system(size: 30, weight: .bold))
            .foregroundStyle(Color(hex: 0x333333))
            .keyboardType(.decimalPad)
            .tint(theme.palette.primary)
            .frame(maxWidth: .infinity)
        }
        .padding(.bottom, 8)
    }

    private var categoryGrid: some View {
        let gridCats = ledgerCatsFor(type)
        let chunkCount = (gridCats.count + 3) / 4
        return VStack(spacing: 4) {
            ForEach(0..<max(chunkCount, 0), id: \.self) { rowIndex in
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { col in
                        let index = rowIndex * 4 + col
                        if index < gridCats.count {
                            let item = gridCats[index]
                            Button {
                                cat = item.name
                            } label: {
                                VStack(spacing: 0) {
                                    ZStack {
                                        Circle()
                                            .fill(item.color)
                                            .frame(width: 30, height: 30)
                                        Text(String(item.name.prefix(1)))
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white)
                                    }
                                    Spacer().frame(height: 5)
                                    Text(item.name)
                                        .font(.system(size: 11, weight: cat == item.name ? .semibold : .regular))
                                        .foregroundStyle(cat == item.name ? Color(hex: 0x333333) : Color(hex: 0x888888))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    cat == item.name ? theme.palette.bg : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var bookRow: some View {
        if books.isEmpty {
            Text("无账本")
                .font(.system(size: 13))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(theme.palette.primary, in: Capsule())
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(books) { book in
                        let active = book.id == bookId
                        Button {
                            bookId = book.id
                        } label: {
                            Text(book.name)
                                .font(.system(size: 13, weight: active ? .semibold : .regular))
                                .foregroundStyle(active ? Color.white : Color(hex: 0x666666))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(active ? theme.palette.primary : theme.palette.bg, in: Capsule())
                                .overlay(
                                    Capsule().stroke(active ? theme.palette.primary : theme.palette.primary.opacity(0.22), lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct LedgerTypeTab: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String
    let active: Bool
    let isExpense: Bool
    let onClick: () -> Void

    var body: some View {
        let bg: Color = active ? (isExpense ? Color(hex: 0xFDE8E8) : Color(hex: 0xE2F5EC)) : theme.palette.bg
        let fg: Color = active ? (isExpense ? ledgerRed : ledgerGreen) : Color(hex: 0x888888)
        Button(action: onClick) {
            Text(text)
                .font(.system(size: 14, weight: active ? .semibold : .regular))
                .foregroundStyle(fg)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 设置月预算（居中金额弹窗）

private struct LedgerAmountDialog: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    let initial: Double?
    let onDismiss: () -> Void
    let onSave: (Double) -> Void

    @State private var text: String

    init(title: String, initial: Double?, onDismiss: @escaping () -> Void, onSave: @escaping (Double) -> Void) {
        self.title = title
        self.initial = initial
        self.onDismiss = onDismiss
        self.onSave = onSave
        let value: String
        if let initial {
            value = initial.truncatingRemainder(dividingBy: 1.0) == 0.0 ? String(Int(initial)) : ledgerMoney(initial)
        } else {
            value = ""
        }
        _text = State(initialValue: value)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color(hex: 0x333333))
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Spacer().frame(height: 14)
            HStack(spacing: 4) {
                Text("¥")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                TextField(
                    "",
                    text: Binding(get: { text }, set: { value in
                        var filtered = String(value.filter { $0.isNumber || $0 == "." })
                        if let firstDot = filtered.firstIndex(of: ".") {
                            let head = String(filtered[...firstDot])
                            let tail = filtered[filtered.index(after: firstDot)...].filter { $0 != "." }
                            filtered = head + String(tail)
                        }
                        text = String(filtered.prefix(12))
                    }),
                    prompt: Text("0.00").foregroundStyle(Color(hex: 0xCCCCCC))
                )
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Color(hex: 0x333333))
                .keyboardType(.decimalPad)
                .tint(theme.palette.primary)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Spacer().frame(height: 14)
            HStack(spacing: 10) {
                Button(action: onDismiss) {
                    Text("取消")
                        .font(.system(size: 14))
                        .foregroundStyle(theme.palette.deep)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(theme.palette.soft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                Button {
                    if let amount = Double(text), amount > 0 {
                        onSave(LedgerCalc.round2(amount))
                    }
                } label: {
                    Text("保存")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(theme.palette.primary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 添加 / 编辑分类预算

private struct LedgerBudgetCatSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    let initialCat: String?
    let currentAmount: Double?
    let isEditing: Bool
    let onDismiss: () -> Void
    let onDelete: () -> Void
    let onSave: (String, Double) -> Void

    @State private var selectedCat: String
    @State private var amountText: String

    init(
        initialCat: String?,
        currentAmount: Double?,
        isEditing: Bool,
        onDismiss: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onSave: @escaping (String, Double) -> Void
    ) {
        self.initialCat = initialCat
        self.currentAmount = currentAmount
        self.isEditing = isEditing
        self.onDismiss = onDismiss
        self.onDelete = onDelete
        self.onSave = onSave
        _selectedCat = State(initialValue: initialCat ?? ledgerExpenseCats.first?.name ?? "餐饮")
        let value: String
        if let currentAmount {
            value = currentAmount.truncatingRemainder(dividingBy: 1.0) == 0.0 ? String(Int(currentAmount)) : ledgerMoney(currentAmount)
        } else {
            value = ""
        }
        _amountText = State(initialValue: value)
    }

    var body: some View {
        LedgerBottomSheet(onDismiss: onDismiss) {
            HStack {
                Text(isEditing ? "编辑分类预算" : "添加分类预算")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                LedgerSheetCloseButton(onDismiss: onDismiss)
            }
            Spacer().frame(height: 12)
            Text("支出分类")
                .font(.system(size: 13))
                .foregroundStyle(Color(hex: 0x888888))
            Spacer().frame(height: 6)
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(ledgerExpenseCats) { item in
                    let active = item.name == selectedCat
                    Button {
                        selectedCat = item.name
                    } label: {
                        Text(item.name)
                            .font(.system(size: 13))
                            .foregroundStyle(active ? Color.white : Color(hex: 0x666666))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(active ? theme.palette.primary : theme.palette.bg, in: Capsule())
                            .overlay(
                                Capsule().stroke(active ? theme.palette.primary : theme.palette.primary.opacity(0.22), lineWidth: 1.5)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer().frame(height: 14)
            HStack(spacing: 4) {
                Text("¥")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                TextField(
                    "",
                    text: Binding(get: { amountText }, set: { value in
                        var filtered = String(value.filter { $0.isNumber || $0 == "." })
                        if let firstDot = filtered.firstIndex(of: ".") {
                            let head = String(filtered[...firstDot])
                            let tail = filtered[filtered.index(after: firstDot)...].filter { $0 != "." }
                            filtered = head + String(tail)
                        }
                        amountText = String(filtered.prefix(12))
                    }),
                    prompt: Text("0.00").foregroundStyle(Color(hex: 0xCCCCCC))
                )
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Color(hex: 0x333333))
                .keyboardType(.decimalPad)
                .tint(theme.palette.primary)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Spacer().frame(height: 14)
            Button {
                if let amount = Double(amountText), amount > 0 {
                    onSave(selectedCat, LedgerCalc.round2(amount))
                }
            } label: {
                Text("保存")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            if isEditing {
                Spacer().frame(height: 10)
                Button(action: onDelete) {
                    Text("删除该分类预算")
                        .font(.system(size: 14))
                        .foregroundStyle(ledgerRed)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color(hex: 0xFDEAEA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 添加 / 编辑账本

private struct LedgerBookSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    let book: LedgerBook?
    let onDismiss: () -> Void
    let onDelete: () -> Void
    let onSave: (LedgerBook) -> Void

    @State private var name: String
    @State private var balanceText: String
    @State private var includeTotal: Bool

    init(book: LedgerBook?, onDismiss: @escaping () -> Void, onDelete: @escaping () -> Void, onSave: @escaping (LedgerBook) -> Void) {
        self.book = book
        self.onDismiss = onDismiss
        self.onDelete = onDelete
        self.onSave = onSave
        _name = State(initialValue: book?.name ?? "")
        let value: String
        if let balance = book?.balance {
            value = balance.truncatingRemainder(dividingBy: 1.0) == 0.0 ? String(Int(balance)) : ledgerMoney(balance)
        } else {
            value = ""
        }
        _balanceText = State(initialValue: value)
        _includeTotal = State(initialValue: book?.includeTotal ?? true)
    }

    var body: some View {
        LedgerBottomSheet(onDismiss: onDismiss) {
            HStack {
                Text(book == nil ? "添加账本" : "编辑账本")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                LedgerSheetCloseButton(onDismiss: onDismiss)
            }
            Spacer().frame(height: 12)
            LedgerLabeledInput(label: "账本名称", value: $name, placeholder: "如：微信、余额宝", maxLength: 12)
            Spacer().frame(height: 12)
            LedgerLabeledInput(label: "账本余额（元）", value: $balanceText, placeholder: "0.00", maxLength: 12, numeric: true)
            Spacer().frame(height: 10)
            HStack {
                Text("计入总账")
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                LedgerBookSwitch(checked: includeTotal, onToggle: { includeTotal.toggle() })
            }
            Spacer().frame(height: 14)
            Button {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    onSave(LedgerBook(
                        id: book?.id ?? "bk_\(Int64(Date().timeIntervalSince1970 * 1000))",
                        name: trimmed,
                        balance: LedgerCalc.round2(Double(balanceText) ?? 0.0),
                        includeTotal: includeTotal,
                        isContact: false
                    ))
                }
            } label: {
                Text("保存")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            if book != nil {
                Spacer().frame(height: 10)
                Button(action: onDelete) {
                    Text("删除该账本")
                        .font(.system(size: 14))
                        .foregroundStyle(ledgerRed)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color(hex: 0xFDEAEA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 添加 / 编辑联系人账本

private struct LedgerContactBookSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    let book: LedgerBook?
    let contacts: [Contact]
    let onDismiss: () -> Void
    let onDelete: () -> Void
    let onSave: (LedgerBook) -> Void

    @State private var name: String
    @State private var contactName: String
    @State private var balanceText: String

    init(
        book: LedgerBook?,
        contacts: [Contact],
        onDismiss: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onSave: @escaping (LedgerBook) -> Void
    ) {
        self.book = book
        self.contacts = contacts
        self.onDismiss = onDismiss
        self.onDelete = onDelete
        self.onSave = onSave
        _name = State(initialValue: book?.name ?? "")
        _contactName = State(initialValue: book?.contactName ?? "")
        let value: String
        if let balance = book?.balance {
            value = balance.truncatingRemainder(dividingBy: 1.0) == 0.0 ? String(Int(balance)) : ledgerMoney(balance)
        } else {
            value = ""
        }
        _balanceText = State(initialValue: value)
    }

    var body: some View {
        LedgerBottomSheet(onDismiss: onDismiss) {
            HStack {
                Text(book == nil ? "添加联系人账本" : "编辑联系人账本")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                LedgerSheetCloseButton(onDismiss: onDismiss)
            }
            Spacer().frame(height: 12)
            LedgerLabeledInput(label: "账本名称", value: $name, placeholder: "账本名称，如：恋爱基金", maxLength: 12)
            Spacer().frame(height: 12)
            Text("选择联系人")
                .font(.system(size: 13))
                .foregroundStyle(Color(hex: 0x888888))
            Spacer().frame(height: 6)
            if contacts.isEmpty {
                Text("暂无联系人")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0xBBBBBB))
            } else {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(contacts) { contact in
                        let active = contact.name == contactName
                        Button {
                            contactName = contact.name
                        } label: {
                            Text(contact.name)
                                .font(.system(size: 13))
                                .foregroundStyle(active ? Color.white : Color(hex: 0xF76D8D))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(active ? theme.palette.primary : Color(hex: 0xFDEEF3), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(active ? theme.palette.primary : Color(hex: 0xF5D4DF), lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Spacer().frame(height: 12)
            LedgerLabeledInput(label: "初始余额（元，可选）", value: $balanceText, placeholder: "0.00", maxLength: 12, numeric: true)
            Spacer().frame(height: 8)
            HStack(spacing: 4) {
                MaterialIcon(name: "ic_info", size: 14)
                    .foregroundStyle(theme.palette.muted)
                Text("联系人账本不计入总账")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.muted)
            }
            Spacer().frame(height: 14)
            Button {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    onSave(LedgerBook(
                        id: book?.id ?? "bk_\(Int64(Date().timeIntervalSince1970 * 1000))",
                        name: trimmed,
                        balance: LedgerCalc.round2(Double(balanceText) ?? 0.0),
                        includeTotal: false,
                        isContact: true,
                        contactName: contactName
                    ))
                }
            } label: {
                Text("保存")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            if book != nil {
                Spacer().frame(height: 10)
                Button(action: onDelete) {
                    Text("删除该账本")
                        .font(.system(size: 14))
                        .foregroundStyle(ledgerRed)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color(hex: 0xFDEAEA), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 选择日期卡片

private struct LedgerCalendarCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let selected: String
    let onDismiss: () -> Void
    let onPick: (String) -> Void

    @State private var year: Int
    @State private var month: Int

    init(selected: String, onDismiss: @escaping () -> Void, onPick: @escaping (String) -> Void) {
        self.selected = selected
        self.onDismiss = onDismiss
        self.onPick = onPick
        let cal = Calendar.current
        let base = LedgerCalc.parseDate(selected) ?? Date()
        _year = State(initialValue: cal.component(.year, from: base))
        _month = State(initialValue: cal.component(.month, from: base))
    }

    private var startOffset: Int {
        (LedgerCalc.firstWeekdayOfMonth(year: year, month: month) + 5) % 7
    }

    private var cells: [Int?] {
        var list: [Int?] = Array(repeating: nil, count: max(startOffset, 0))
        let days = LedgerCalc.daysInMonth(year, month)
        if days > 0 {
            for day in 1...days { list.append(day) }
        }
        while list.count % 7 != 0 { list.append(nil) }
        return list
    }

    var body: some View {
        let today = LedgerCalc.todayString()
        let rowCount = cells.count / 7
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("选择日期")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                Spacer()
                LedgerSheetCloseButton(onDismiss: onDismiss)
            }
            Spacer().frame(height: 10)
            HStack {
                Button {
                    if month == 1 {
                        month = 12
                        year -= 1
                    } else {
                        month -= 1
                    }
                } label: {
                    MaterialIcon(name: "ic_chevron_left", size: 18)
                        .foregroundStyle(Color(hex: 0x666666))
                        .frame(width: 34, height: 34)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                Text(verbatim: "\(year)年\(month)月")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x333333))
                    .frame(maxWidth: .infinity)
                Button {
                    if month == 12 {
                        month = 1
                        year += 1
                    } else {
                        month += 1
                    }
                } label: {
                    MaterialIcon(name: "ic_chevron_right", size: 18)
                        .foregroundStyle(Color(hex: 0x666666))
                        .frame(width: 34, height: 34)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 8)
            HStack(spacing: 0) {
                ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { label in
                    Text(label)
                        .font(.system(size: 12))
                        .foregroundStyle(Color(hex: 0xAAAAAA))
                        .frame(maxWidth: .infinity)
                }
            }
            Spacer().frame(height: 4)
            if rowCount > 0 {
                ForEach(0..<rowCount, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { col in
                            let index = row * 7 + col
                            if index < cells.count, let day = cells[index] {
                                dayCell(day: day, today: today)
                            } else {
                                Color.clear.frame(maxWidth: .infinity).frame(height: 40)
                            }
                        }
                    }
                }
            }
            Spacer().frame(height: 10)
            HStack(spacing: 10) {
                Button {
                    onPick(today)
                } label: {
                    Text("今天")
                        .font(.system(size: 14))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(
                            LinearGradient(colors: [theme.palette.deep, theme.palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                Button {
                    onPick("")
                } label: {
                    Text("清除")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0x666666))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(theme.palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(theme.palette.primary.opacity(0.22), lineWidth: 1.5)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func dayCell(day: Int, today: String) -> some View {
        let dateStr = LedgerCalc.dateString(year: year, month: month, day: day)
        let isSelected = dateStr == selected
        let isToday = dateStr == today
        Button {
            onPick(dateStr)
        } label: {
            VStack(spacing: 2) {
                Text("\(day)")
                    .font(.system(size: 14, weight: isSelected || isToday ? .bold : .regular))
                    .foregroundStyle(isSelected ? Color.white : (isToday ? theme.palette.primary : Color(hex: 0x444444)))
                if isToday {
                    Circle()
                        .fill(isSelected ? Color.white : theme.palette.primary)
                        .frame(width: 4, height: 4)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(isSelected ? theme.palette.primary : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
