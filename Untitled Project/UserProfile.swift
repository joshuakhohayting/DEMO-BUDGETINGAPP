import SwiftUI
import FirebaseFirestore

/// The signed-in user's profile: onboarding answers, preferences, and whether setup is finished.
/// Mirrors `users/{uid}` in Firestore (see `UserDocument`) and is cached on-device per user for instant launches.
/// All money is whole cents.
@Observable
final class UserProfile {
    /// UID of the account this profile belongs to. Nil when signed out.
    private(set) var uid: String?

    var fullName = ""
    var email = ""
    var zipCode = ""
    var locationName: String?
    var monthlyIncomeCents = 0
    var payFrequency = ""
    var bankConnected = false
    var notifications = NotificationPreferences()
    var thermostat = ThermostatSettings()
    var home = HomeSettings()

    /// True once the user has finished the setup steps (bank, location, income).
    var onboardingComplete = false

    private(set) var createdAt: Date?
    private(set) var updatedAt: Date?

    /// True once Firestore has been consulted for the current user, even if the read failed.
    private(set) var hasLoadedRemote = false

    init() {}

    // MARK: - Derived Values

    /// First word of the full name, used in greetings.
    var firstName: String {
        fullName.split(separator: " ").first.map(String.init) ?? ""
    }

    /// City portion of "City, ST", or empty if no location was found.
    var city: String {
        locationName?
            .split(separator: ",")
            .first
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
    }

    var hasIncome: Bool { monthlyIncomeCents > 0 }

    /// Monthly budget in cents used by the Home and Budget screens.
    /// Falls back to the design's sample figure ($5,200) until income is set.
    var budgetTotalCents: Int { hasIncome ? monthlyIncomeCents : 520_000 }

    /// Days remaining in the current calendar month, not counting today.
    static var daysLeftInMonth: Int {
        let calendar = Calendar.current
        let today = Date()
        guard let range = calendar.range(of: .day, in: .month, for: today) else { return 0 }
        return max(range.count - calendar.component(.day, from: today), 0)
    }

    // MARK: - Account Binding

    /// Switches to the given account: restores the on-device cache immediately, then refreshes from Firestore.
    func load(uid: String) async {
        if self.uid != uid {
            self.uid = uid
            apply(document: UserDocument())
            hasLoadedRemote = false
            loadLocal()
        }
        await loadRemote()
    }

    /// Forgets the current account's data in memory. The on-device cache is kept for a faster next sign-in.
    func clear() {
        uid = nil
        apply(document: UserDocument())
        hasLoadedRemote = false
    }

    // MARK: - Onboarding

    /// Copies the answers from onboarding into the profile, marks setup complete, and saves.
    func apply(_ data: OnboardingData) {
        let name = data.fullName.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { fullName = name }

        let address = data.email.trimmingCharacters(in: .whitespaces)
        if !address.isEmpty { email = address }

        zipCode = data.zipCode
        locationName = data.locationName
        monthlyIncomeCents = Money.cents(fromDollars: data.monthlyIncome)
        payFrequency = data.payFrequency.rawValue
        bankConnected = data.bankConnected
        onboardingComplete = true
        save()
    }

    /// Persists the profile to the on-device cache and to Firestore.
    func save() {
        saveLocal()
        Task { await saveRemote() }
    }

    // MARK: - Document Mapping

    private var asDocument: UserDocument {
        var document = UserDocument(displayName: fullName, email: email)
        document.zipCode = zipCode
        document.locationName = locationName
        document.monthlyIncomeCents = monthlyIncomeCents
        document.payFrequency = payFrequency
        document.bankConnected = bankConnected
        document.onboardingComplete = onboardingComplete
        document.notifications = notifications
        document.thermostat = thermostat
        document.home = home
        document.createdAt = createdAt
        document.updatedAt = updatedAt
        return document
    }

    private func apply(document: UserDocument) {
        fullName = document.displayName
        email = document.email
        zipCode = document.zipCode
        locationName = document.locationName
        monthlyIncomeCents = document.monthlyIncomeCents
        payFrequency = document.payFrequency
        bankConnected = document.bankConnected
        onboardingComplete = document.onboardingComplete
        notifications = document.notifications
        thermostat = document.thermostat
        home = document.home
        createdAt = document.createdAt
        updatedAt = document.updatedAt
    }

    // MARK: - Firestore

    private func loadRemote() async {
        guard let uid else { return }

        do {
            if let document = try await FirestoreService.shared.fetchUser(uid) {
                // Ignore a late result if the user switched accounts while we were waiting.
                guard self.uid == uid else { return }
                apply(document: document)
                saveLocal()
            }
        } catch {
            // Keep whatever the cache had; the next launch will try again.
            print("Firestore: couldn't load the user profile: \(error.localizedDescription)")
        }

        hasLoadedRemote = true
    }

    private func saveRemote() async {
        guard let uid else { return }
        do {
            try await FirestoreService.shared.saveUser(asDocument, uid: uid)
        } catch {
            print("Firestore: couldn't save the user profile: \(error.localizedDescription)")
        }
    }

    // MARK: - On-Device Cache

    private var storageKey: String? {
        uid.map { "userProfile.\($0)" }
    }

    private func saveLocal() {
        guard let storageKey, let data = try? JSONEncoder().encode(asDocument) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func loadLocal() {
        guard let storageKey,
              let data = UserDefaults.standard.data(forKey: storageKey),
              let document = try? JSONDecoder().decode(UserDocument.self, from: data) else { return }
        apply(document: document)
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// The current user's profile. Defaults to a fresh instance so previews work without injection.
    @Entry var userProfile = UserProfile()
}
