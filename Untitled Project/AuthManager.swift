import Combine
import FirebaseAuth
import FirebaseFirestore

/// Handles email/password authentication with Firebase and publishes sign-in state for SwiftUI.
@MainActor
final class AuthManager: ObservableObject {
    /// True when a Firebase user is currently signed in.
    @Published private(set) var isSignedIn: Bool

    /// True right after a successful sign-up in this session, so the app knows to run first-time setup.
    @Published private(set) var isNewAccount = false

    /// User-facing description of the most recent failure. Nil when the last action succeeded.
    @Published var errorMessage: String?

    /// Firebase UID of the signed-in user, if any.
    var userID: String? { Auth.auth().currentUser?.uid }

    /// Email address of the signed-in user, if any.
    var userEmail: String? { Auth.auth().currentUser?.email }

    /// Display name stored on the signed-in user, if any.
    var userDisplayName: String? { Auth.auth().currentUser?.displayName }

    private var authStateHandle: AuthStateDidChangeListenerHandle?

    init() {
        isSignedIn = Auth.auth().currentUser != nil

        // Keeps isSignedIn accurate when Firebase restores a saved session on launch
        // or the session ends for reasons outside this class (expired token, remote sign-out).
        authStateHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            self?.isSignedIn = user != nil
        }
    }

    deinit {
        if let authStateHandle {
            Auth.auth().removeStateDidChangeListener(authStateHandle)
        }
    }

    // MARK: - Actions

    /// Creates a new account, signs the user in, and creates their Firestore profile document.
    /// - Parameter fullName: Optional name from onboarding. When omitted, the display name
    ///   defaults to the part of the email before the "@".
    func signUp(email: String, password: String, fullName: String? = nil) async {
        errorMessage = nil
        do {
            let result = try await Auth.auth().createUser(withEmail: email, password: password)
            isNewAccount = true
            isSignedIn = true

            let trimmedName = fullName?.trimmingCharacters(in: .whitespaces)
            if let trimmedName, !trimmedName.isEmpty {
                let change = result.user.createProfileChangeRequest()
                change.displayName = trimmedName
                try? await change.commitChanges()
            }

            await createUserDocument(for: result.user, displayName: trimmedName)
        } catch {
            isSignedIn = false
            errorMessage = Self.message(for: error)
        }
    }

    /// Signs in an existing account and makes sure its Firestore profile document exists.
    func signIn(email: String, password: String) async {
        errorMessage = nil
        do {
            _ = try await Auth.auth().signIn(withEmail: email, password: password)
            isNewAccount = false
            isSignedIn = true
            await ensureUserDocument()
        } catch {
            isSignedIn = false
            errorMessage = Self.message(for: error)
        }
    }

    /// Signs the current user out.
    func signOut() {
        errorMessage = nil
        do {
            try Auth.auth().signOut()
            isNewAccount = false
            isSignedIn = false
        } catch {
            errorMessage = Self.message(for: error)
        }
    }

    // MARK: - Firestore User Document

    /// Writes `users/{uid}` for a brand-new account.
    private func createUserDocument(for user: User, displayName: String?) async {
        let email = user.email ?? ""
        let name = (displayName?.isEmpty == false) ? displayName! : Self.defaultDisplayName(for: email)

        do {
            let document = UserDocument(displayName: name, email: email)
            try await Self.usersCollection.document(user.uid).setData(try document.firestoreData(), merge: true)
        } catch {
            // The account exists and the user is signed in; report the profile failure without undoing that.
            errorMessage = "Your account was created, but we couldn't save your profile. Please try again later."
        }
    }

    /// Creates `users/{uid}` if it is missing, e.g. for accounts created before Firestore was added.
    func ensureUserDocument() async {
        guard let user = Auth.auth().currentUser else { return }
        let reference = Self.usersCollection.document(user.uid)

        do {
            let snapshot = try await reference.getDocument()
            guard !snapshot.exists else { return }

            let email = user.email ?? ""
            let existingName = user.displayName.flatMap { $0.isEmpty ? nil : $0 }
            let document = UserDocument(displayName: existingName ?? Self.defaultDisplayName(for: email), email: email)
            try await reference.setData(try document.firestoreData(), merge: true)
        } catch {
            print("Firestore: couldn't verify the user document: \(error.localizedDescription)")
        }
    }

    /// The `users` collection where each signed-in user has one document keyed by UID.
    static var usersCollection: CollectionReference {
        Firestore.firestore().collection("users")
    }

    /// Part of the email before the "@", used until the user provides a real name.
    static func defaultDisplayName(for email: String) -> String {
        email.split(separator: "@").first.map(String.init) ?? ""
    }

    // MARK: - Error Messages

    /// Converts Firebase Auth errors into short, plain-language messages suitable for an alert.
    private static func message(for error: Error) -> String {
        let nsError = error as NSError

        guard let code = AuthErrorCode(rawValue: nsError.code) else {
            return nsError.localizedDescription
        }

        switch code {
        case .invalidEmail:
            return "That email address doesn't look right. Please check it and try again."
        case .emailAlreadyInUse:
            return "An account with this email already exists. Try signing in instead."
        case .weakPassword:
            return "Please choose a stronger password with at least 6 characters."
        case .wrongPassword, .invalidCredential, .userNotFound:
            return "The email or password is incorrect. Please try again."
        case .userDisabled:
            return "This account has been disabled. Please contact support."
        case .tooManyRequests:
            return "Too many attempts. Please wait a few minutes and try again."
        case .networkError:
            return "No internet connection. Please check your network and try again."
        case .operationNotAllowed:
            return "Email sign-in isn't enabled for this app yet."
        default:
            return nsError.localizedDescription
        }
    }
}
