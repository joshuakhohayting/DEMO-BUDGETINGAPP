import SwiftUI
import FirebaseFirestore

// Firestore layout, all under one document per user:
//
//   users/{uid}                       UserDocument
//     categories/{categoryId}         Category
//     transactions/{transactionId}    SpendingTransaction
//     bills/{billId}                  Bill
//     accounts/{accountId}            LinkedAccount
//     utilities/{utilityType}         UtilityAccount
//     usage/{yyyy-MM-dd}              DailyUsage
//     monthlySummaries/{yyyy-MM}      MonthlySummary
//     alerts/{alertId}                UserAlert
//
// Every monetary field is whole cents in an Int (2167 == $21.67). See `Money`.

// MARK: - users/{uid}

/// The user's top-level document: identity, onboarding answers, and preferences.
struct UserDocument: Codable, Sendable {
    var displayName = ""
    var email = ""
    var zipCode = ""
    var locationName: String?
    var monthlyIncomeCents = 0
    var payFrequency = ""
    var bankConnected = false
    var onboardingComplete = false
    var notifications = NotificationPreferences()
    var thermostat = ThermostatSettings()
    var home = HomeSettings()
    var createdAt: Date?
    var updatedAt: Date?

    init(displayName: String = "", email: String = "") {
        self.displayName = displayName
        self.email = email
    }

    /// Tolerates missing fields so older documents still decode.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName) ?? ""
        email = try container.decodeIfPresent(String.self, forKey: .email) ?? ""
        zipCode = try container.decodeIfPresent(String.self, forKey: .zipCode) ?? ""
        locationName = try container.decodeIfPresent(String.self, forKey: .locationName)
        monthlyIncomeCents = try container.decodeIfPresent(Int.self, forKey: .monthlyIncomeCents) ?? 0
        payFrequency = try container.decodeIfPresent(String.self, forKey: .payFrequency) ?? ""
        bankConnected = try container.decodeIfPresent(Bool.self, forKey: .bankConnected) ?? false
        onboardingComplete = try container.decodeIfPresent(Bool.self, forKey: .onboardingComplete) ?? false
        notifications = try container.decodeIfPresent(NotificationPreferences.self, forKey: .notifications) ?? NotificationPreferences()
        thermostat = try container.decodeIfPresent(ThermostatSettings.self, forKey: .thermostat) ?? ThermostatSettings()
        home = try container.decodeIfPresent(HomeSettings.self, forKey: .home) ?? HomeSettings()
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
    }

    /// Fields to write with `setData(merge: true)`. Server timestamps replace the dates so device clocks don't matter,
    /// and `createdAt` is only written the first time.
    func firestoreData() throws -> [String: Any] {
        var data = try Firestore.Encoder().encode(self)
        data["updatedAt"] = FieldValue.serverTimestamp()
        if createdAt == nil {
            data["createdAt"] = FieldValue.serverTimestamp()
        } else {
            data.removeValue(forKey: "createdAt")
        }
        return data
    }
}

/// Which alert types the user wants. Stored as a map on the user document.
struct NotificationPreferences: Codable, Sendable {
    var bills = true
    var budget = true
    var heatAdvisories = true

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bills = try container.decodeIfPresent(Bool.self, forKey: .bills) ?? true
        budget = try container.decodeIfPresent(Bool.self, forKey: .budget) ?? true
        heatAdvisories = try container.decodeIfPresent(Bool.self, forKey: .heatAdvisories) ?? true
    }
}

/// Thermostat preference shown on the Utilities screen.
struct ThermostatSettings: Codable, Sendable {
    var targetTemperatureF = 70

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        targetTemperatureF = try container.decodeIfPresent(Int.self, forKey: .targetTemperatureF) ?? 70
    }
}

/// "Home & energy" details from Settings, used by the Utilities electric calculator. Stored as a map on the user document.
/// Zero means "not set yet".
struct HomeSettings: Codable, Sendable, Equatable {
    var electricBudgetCents = 0
    var acKilowatts = 0.0
    /// Dollars, not cents, because electric rates often have fractions of a cent (e.g. 0.145).
    var pricePerKWh = 0.0

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        electricBudgetCents = try container.decodeIfPresent(Int.self, forKey: .electricBudgetCents) ?? 0
        acKilowatts = try container.decodeIfPresent(Double.self, forKey: .acKilowatts) ?? 0
        pricePerKWh = try container.decodeIfPresent(Double.self, forKey: .pricePerKWh) ?? 0
    }
}

// MARK: - categories/{categoryId}

/// Palette keys stored in Firestore; mapped to `Theme` colors in the UI.
enum CategoryColor: String, Codable, CaseIterable, Sendable {
    case orange, green, blue, red, purple, gray

    var tint: Color {
        switch self {
        case .orange: Theme.orange
        case .green: Theme.green
        case .blue: Theme.blue
        case .red: Theme.red
        case .purple: Color(hex: 0x7C3AED)
        case .gray: Theme.mediumGray
        }
    }

    /// Light background for the category's icon well.
    var iconBackground: Color {
        switch self {
        case .orange: Theme.lightOrange
        case .green: Theme.lightGreen
        case .blue: Theme.lightBlue
        case .red: Theme.lightRed
        case .purple: Color(hex: 0xEDE9FE)
        case .gray: Theme.lightGray
        }
    }
}

/// A budget category such as Housing or Food & dining, with its monthly limit.
struct Category: Codable, Identifiable, Sendable {
    @DocumentID var id: String?
    var name: String
    var symbol: String
    var color: CategoryColor
    var monthlyLimitCents: Int
    /// Protected categories are essentials the app never suggests cutting.
    var isProtected = false
    /// Savings goals count money set aside rather than spent.
    var isSavingsGoal = false
    var sortOrder = 0

    /// Starter categories matching the design, created for every new user.
    static let defaults: [Category] = [
        Category(name: "Housing", symbol: "house", color: .orange, monthlyLimitCents: 170_000, isProtected: true, sortOrder: 0),
        Category(name: "Food & dining", symbol: "cart", color: .green, monthlyLimitCents: 65_000, sortOrder: 1),
        Category(name: "Transportation", symbol: "car", color: .blue, monthlyLimitCents: 40_000, sortOrder: 2),
        Category(name: "Utilities", symbol: "dollarsign.square.fill", color: .red, monthlyLimitCents: 35_000, isProtected: true, sortOrder: 3),
        Category(name: "Savings", symbol: "shield", color: .blue, monthlyLimitCents: 80_000, isSavingsGoal: true, sortOrder: 4)
    ]
}

// MARK: - transactions/{transactionId}

enum TransactionSource: String, Codable, Sendable {
    case manual, bank
}

/// A single spend. Named to avoid clashing with SwiftUI's `Transaction`.
struct SpendingTransaction: Codable, Identifiable, Sendable {
    @DocumentID var id: String?
    var amountCents: Int
    var date: Date
    var categoryId: String
    var merchant: String
    var note: String?
    var source: TransactionSource = .manual
    /// `LinkedAccount` id when imported from a bank.
    var accountId: String?
    @ServerTimestamp var createdAt: Date?
}

// MARK: - bills/{billId}

enum BillStatus: String, Codable, Sendable {
    case upcoming, paid, overdue
}

enum UtilityType: String, Codable, CaseIterable, Sendable {
    case electric, gas, water, internet, cooling, heating

    var displayName: String {
        switch self {
        case .electric: "Electric"
        case .gas: "Gas"
        case .water: "Water"
        case .internet: "Internet"
        case .cooling: "AC / Cooling"
        case .heating: "Heating"
        }
    }

    var symbol: String {
        switch self {
        case .electric: "bolt.fill"
        case .gas: "flame"
        case .water: "drop.fill"
        case .internet: "wifi"
        case .cooling: "snowflake"
        case .heating: "flame"
        }
    }
}

/// A bill that appears in the Upcoming list and drives due-date alerts.
struct Bill: Codable, Identifiable, Sendable {
    @DocumentID var id: String?
    var name: String
    var amountCents: Int
    var dueDate: Date
    /// Display category, e.g. "Utilities" or "Housing".
    var category: String
    /// Matching `Category` id when the user picked one of their budget categories.
    var categoryId: String?
    var utilityType: UtilityType?
    var isRecurring = true
    var status: BillStatus = .upcoming
    var paidAt: Date?

    /// Amount in dollars for forms and display; storage stays in cents.
    var amount: Double { Double(amountCents) / 100 }

    var isOverdue: Bool {
        status != .paid && dueDate < Calendar.current.startOfDay(for: Date())
    }

    /// Whole days from today until the due date; negative when overdue.
    var daysUntilDue: Int {
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: Date()),
            to: calendar.startOfDay(for: dueDate)
        ).day ?? 0
    }
}

extension UtilityType {
    /// Guesses a utility from a bill name such as "Electric bill" or "Comcast internet".
    static func inferred(from text: String) -> UtilityType? {
        let lowercased = text.lowercased()
        if lowercased.contains("electric") || lowercased.contains("power") { return .electric }
        if lowercased.contains("internet") || lowercased.contains("wifi") || lowercased.contains("broadband") { return .internet }
        if lowercased.contains("gas") { return .gas }
        if lowercased.contains("water") { return .water }
        if lowercased.contains("cooling") || lowercased.contains("ac ") || lowercased.hasPrefix("ac") { return .cooling }
        if lowercased.contains("heat") { return .heating }
        return nil
    }
}

// MARK: - accounts/{accountId}

enum AccountType: String, Codable, Sendable {
    case checking, savings, credit
}

/// A linked bank account. Display metadata only; credentials never touch Firestore.
struct LinkedAccount: Codable, Identifiable, Sendable {
    @DocumentID var id: String?
    var institution: String
    /// Last four digits, e.g. "4821".
    var accountMask: String
    var type: AccountType
    var balanceCents: Int
    var lastSyncedAt: Date?
}

// MARK: - utilities/{utilityType}

/// Per-utility estimates shown on the Utilities screen. Document ID is the `UtilityType` raw value.
struct UtilityAccount: Codable, Identifiable, Sendable {
    @DocumentID var id: String?
    var type: UtilityType
    var provider = ""
    var currentEstimateCents = 0
    var lastBillCents = 0
    var projectedBillCents = 0
    /// Percent relative to similar homes; negative means below the neighborhood.
    var neighborhoodComparisonPercent: Int?
    var note: String?

    /// Empty records for the utilities the screens show, created for every new user.
    static let defaults: [UtilityAccount] = [
        UtilityAccount(type: .electric),
        UtilityAccount(type: .internet),
        UtilityAccount(type: .cooling),
        UtilityAccount(type: .heating)
    ]
}

// MARK: - usage/{yyyy-MM-dd}

/// One day of home energy use for the 7-day chart and weekly forecast. Document ID is the day.
struct DailyUsage: Codable, Identifiable, Sendable {
    @DocumentID var id: String?
    var date: Date
    var energyKwh: Double
    var estimatedCostCents: Int
    var forecastHighF: Int?

    static func documentID(for date: Date) -> String {
        DateFormatters.day.string(from: date)
    }
}

// MARK: - monthlySummaries/{yyyy-MM}

/// Precomputed monthly totals so Home and Budget need one read. Document ID is the month.
struct MonthlySummary: Codable, Identifiable, Sendable {
    @DocumentID var id: String?
    var totalBudgetCents: Int
    var totalSpentCents = 0
    var utilitySpentCents = 0
    /// Spend per `Category` id.
    var spentByCategoryCents: [String: Int] = [:]
    @ServerTimestamp var updatedAt: Date?

    var remainingCents: Int { max(totalBudgetCents - totalSpentCents, 0) }

    var spentFraction: Double {
        guard totalBudgetCents > 0 else { return 0 }
        return min(Double(totalSpentCents) / Double(totalBudgetCents), 1)
    }

    static func documentID(for date: Date) -> String {
        DateFormatters.month.string(from: date)
    }
}

// MARK: - alerts/{alertId}

enum AlertSeverity: String, Codable, Sendable {
    case info, warning, danger, success

    var tint: Color {
        switch self {
        case .info: Theme.blue
        case .warning: Theme.orange
        case .danger: Theme.red
        case .success: Theme.green
        }
    }
}

/// A card shown on the Home or Utilities screen. Named to avoid clashing with SwiftUI's `Alert`.
struct UserAlert: Codable, Identifiable, Sendable {
    @DocumentID var id: String?
    var severity: AlertSeverity
    var title: String
    var message: String
    var actionLabel: String?
    var symbol: String?
    @ServerTimestamp var createdAt: Date?
    var dismissedAt: Date?
}

// MARK: - Date Formatters

/// Stable, locale-independent formatters for document IDs.
enum DateFormatters {
    static let month: DateFormatter = make("yyyy-MM")
    static let day: DateFormatter = make("yyyy-MM-dd")

    private static func make(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = format
        return formatter
    }
}
