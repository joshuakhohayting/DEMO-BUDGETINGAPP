import SwiftUI
import FirebaseCore

/// Settings / Profile screen (dark mode), replicated from the hi-fi wireframe.
struct SettingsView: View {
    @EnvironmentObject private var auth: AuthManager
    @EnvironmentObject private var data: DataManager
    @Environment(\.userProfile) private var profile
    @State private var helpQuestion = ""
    @State private var isEditingIncome = false
    @State private var isEditingHome = false

    private var displayName: String {
        let name = data.displayName.isEmpty ? profile.fullName : data.displayName
        return name.isEmpty ? "Your account" : name
    }

    private var incomeCents: Int {
        data.monthlyIncomeCents > 0 ? data.monthlyIncomeCents : profile.monthlyIncomeCents
    }

    private var displayEmail: String {
        profile.email.isEmpty ? (auth.userEmail ?? "") : profile.email
    }

    private var locationSubtitle: String {
        switch (profile.locationName, profile.zipCode.isEmpty) {
        case (let name?, false): "\(name), \(profile.zipCode)"
        case (let name?, true): name
        case (nil, false): profile.zipCode
        case (nil, true): "Not set"
        }
    }

    private var incomeSubtitle: String {
        guard incomeCents > 0 else { return "Not set · tap to add" }
        let frequency = profile.payFrequency.isEmpty ? "" : " · \(profile.payFrequency)"
        return "\(Money.format(incomeCents)) monthly\(frequency)"
    }

    private var homeEnergySubtitle: String {
        let home = profile.home
        var parts: [String] = []
        if home.electricBudgetCents > 0 { parts.append("\(Money.format(home.electricBudgetCents)) budget") }
        if home.acKilowatts > 0 { parts.append("\(home.acKilowatts.formatted()) kW AC") }
        if home.pricePerKWh > 0 {
            parts.append("\(home.pricePerKWh.formatted(.currency(code: "USD").precision(.fractionLength(2...4))))/kWh")
        }
        return parts.isEmpty ? "Not set · tap to add" : parts.joined(separator: " · ")
    }

    private var rows: [SettingsRowItem] {
        [
            SettingsRowItem(
                symbol: "building.columns",
                title: "Linked accounts",
                subtitle: profile.bankConnected ? "1 bank connected" : "No bank connected"
            ),
            SettingsRowItem(symbol: "mappin.and.ellipse", title: "Home location", subtitle: locationSubtitle),
            SettingsRowItem(
                symbol: "bolt.house",
                title: "Home & energy",
                subtitle: homeEnergySubtitle,
                action: { isEditingHome = true }
            ),
            SettingsRowItem(
                symbol: "calendar.badge.clock",
                title: "Income & pay schedule",
                subtitle: incomeSubtitle,
                action: { isEditingIncome = true }
            ),
            SettingsRowItem(symbol: "bell", title: "Notifications", subtitle: "Bills and budget alerts"),
            SettingsRowItem(symbol: "lock.shield", title: "Privacy & security", subtitle: nil),
            SettingsRowItem(symbol: "questionmark.circle", title: "Help & support", subtitle: nil)
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Settings")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.white)
                    .padding(.bottom, 4)

                profileCard
                settingsList
                signOutButton
                askForHelpCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .background(Theme.darkBackground.ignoresSafeArea())
        .sheet(isPresented: $isEditingIncome) {
            EditIncomeSheet()
        }
        .sheet(isPresented: $isEditingHome) {
            EditHomeSheet()
        }
    }

    // MARK: - Profile

    private var profileCard: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(Theme.darkSurfaceElevated)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 3) {
                Text(displayName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.white)

                // Verbatim so the address isn't styled as a tappable link.
                Text(verbatim: displayEmail)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .tint(Theme.darkTextSecondary)
            }

            Spacer(minLength: 8)

            Button {
                // Open profile editing here.
            } label: {
                Text("Edit")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.blue)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - Settings Rows

    private var settingsList: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                SettingsRow(item: row)

                if row.id != rows.last?.id {
                    Divider()
                        .overlay(Theme.darkBorder)
                        .padding(.leading, 16)
                }
            }
        }
        .darkCard()
    }

    // MARK: - Sign Out

    private var signOutButton: some View {
        Button {
            // RootView switches to the sign-in screen once isSignedIn flips.
            auth.signOut()
            profile.clear()
        } label: {
            Text("Sign out")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.red)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Theme.darkSurface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Theme.red, lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    // MARK: - Ask for Help

    private var askForHelpCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                AIBadge(size: 28, cornerRadius: 8)

                Text("Ask for help")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.white)

                Spacer()

                Text("4 prompts")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
            }

            HStack(alignment: .top, spacing: 10) {
                AIBadge(size: 32, cornerRadius: 16)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Need help with your account?")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.white)

                    Text("I can help with bank issues, privacy settings, and support.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.darkTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.darkSurfaceElevated, in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    HelpChip(text: "Fix bank link")
                    HelpChip(text: "Privacy settings")
                }

                HStack(spacing: 8) {
                    HelpChip(text: "Change alerts")
                    HelpChip(text: "Talk to support")
                }
            }

            HStack(spacing: 10) {
                // Custom placeholder so the hint wraps onto two lines like the design.
                ZStack(alignment: .leading) {
                    Text("Ask about account help, bank issues, privacy, or support")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.darkTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(helpQuestion.isEmpty ? 1 : 0)
                        .allowsHitTesting(false)

                    TextField("", text: $helpQuestion, axis: .vertical)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.white)
                        .lineLimit(1...3)
                }

                Button {
                    // Submit the help question here.
                } label: {
                    Text("Send")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Theme.blue, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(Theme.darkSurfaceElevated, in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
        .padding(.top, 4)
    }
}

// MARK: - Models

private struct SettingsRowItem: Identifiable {
    let symbol: String
    let title: String
    let subtitle: String?
    var action: (() -> Void)? = nil

    var id: String { title }
}

// MARK: - Components

/// Settings list row with an icon well, title, optional subtitle, and chevron.
private struct SettingsRow: View {
    let item: SettingsRowItem

    var body: some View {
        Button {
            item.action?()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.mediumGray)
                    .frame(width: 40, height: 40)
                    .background(Theme.darkSurfaceElevated, in: RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.white)

                    if let subtitle = item.subtitle {
                        Text(subtitle)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.darkTextSecondary)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.darkTextSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Small "AI" marker used in the help card header and message bubble.
private struct AIBadge: View {
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Text("AI")
            .font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(Theme.lightBlue)
            .frame(width: size, height: size)
            .background(Theme.blue.opacity(0.45), in: RoundedRectangle(cornerRadius: cornerRadius))
    }
}

/// Blue suggested-prompt chip for the help assistant.
private struct HelpChip: View {
    let text: String

    var body: some View {
        Button {
            // Send this prompt to the assistant here.
        } label: {
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Theme.blue.opacity(0.8), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

#Preview("Settings") {
    if FirebaseApp.app() == nil {
        FirebaseApp.configure()
    }

    return SettingsView()
        .environmentObject(AuthManager())
        .environmentObject(DataManager())
        .preferredColorScheme(.dark)
}

#Preview("Settings – bottom") {
    if FirebaseApp.app() == nil {
        FirebaseApp.configure()
    }

    return SettingsView()
        .environmentObject(AuthManager())
        .environmentObject(DataManager())
        .defaultScrollAnchor(.bottom)
        .preferredColorScheme(.dark)
}
