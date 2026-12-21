import SwiftUI
import FirebaseCore

/// Email/password sign-up and sign-in screen backed by `AuthManager`.
struct AuthView: View {
    @EnvironmentObject private var auth: AuthManager

    @State private var mode: Mode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var isSubmitting = false

    private enum Mode {
        case signIn, signUp

        var title: String {
            switch self {
            case .signIn: "Welcome back"
            case .signUp: "Create your account"
            }
        }

        var subtitle: String {
            switch self {
            case .signIn: "Sign in to see your bills and budget."
            case .signUp: "Set up an account to start tracking your home budget."
            }
        }

        var buttonTitle: String {
            switch self {
            case .signIn: "Sign In"
            case .signUp: "Sign Up"
            }
        }

        var togglePrompt: String {
            switch self {
            case .signIn: "Don't have an account?"
            case .signUp: "Already have an account?"
            }
        }

        var toggleAction: String {
            switch self {
            case .signIn: "Sign Up"
            case .signUp: "Sign In"
            }
        }

        var other: Mode {
            self == .signIn ? .signUp : .signIn
        }
    }

    private var canSubmit: Bool {
        !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty && !isSubmitting
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                emailField
                passwordField

                if let message = auth.errorMessage {
                    errorText(message)
                }

                submitButton
                modeToggle
            }
            .padding(.horizontal, 24)
            .padding(.top, 48)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(mode.title)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.white)

            Text(mode.subtitle)
                .font(.system(size: 16))
                .foregroundStyle(Theme.darkTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 8)
    }

    // MARK: - Fields

    private var emailField: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("Email")

            TextField("", text: $email, prompt: placeholder("you@example.com"))
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .inputField()
        }
    }

    private var passwordField: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("Password")

            SecureField("", text: $password, prompt: placeholder("At least 6 characters"))
                .textContentType(mode == .signUp ? .newPassword : .password)
                .inputField()
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.mediumGray)
    }

    private func placeholder(_ text: String) -> Text {
        Text(text)
            .foregroundStyle(Theme.darkTextSecondary)
    }

    // MARK: - Error

    private func errorText(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))

            Text(message)
                .font(.system(size: 14, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.red)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.red.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Submit

    private var submitButton: some View {
        Button {
            submit()
        } label: {
            ZStack {
                Text(mode.buttonTitle)
                    .font(.system(size: 17, weight: .semibold))
                    .opacity(isSubmitting ? 0 : 1)

                if isSubmitting {
                    ProgressView()
                        .tint(Theme.white)
                }
            }
            .foregroundStyle(Theme.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                canSubmit ? Theme.blue : Theme.blue.opacity(0.4),
                in: RoundedRectangle(cornerRadius: 12)
            )
        }
        .buttonStyle(.plain)
        .disabled(!canSubmit)
        .padding(.top, 4)
    }

    private func submit() {
        guard canSubmit else { return }
        isSubmitting = true

        Task {
            switch mode {
            case .signIn:
                await auth.signIn(email: email, password: password)
            case .signUp:
                await auth.signUp(email: email, password: password)
            }
            isSubmitting = false
        }
    }

    // MARK: - Mode Toggle

    private var modeToggle: some View {
        HStack(spacing: 6) {
            Text(mode.togglePrompt)
                .foregroundStyle(Theme.darkTextSecondary)

            Button {
                auth.errorMessage = nil
                withAnimation(.easeInOut(duration: 0.2)) {
                    mode = mode.other
                }
            } label: {
                Text(mode.toggleAction)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.blue)
            }
            .buttonStyle(.plain)
        }
        .font(.system(size: 16))
        .frame(maxWidth: .infinity, minHeight: 44)
    }
}

#Preview {
    // Firebase must be configured before AuthManager touches Auth.
    if FirebaseApp.app() == nil {
        FirebaseApp.configure()
    }

    return AuthView()
        .environmentObject(AuthManager())
}
