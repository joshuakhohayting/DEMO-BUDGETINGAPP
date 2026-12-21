import SwiftUI
import CoreLocation
import FirebaseCore

// MARK: - 1. Welcome

struct WelcomeStep: View {
    let onGetStarted: () -> Void
    let onSignIn: () -> Void

    var body: some View {
        OnboardingScaffold(step: .welcome) {
            // Illustration area.
            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .stroke(Theme.blue, lineWidth: 2)
                        .frame(width: 88, height: 88)

                    Image(systemName: "house.fill")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(Theme.blue)

                    Image(systemName: "dollarsign.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(Theme.green)
                        .background(Theme.darkSurface, in: Circle())
                        .offset(x: 32, y: 30)
                }

                Text("Budget and home, together")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 280)
            .darkCard()

            VStack(alignment: .leading, spacing: 8) {
                Text("Your money and home, in one place")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.white)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Plan spending, track bills, and understand your household utilities.")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            PrimaryButton(title: "Get started", action: onGetStarted)

            Button(action: onSignIn) {
                HStack(spacing: 4) {
                    Text("Already have an account?")
                        .foregroundStyle(Theme.darkTextSecondary)
                    Text("Sign in")
                        .foregroundStyle(Theme.blue)
                        .fontWeight(.semibold)
                }
                .font(.system(size: 14))
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - 2. Features

struct FeaturesStep: View {
    let onContinue: () -> Void
    let onBack: () -> Void

    var body: some View {
        OnboardingScaffold(
            step: .features,
            title: "See the full picture",
            subtitle: "Three simple tools help you stay ahead each month."
        ) {
            VStack(alignment: .leading, spacing: 16) {
                FeatureRow(symbol: "chart.pie.fill", text: "Build a practical budget")
                FeatureRow(symbol: "house.fill", text: "Track home utility costs")
                FeatureRow(symbol: "bell.fill", text: "Spot changes before the bill arrives")
            }
            .padding(.top, 8)
        } footer: {
            PrimaryButton(title: "Continue", action: onContinue)
            OutlineButton(title: "Back", action: onBack)
        }
    }
}

private struct FeatureRow: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.white)
                .frame(width: 40, height: 40)
                .background(Theme.blue, in: RoundedRectangle(cornerRadius: 10))

            Text(text)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.white)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .frame(minHeight: 52)
    }
}

// MARK: - 3. Create Account

struct CreateAccountStep: View {
    @Bindable var data: OnboardingData
    let onCreated: () -> Void

    @EnvironmentObject private var auth: AuthManager
    @State private var isSubmitting = false

    private var isValid: Bool {
        !data.fullName.trimmingCharacters(in: .whitespaces).isEmpty
            && data.email.contains("@")
            && data.password.count >= 8
    }

    var body: some View {
        OnboardingScaffold(
            step: .account,
            title: "Create your account",
            subtitle: "Use an email you check regularly."
        ) {
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("Full name")
                TextField("", text: $data.fullName, prompt: prompt("Jordan Lee"))
                    .textContentType(.name)
                    .inputField()
            }

            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("Email")
                TextField("", text: $data.email, prompt: prompt("jordan@example.com"))
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .inputField()
            }

            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("Password")
                SecureField("", text: $data.password, prompt: prompt("••••••••••"))
                    .textContentType(.newPassword)
                    .inputField()

                Text("8+ characters, with a number and symbol")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
            }

            if let message = auth.errorMessage {
                Text(message)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            PrimaryButton(
                title: "Create account",
                style: .blue,
                isEnabled: isValid,
                isLoading: isSubmitting,
                action: createAccount
            )

            Text("By continuing, you agree to the Terms and Privacy Policy.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.darkTextSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private func prompt(_ text: String) -> Text {
        Text(text).foregroundStyle(Theme.darkTextSecondary)
    }

    private func createAccount() {
        guard isValid, !isSubmitting else { return }
        isSubmitting = true

        Task {
            // The manager stores the name on the account and in Firestore.
            await auth.signUp(email: data.email, password: data.password, fullName: data.fullName)

            if auth.isSignedIn {
                onCreated()
            }

            isSubmitting = false
        }
    }
}

// MARK: - 4. Connect Bank

struct ConnectBankStep: View {
    @Bindable var data: OnboardingData
    let onContinue: () -> Void

    var body: some View {
        OnboardingScaffold(
            step: .bank,
            title: "Connect your bank",
            subtitle: "Securely link an account to keep your budget current."
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text("What we'll access")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.mediumGray)

                AccessRow(text: "Account balances")
                AccessRow(text: "Recent transactions")
                AccessRow(text: "Account name and type")
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .darkCard()

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.white)
                    .frame(width: 32, height: 32)
                    .background(Theme.green, in: Circle())

                Text("Read-only access. We never store your bank password.")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.green.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.green, lineWidth: 1)
            )
        } footer: {
            PrimaryButton(title: "Connect bank securely", style: .blue) {
                // Bank linking isn't integrated yet; record the intent and move on.
                data.bankConnected = true
                onContinue()
            }

            Text("You can use the app without connecting a bank. You'll enter your budget and bills manually.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.darkTextSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)

            OutlineButton(title: "Skip for now", action: onContinue)
        }
    }
}

private struct AccessRow: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.mediumGray)

            Text(text)
                .font(.system(size: 15))
                .foregroundStyle(Theme.white)
        }
    }
}

// MARK: - 5. Location

struct LocationStep: View {
    @Bindable var data: OnboardingData
    let onContinue: () -> Void
    let onBack: () -> Void

    @State private var locationName: String?
    @State private var lookupFailed = false

    private var hasValidZip: Bool {
        data.zipCode.count == 5 && data.zipCode.allSatisfy(\.isNumber)
    }

    var body: some View {
        OnboardingScaffold(
            step: .location,
            title: "Where is your home?",
            subtitle: "Your ZIP code helps us compare local utility costs and weather."
        ) {
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("ZIP code")
                TextField("", text: $data.zipCode, prompt: Text("94107").foregroundStyle(Theme.darkTextSecondary))
                    .textContentType(.postalCode)
                    .keyboardType(.numberPad)
                    .inputField()
                    .onChange(of: data.zipCode) { _, newValue in
                        // Keep to five digits and look the place up once we have them all.
                        let digits = String(newValue.filter(\.isNumber).prefix(5))
                        if digits != newValue {
                            data.zipCode = digits
                        }
                        locationName = nil
                        data.locationName = nil
                        lookupFailed = false
                        if digits.count == 5 {
                            Task { await lookUp(zip: digits) }
                        }
                    }
            }

            if let locationName {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Location found")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.mediumGray)

                    Text(locationName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.white)

                    Text("You can update this later in Settings.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.darkTextSecondary)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .darkCard()
            } else if lookupFailed {
                Text("We couldn't find that ZIP code. You can still continue.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.orange)
            }
        } footer: {
            PrimaryButton(title: "Continue", isEnabled: hasValidZip, action: onContinue)
            OutlineButton(title: "Back", action: onBack)
        }
    }

    private func lookUp(zip: String) async {
        do {
            let placemarks = try await CLGeocoder().geocodeAddressString("\(zip), USA")
            guard data.zipCode == zip else { return }

            if let place = placemarks.first,
               let city = place.locality ?? place.subAdministrativeArea {
                let state = place.administrativeArea.map { ", \($0)" } ?? ""
                locationName = city + state
                data.locationName = locationName
            } else {
                lookupFailed = true
            }
        } catch {
            guard data.zipCode == zip else { return }
            lookupFailed = true
        }
    }
}

// MARK: - 6. Income

struct IncomeStep: View {
    @Bindable var data: OnboardingData
    let onFinish: () -> Void
    let onBack: () -> Void

    private var incomeCents: Int {
        Money.cents(fromDollars: data.monthlyIncome)
    }

    private var formattedIncome: String {
        Money.format(incomeCents)
    }

    var body: some View {
        OnboardingScaffold(
            step: .income,
            title: "Set your monthly income",
            subtitle: "Enter your typical take-home pay. You can adjust it any time."
        ) {
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("Monthly take-home income")

                HStack(spacing: 6) {
                    Text("$")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.white)

                    TextField("", text: $data.monthlyIncome, prompt: Text("5,200").foregroundStyle(Theme.darkTextSecondary))
                        .keyboardType(.decimalPad)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.white)
                        .onChange(of: data.monthlyIncome) { _, newValue in
                            // Group thousands and cap at two decimals as the user types.
                            let cleaned = Money.formatWhileTyping(newValue)
                            if cleaned != newValue {
                                data.monthlyIncome = cleaned
                            }
                        }
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .background(Theme.darkSurface, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Theme.darkBorder, lineWidth: 1)
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                FieldLabel("Paid")

                Menu {
                    ForEach(OnboardingData.PayFrequency.allCases) { frequency in
                        Button(frequency.rawValue) {
                            data.payFrequency = frequency
                        }
                    }
                } label: {
                    HStack {
                        Text(data.payFrequency.rawValue)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.darkTextSecondary)
                    }
                    .inputField()
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Budget preview")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.mediumGray)

                HStack {
                    Text("Available to plan")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.darkTextSecondary)

                    Spacer()

                    Text(formattedIncome)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.white)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .darkCard()
        } footer: {
            PrimaryButton(title: "Finish setup", isEnabled: incomeCents > 0, action: onFinish)
            OutlineButton(title: "Back", action: onBack)
        }
    }
}

// MARK: - Previews

#Preview("1 Welcome") {
    WelcomeStep(onGetStarted: {}, onSignIn: {})
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
}

#Preview("2 Features") {
    FeaturesStep(onContinue: {}, onBack: {})
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
}

#Preview("3 Account") {
    if FirebaseApp.app() == nil {
        FirebaseApp.configure()
    }

    return CreateAccountStep(data: OnboardingData(), onCreated: {})
        .environmentObject(AuthManager())
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
}

#Preview("4 Bank") {
    ConnectBankStep(data: OnboardingData(), onContinue: {})
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
}

#Preview("5 Location") {
    LocationStep(data: OnboardingData(), onContinue: {}, onBack: {})
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
}

#Preview("6 Income") {
    let data = OnboardingData()
    data.monthlyIncome = "5,200"
    return IncomeStep(data: data, onFinish: {}, onBack: {})
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
}
