import Foundation
import FirebaseFirestore

/// Typed access to everything stored under `users/{uid}`.
/// Firestore creates collections on first write, so nothing here needs to exist in advance.
@MainActor
final class FirestoreService {
    static let shared = FirestoreService()

    private let db = Firestore.firestore()

    private init() {}

    // MARK: - Paths

    func userDocument(_ uid: String) -> DocumentReference {
        db.collection("users").document(uid)
    }

    private func collection(_ name: String, for uid: String) -> CollectionReference {
        userDocument(uid).collection(name)
    }

    // MARK: - Generic Helpers

    private func encode<T: Encodable>(_ value: T) throws -> [String: Any] {
        try Firestore.Encoder().encode(value)
    }

    /// Runs a query and decodes every document, skipping any that no longer match the model.
    private func fetch<T: Decodable>(_ query: Query, as type: T.Type) async throws -> [T] {
        let snapshot = try await query.getDocuments()
        return snapshot.documents.compactMap { try? $0.data(as: T.self) }
    }

    /// Writes a model to a specific document. `merge` keeps fields the model doesn't know about.
    private func write<T: Encodable>(_ value: T, to reference: DocumentReference, merge: Bool = true) async throws {
        try await reference.setData(try encode(value), merge: merge)
    }

    /// Writes a model to a new or chosen document and returns its id.
    @discardableResult
    private func add<T: Encodable>(_ value: T, to collection: CollectionReference, id: String? = nil) async throws -> String {
        let reference = id.map { collection.document($0) } ?? collection.document()
        try await write(value, to: reference, merge: false)
        return reference.documentID
    }

    // MARK: - User Document

    func fetchUser(_ uid: String) async throws -> UserDocument? {
        let snapshot = try await userDocument(uid).getDocument()
        guard snapshot.exists else { return nil }
        return try snapshot.data(as: UserDocument.self)
    }

    func saveUser(_ user: UserDocument, uid: String) async throws {
        try await userDocument(uid).setData(try user.firestoreData(), merge: true)
    }

    // MARK: - Categories

    func categories(for uid: String) async throws -> [Category] {
        try await fetch(collection("categories", for: uid).order(by: "sortOrder"), as: Category.self)
    }

    /// Saves a category. Pass one with a nil id to create it; the new id is returned.
    @discardableResult
    func save(_ category: Category, for uid: String) async throws -> String {
        try await add(category, to: collection("categories", for: uid), id: category.id)
    }

    func deleteCategory(id: String, for uid: String) async throws {
        try await collection("categories", for: uid).document(id).delete()
    }

    // MARK: - Transactions

    /// Transactions in the given month, newest first.
    func transactions(for uid: String, in month: Date) async throws -> [SpendingTransaction] {
        let calendar = Calendar.current
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
        let end = calendar.date(byAdding: .month, value: 1, to: start) ?? month

        let query = collection("transactions", for: uid)
            .whereField("date", isGreaterThanOrEqualTo: start)
            .whereField("date", isLessThan: end)
            .order(by: "date", descending: true)
        return try await fetch(query, as: SpendingTransaction.self)
    }

    /// Records a spend and bumps that month's summary totals in the same atomic batch.
    @discardableResult
    func add(_ transaction: SpendingTransaction, for uid: String, countsAsUtility: Bool = false) async throws -> String {
        let reference = collection("transactions", for: uid).document()
        let summaryReference = collection("monthlySummaries", for: uid)
            .document(MonthlySummary.documentID(for: transaction.date))
        let amount = Int64(transaction.amountCents)

        var summaryUpdate: [String: Any] = [
            "totalSpentCents": FieldValue.increment(amount),
            "spentByCategoryCents": [transaction.categoryId: FieldValue.increment(amount)],
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if countsAsUtility {
            summaryUpdate["utilitySpentCents"] = FieldValue.increment(amount)
        }

        let batch = db.batch()
        batch.setData(try encode(transaction), forDocument: reference)
        batch.setData(summaryUpdate, forDocument: summaryReference, merge: true)
        try await batch.commit()
        return reference.documentID
    }

    func deleteTransaction(_ transaction: SpendingTransaction, for uid: String, countsAsUtility: Bool = false) async throws {
        guard let id = transaction.id else { return }
        let summaryReference = collection("monthlySummaries", for: uid)
            .document(MonthlySummary.documentID(for: transaction.date))
        let amount = Int64(-transaction.amountCents)

        var summaryUpdate: [String: Any] = [
            "totalSpentCents": FieldValue.increment(amount),
            "spentByCategoryCents": [transaction.categoryId: FieldValue.increment(amount)],
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if countsAsUtility {
            summaryUpdate["utilitySpentCents"] = FieldValue.increment(amount)
        }

        let batch = db.batch()
        batch.deleteDocument(collection("transactions", for: uid).document(id))
        batch.setData(summaryUpdate, forDocument: summaryReference, merge: true)
        try await batch.commit()
    }

    // MARK: - Bills

    /// Bills with the given status (or all), soonest due first.
    func bills(for uid: String, status: BillStatus? = nil) async throws -> [Bill] {
        var query: Query = collection("bills", for: uid)
        if let status {
            query = query.whereField("status", isEqualTo: status.rawValue)
        }
        return try await fetch(query.order(by: "dueDate"), as: Bill.self)
    }

    @discardableResult
    func save(_ bill: Bill, for uid: String) async throws -> String {
        try await add(bill, to: collection("bills", for: uid), id: bill.id)
    }

    func markPaid(_ bill: Bill, for uid: String) async throws {
        guard let id = bill.id else { return }
        try await collection("bills", for: uid).document(id).updateData([
            "status": BillStatus.paid.rawValue,
            "paidAt": FieldValue.serverTimestamp()
        ])
    }

    func deleteBill(id: String, for uid: String) async throws {
        try await collection("bills", for: uid).document(id).delete()
    }

    // MARK: - Linked Accounts

    func accounts(for uid: String) async throws -> [LinkedAccount] {
        try await fetch(collection("accounts", for: uid).order(by: "institution"), as: LinkedAccount.self)
    }

    @discardableResult
    func save(_ account: LinkedAccount, for uid: String) async throws -> String {
        let id = try await add(account, to: collection("accounts", for: uid), id: account.id)
        try await userDocument(uid).setData(["bankConnected": true], merge: true)
        return id
    }

    func deleteAccount(id: String, for uid: String) async throws {
        try await collection("accounts", for: uid).document(id).delete()
        let remaining = try await collection("accounts", for: uid).limit(to: 1).getDocuments()
        if remaining.isEmpty {
            try await userDocument(uid).setData(["bankConnected": false], merge: true)
        }
    }

    // MARK: - Utilities

    func utilities(for uid: String) async throws -> [UtilityAccount] {
        try await fetch(collection("utilities", for: uid), as: UtilityAccount.self)
    }

    /// Saves a utility record under its type, e.g. `utilities/electric`.
    func save(_ utility: UtilityAccount, for uid: String) async throws {
        try await write(utility, to: collection("utilities", for: uid).document(utility.type.rawValue))
    }

    // MARK: - Daily Usage

    /// Usage for the last `days` days, oldest first.
    func recentUsage(for uid: String, days: Int = 7) async throws -> [DailyUsage] {
        let start = Calendar.current.date(byAdding: .day, value: -(days - 1), to: Calendar.current.startOfDay(for: Date())) ?? Date()
        let query = collection("usage", for: uid)
            .whereField("date", isGreaterThanOrEqualTo: start)
            .order(by: "date")
        return try await fetch(query, as: DailyUsage.self)
    }

    /// Saves one day's usage under `usage/yyyy-MM-dd`.
    func save(_ usage: DailyUsage, for uid: String) async throws {
        try await write(usage, to: collection("usage", for: uid).document(DailyUsage.documentID(for: usage.date)))
    }

    // MARK: - Monthly Summaries

    func monthlySummary(for uid: String, month: Date = Date()) async throws -> MonthlySummary? {
        let snapshot = try await collection("monthlySummaries", for: uid)
            .document(MonthlySummary.documentID(for: month))
            .getDocument()
        guard snapshot.exists else { return nil }
        return try snapshot.data(as: MonthlySummary.self)
    }

    /// Recent months for the Budget History chart, oldest first.
    func monthlySummaries(for uid: String, limit: Int = 6) async throws -> [MonthlySummary] {
        let query = collection("monthlySummaries", for: uid)
            .order(by: FieldPath.documentID(), descending: true)
            .limit(to: limit)
        return try await fetch(query, as: MonthlySummary.self).reversed()
    }

    /// Sets the budget for a month, creating the summary if it doesn't exist yet.
    func setMonthlyBudget(_ cents: Int, for uid: String, month: Date = Date()) async throws {
        try await collection("monthlySummaries", for: uid)
            .document(MonthlySummary.documentID(for: month))
            .setData([
                "totalBudgetCents": cents,
                "updatedAt": FieldValue.serverTimestamp()
            ], merge: true)
    }

    // MARK: - Alerts

    /// Alerts the user hasn't dismissed, newest first.
    /// Filtered client-side so no composite index is needed.
    func activeAlerts(for uid: String) async throws -> [UserAlert] {
        let query = collection("alerts", for: uid).order(by: "createdAt", descending: true)
        return try await fetch(query, as: UserAlert.self).filter { $0.dismissedAt == nil }
    }

    @discardableResult
    func add(_ alert: UserAlert, for uid: String) async throws -> String {
        try await add(alert, to: collection("alerts", for: uid))
    }

    func dismissAlert(id: String, for uid: String) async throws {
        try await collection("alerts", for: uid).document(id).updateData([
            "dismissedAt": FieldValue.serverTimestamp()
        ])
    }

    // MARK: - New User Setup

    /// Creates the starter categories, utility records, and this month's summary for a user
    /// who has none yet. Safe to call more than once.
    func seedDefaultsIfNeeded(for uid: String, monthlyIncomeCents: Int) async throws {
        let existing = try await collection("categories", for: uid).limit(to: 1).getDocuments()
        guard existing.isEmpty else {
            try await setMonthlyBudget(monthlyIncomeCents, for: uid)
            return
        }

        let batch = db.batch()

        for category in Category.defaults {
            batch.setData(try encode(category), forDocument: collection("categories", for: uid).document())
        }

        for utility in UtilityAccount.defaults {
            batch.setData(
                try encode(utility),
                forDocument: collection("utilities", for: uid).document(utility.type.rawValue)
            )
        }

        let summary = MonthlySummary(totalBudgetCents: monthlyIncomeCents)
        batch.setData(
            try encode(summary),
            forDocument: collection("monthlySummaries", for: uid).document(MonthlySummary.documentID(for: Date()))
        )

        try await batch.commit()
    }
}
