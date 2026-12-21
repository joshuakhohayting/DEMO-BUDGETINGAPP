import Combine
import SwiftUI
import FirebaseFirestore

/// Loads the signed-in user's data from Firestore and publishes it for the screens.
/// Firestore stores money as cents; `monthlyIncome` is exposed in dollars for forms and display.
@MainActor
final class DataManager: ObservableObject {
    @Published private(set) var displayName = ""
    @Published private(set) var monthlyIncome: Double = 0
    @Published private(set) var bills: [Bill] = []
    @Published private(set) var categories: [Category] = []
    /// Recent months, oldest first.
    @Published private(set) var summaries: [MonthlySummary] = []
    @Published private(set) var utilities: [UtilityAccount] = []
    /// Last seven days, oldest first.
    @Published private(set) var usage: [DailyUsage] = []
    @Published private(set) var alerts: [UserAlert] = []
    @Published private(set) var isLoading = false
    @Published private(set) var hasLoaded = false

    /// User-facing description of the most recent failure. Nil when the last action succeeded.
    @Published var errorMessage: String?

    private(set) var userId: String?

    // Resolved lazily so creating a DataManager (e.g. in previews) never touches Firebase.
    private var service: FirestoreService { .shared }

    // MARK: - Derived Values

    var monthlyIncomeCents: Int { Int((monthlyIncome * 100).rounded()) }

    private var currentMonthID: String { MonthlySummary.documentID(for: Date()) }

    var currentSummary: MonthlySummary? {
        summaries.first { $0.id == currentMonthID }
    }

    var previousSummary: MonthlySummary? {
        summaries.filter { ($0.id ?? "") < currentMonthID }.last
    }

    /// This month's budget. Falls back to income when the month has no summary yet.
    var budgetTotalCents: Int {
        let budget = currentSummary?.totalBudgetCents ?? 0
        return budget > 0 ? budget : monthlyIncomeCents
    }

    var spentCents: Int { currentSummary?.totalSpentCents ?? 0 }

    var remainingCents: Int { max(budgetTotalCents - spentCents, 0) }

    var spentFraction: Double {
        guard budgetTotalCents > 0 else { return 0 }
        return min(Double(spentCents) / Double(budgetTotalCents), 1)
    }

    /// Progress color for the monthly budget: green while comfortable, orange near the limit, red at it.
    var budgetStatusColor: Color {
        switch spentFraction {
        case 0.9...: Theme.red
        case 0.75...: Theme.orange
        default: Theme.green
        }
    }

    /// Unpaid bills, soonest due first.
    var upcomingBills: [Bill] {
        bills.filter { $0.status != .paid }.sorted { $0.dueDate < $1.dueDate }
    }

    var overdueBills: [Bill] { upcomingBills.filter(\.isOverdue) }

    /// Red when overdue, orange when due within five days, otherwise blue.
    func color(for bill: Bill) -> Color {
        if bill.isOverdue { return Theme.red }
        return bill.daysUntilDue <= 5 ? Theme.orange : Theme.blue
    }

    func spentCents(for category: Category) -> Int {
        guard let id = category.id else { return 0 }
        return currentSummary?.spentByCategoryCents[id] ?? 0
    }

    func usageFraction(for category: Category) -> Double {
        guard category.monthlyLimitCents > 0 else { return 0 }
        return min(Double(spentCents(for: category)) / Double(category.monthlyLimitCents), 1)
    }

    func statusText(for category: Category) -> String {
        let fraction = usageFraction(for: category)
        if category.isSavingsGoal {
            return fraction >= 1 ? "Goal reached" : "On track"
        }
        switch fraction {
        case 1...: return "Over limit"
        case 0.9...: return "Near limit"
        case 0.75...: return "High usage"
        default: return "On track"
        }
    }

    /// Category tint normally; red once a non-savings category is over its limit.
    func statusColor(for category: Category) -> Color {
        if !category.isSavingsGoal && usageFraction(for: category) >= 1 {
            return Theme.red
        }
        return category.color.tint
    }

    /// Change in total spending versus last month, as a whole percent. Nil without two months of data.
    var spendingTrendPercent: Int? {
        percentChange(spentCents, from: previousSummary?.totalSpentCents)
    }

    /// Change in utility spending versus last month, as a whole percent. Nil without two months of data.
    var utilityTrendPercent: Int? {
        percentChange(currentSummary?.utilitySpentCents ?? 0, from: previousSummary?.utilitySpentCents)
    }

    /// Dollar change in utility spending versus last month, in cents. Nil without last month's data.
    var utilityChangeCents: Int? {
        guard let previous = previousSummary?.utilitySpentCents else { return nil }
        return (currentSummary?.utilitySpentCents ?? 0) - previous
    }

    private func percentChange(_ current: Int, from previous: Int?) -> Int? {
        guard let previous, previous > 0 else { return nil }
        return Int((Double(current - previous) / Double(previous) * 100).rounded())
    }

    // MARK: - Fetching

    /// Reads `users/{userId}` and publishes the display name and monthly income.
    func fetchUserData(userId: String) async {
        self.userId = userId
        do {
            if let user = try await service.fetchUser(userId) {
                displayName = user.displayName
                monthlyIncome = Double(user.monthlyIncomeCents) / 100
            }
        } catch {
            report(error, while: "load your account")
        }
    }

    /// Reads every document in the user's `bills` sub-collection.
    func fetchBills() async {
        guard let userId else { return }
        do {
            bills = try await service.bills(for: userId)
        } catch {
            report(error, while: "load your bills")
        }
    }

    func fetchCategories() async {
        guard let userId else { return }
        do {
            categories = try await service.categories(for: userId)
        } catch {
            report(error, while: "load your budget categories")
        }
    }

    func fetchSummaries() async {
        guard let userId else { return }
        do {
            summaries = try await service.monthlySummaries(for: userId, limit: 6)
        } catch {
            report(error, while: "load your monthly totals")
        }
    }

    /// Loads utility records, creating the default set the first time.
    func fetchUtilities() async {
        guard let userId else { return }
        do {
            var loaded = try await service.utilities(for: userId)
            if loaded.isEmpty {
                for utility in UtilityAccount.defaults {
                    try await service.save(utility, for: userId)
                }
                loaded = try await service.utilities(for: userId)
            }
            utilities = loaded.sorted {
                (UtilityType.allCases.firstIndex(of: $0.type) ?? 0) < (UtilityType.allCases.firstIndex(of: $1.type) ?? 0)
            }
        } catch {
            report(error, while: "load your utilities")
        }
    }

    func fetchUsage() async {
        guard let userId else { return }
        do {
            usage = try await service.recentUsage(for: userId, days: 7)
        } catch {
            report(error, while: "load your energy usage")
        }
    }

    func fetchAlerts() async {
        guard let userId else { return }
        do {
            alerts = try await service.activeAlerts(for: userId)
        } catch {
            report(error, while: "load your alerts")
        }
    }

    /// Loads everything the main screens need.
    func refreshAll(userId: String) async {
        isLoading = true
        await fetchUserData(userId: userId)
        await fetchCategories()
        await fetchSummaries()
        await fetchBills()
        await fetchUtilities()
        await fetchUsage()
        await fetchAlerts()
        isLoading = false
        hasLoaded = true
    }

    /// Forgets the current user's data, e.g. on sign-out.
    func clear() {
        userId = nil
        displayName = ""
        monthlyIncome = 0
        bills = []
        categories = []
        summaries = []
        utilities = []
        usage = []
        alerts = []
        hasLoaded = false
        errorMessage = nil
    }

    // MARK: - Income

    /// Saves a new monthly income (in dollars) to the user's document and this month's budget.
    func updateIncome(_ dollars: Double) async {
        guard let userId else { return }
        let cents = Int((dollars * 100).rounded())
        do {
            try await service.userDocument(userId).setData([
                "monthlyIncomeCents": cents,
                "updatedAt": FieldValue.serverTimestamp()
            ], merge: true)
            try await service.setMonthlyBudget(cents, for: userId)
            monthlyIncome = Double(cents) / 100
            await fetchSummaries()
        } catch {
            report(error, while: "save your income")
        }
    }

    // MARK: - Bills

    func addBill(name: String, amount: Double, dueDate: Date, isRecurring: Bool, category: String) async {
        guard let userId else { return }
        let bill = Bill(
            name: name.trimmingCharacters(in: .whitespaces),
            amountCents: Int((amount * 100).rounded()),
            dueDate: dueDate,
            category: category,
            categoryId: categories.first { $0.name == category }?.id,
            utilityType: UtilityType.inferred(from: name),
            isRecurring: isRecurring
        )
        do {
            try await service.save(bill, for: userId)
            await fetchBills()
        } catch {
            report(error, while: "save the bill")
        }
    }

    /// Marks a bill paid, logs the payment as spending, and schedules next month's copy if it recurs.
    func markPaid(_ bill: Bill) async {
        guard let userId else { return }
        do {
            try await service.markPaid(bill, for: userId)

            let categoryId = bill.categoryId ?? categories.first { $0.name == bill.category }?.id
            if let categoryId {
                let payment = SpendingTransaction(
                    amountCents: bill.amountCents,
                    date: Date(),
                    categoryId: categoryId,
                    merchant: bill.name
                )
                try await service.add(payment, for: userId, countsAsUtility: isUtility(bill))
            }

            if bill.isRecurring, let nextDue = Calendar.current.date(byAdding: .month, value: 1, to: bill.dueDate) {
                var next = bill
                next.id = nil
                next.dueDate = nextDue
                next.status = .upcoming
                next.paidAt = nil
                try await service.save(next, for: userId)
            }

            await fetchBills()
            await fetchSummaries()
        } catch {
            report(error, while: "mark the bill paid")
        }
    }

    func deleteBill(_ bill: Bill) async {
        guard let userId, let id = bill.id else { return }
        do {
            try await service.deleteBill(id: id, for: userId)
            await fetchBills()
        } catch {
            report(error, while: "delete the bill")
        }
    }

    private func isUtility(_ bill: Bill) -> Bool {
        bill.utilityType != nil || bill.category.localizedCaseInsensitiveContains("utilit")
    }

    // MARK: - Categories & Spending

    func addCategory(name: String, limitDollars: Double, symbol: String, color: CategoryColor, isProtected: Bool, isSavingsGoal: Bool) async {
        guard let userId else { return }
        let category = Category(
            name: name.trimmingCharacters(in: .whitespaces),
            symbol: symbol,
            color: color,
            monthlyLimitCents: Int((limitDollars * 100).rounded()),
            isProtected: isProtected,
            isSavingsGoal: isSavingsGoal,
            sortOrder: (categories.map(\.sortOrder).max() ?? -1) + 1
        )
        do {
            try await service.save(category, for: userId)
            await fetchCategories()
        } catch {
            report(error, while: "save the category")
        }
    }

    func addTransaction(amount: Double, category: Category, merchant: String, date: Date) async {
        guard let userId, let categoryId = category.id else { return }
        let transaction = SpendingTransaction(
            amountCents: Int((amount * 100).rounded()),
            date: date,
            categoryId: categoryId,
            merchant: merchant.trimmingCharacters(in: .whitespaces)
        )
        do {
            try await service.add(
                transaction,
                for: userId,
                countsAsUtility: category.name.localizedCaseInsensitiveContains("utilit")
            )
            await fetchSummaries()
        } catch {
            report(error, while: "log the spending")
        }
    }

    // MARK: - Utilities & Alerts

    func save(_ utility: UtilityAccount) async {
        guard let userId else { return }
        do {
            try await service.save(utility, for: userId)
            await fetchUtilities()
        } catch {
            report(error, while: "save the utility")
        }
    }

    func dismiss(_ alert: UserAlert) async {
        guard let userId, let id = alert.id else { return }
        do {
            try await service.dismissAlert(id: id, for: userId)
            alerts.removeAll { $0.id == id }
        } catch {
            report(error, while: "dismiss the alert")
        }
    }

    // MARK: - Errors

    private func report(_ error: Error, while action: String) {
        errorMessage = "We couldn't \(action). \(error.localizedDescription)"
        print("Firestore: couldn't \(action): \(error.localizedDescription)")
    }
}
