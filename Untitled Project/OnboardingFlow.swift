import SwiftUI
import FirebaseCore

/// The six onboarding steps, in order.
enum OnboardingStep: Int, CaseIterable {
    case welcome = 1, features, account, bank, location, income

    static let total = OnboardingStep.allCases.count

    /// Short label shown in the top bar.
    var label: String {
        switch self {
        case .welcome: "Welcome"
        case .features: "Welcome"
        case .account: "Create Account"
        case .bank: "Connect Bank"
        case .location: "Enter Location"
        case .income: "Set Monthly Income"
        }
    }

    var next: OnboardingStep? {
        OnboardingStep(rawValue: rawValue + 1)
    }

    var previous: OnboardingStep? {
        OnboardingStep(rawValue: rawValue - 1)
    }
}

/// Values collected during onboarding, handed to `UserProfile` when setup finishes.
@Observable
final class OnboardingData {
    var fullName = ""
    var email = ""
    var password = ""
    var bankConnected = false
    var zipCode = ""
    /// "City, ST" resolved from the ZIP code, when the lookup succeeded.
    var locationName: String?
    var monthlyIncome = ""
    var payFrequency: PayFrequency = .twiceAMonth

    enum PayFrequency: String, CaseIterable, Identifiable {
        case weekly = "Weekly"
        case everyTwoWeeks = "Every two weeks"
        case twiceAMonth = "Twice a month"
        case monthly = "Monthly"

        var id: Self { self }
    }
}

/// First-launch flow: welcome, features, account creation, bank, location, and income.
struct OnboardingFlow: View {
    @EnvironmentObject private var auth: AuthManager
    @EnvironmentObject private var dataManager: DataManager
    @Environment(\.userProfile) private var profile

    @State private var step: OnboardingStep
    @State private var data = OnboardingData()
    @State private var isShowingSignIn = false

    /// - Parameter startingAt: First step to show. Signed-in users who haven't finished setup resume at `.bank`.
    init(startingAt: OnboardingStep = .welcome) {
        _step = State(initialValue: startingAt)
    }

    var body: some View {
        ZStack {
            Theme.darkBackground.ignoresSafeArea()

            Group {
                switch step {
                case .welcome:
                    WelcomeStep(onGetStarted: advance, onSignIn: { isShowingSignIn = true })
                case .features:
                    FeaturesStep(onContinue: advance, onBack: goBack)
                case .account:
                    CreateAccountStep(data: data, onCreated: advance)
                case .bank:
                    ConnectBankStep(data: data, onContinue: advance)
                case .location:
                    LocationStep(data: data, onContinue: advance, onBack: goBack)
                case .income:
                    IncomeStep(data: data, onFinish: finish, onBack: goBack)
                }
            }
            .id(step)
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .opacity
            ))
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $isShowingSignIn) {
            NavigationStack {
                AuthView()
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Back") {
                                isShowingSignIn = false
                            }
                            .foregroundStyle(Theme.blue)
                        }
                    }
                    .toolbarBackground(.hidden, for: .navigationBar)
            }
            .environmentObject(auth)
        }
        .onChange(of: auth.isSignedIn) { _, isSignedIn in
            // RootView re-routes once signed in (main app, or setup for new accounts); close the cover.
            if isSignedIn && isShowingSignIn {
                isShowingSignIn = false
            }
        }
    }

    // MARK: - Navigation

    private func advance() {
        withAnimation(.easeInOut(duration: 0.25)) {
            // Someone who already has an account (e.g. relaunched mid-setup) skips account creation.
            if step == .features && auth.isSignedIn {
                step = .bank
            } else if let next = step.next {
                step = next
            }
        }
    }

    private func goBack() {
        withAnimation(.easeInOut(duration: 0.25)) {
            if let previous = step.previous {
                step = previous
            }
        }
    }

    private func finish() {
        // Marks setup complete and saves to Firestore; RootView then shows the main app.
        profile.apply(data)

        // Give the new user their starter categories, utility records, and this month's budget.
        if let uid = profile.uid {
            let incomeCents = profile.monthlyIncomeCents
            Task {
                do {
                    try await FirestoreService.shared.seedDefaultsIfNeeded(for: uid, monthlyIncomeCents: incomeCents)
                } catch {
                    print("Firestore: couldn't create starter data: \(error.localizedDescription)")
                }
                // Load the fresh data so the main screens aren't empty on arrival.
                await dataManager.refreshAll(userId: uid)
            }
        }
    }
}

// MARK: - Scaffold

/// Common chrome for an onboarding step: progress bar, optional heading, scrolling content, pinned footer.
struct OnboardingScaffold<Content: View, Footer: View>: View {
    let step: OnboardingStep
    var title: String? = nil
    var subtitle: String? = nil
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(step.label)
                Spacer()
                Text("\(step.rawValue) OF \(OnboardingStep.total)")
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Theme.darkTextSecondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            Rectangle()
                .fill(Theme.darkBorder)
                .frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if title != nil || subtitle != nil {
                        VStack(alignment: .leading, spacing: 8) {
                            if let title {
                                Text(title)
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundStyle(Theme.white)
                            }

                            if let subtitle {
                                Text(subtitle)
                                    .font(.system(size: 16))
                                    .foregroundStyle(Theme.darkTextSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    content
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: 12) {
                footer
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
    }
}

#Preview {
    if FirebaseApp.app() == nil {
        FirebaseApp.configure()
    }

    return OnboardingFlow()
        .environmentObject(AuthManager())
        .environmentObject(DataManager())
}
