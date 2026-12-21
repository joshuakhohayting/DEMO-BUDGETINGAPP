import SwiftUI

/// Chooses the top-level screen from sign-in state and whether the user has finished setup.
struct RootView: View {
    @EnvironmentObject private var auth: AuthManager
    @EnvironmentObject private var data: DataManager
    @Environment(\.userProfile) private var profile
    @State private var isResolvingProfile = false

    var body: some View {
        Group {
            if !auth.isSignedIn {
                // Welcome screens; existing users tap "Sign in" from the first one.
                OnboardingFlow()
            } else if isResolvingProfile {
                LoadingScreen()
            } else if profile.onboardingComplete {
                MainView()
            } else {
                // Signed in but setup not finished: resume at the first post-account step.
                OnboardingFlow(startingAt: .bank)
            }
        }
        .task(id: auth.userID) {
            await resolveProfile()
        }
    }

    /// Loads the signed-in user's profile so we know whether to show setup or the main app,
    /// then starts loading the rest of their data in the background.
    private func resolveProfile() async {
        guard let uid = auth.userID else {
            profile.clear()
            data.clear()
            return
        }

        // Brand-new accounts always need setup, so don't hold them on a loader.
        // Returning users wait for the answer so we don't flash setup screens at them.
        let alreadyLoaded = profile.uid == uid && profile.hasLoadedRemote
        isResolvingProfile = !auth.isNewAccount && !alreadyLoaded

        await auth.ensureUserDocument()
        await profile.load(uid: uid)

        isResolvingProfile = false

        Task {
            await data.refreshAll(userId: uid)
        }
    }
}

/// Brief full-screen loader shown while the profile is fetched after sign-in.
private struct LoadingScreen: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(Theme.white)
                .controlSize(.large)

            Text("Loading your account…")
                .font(.system(size: 16))
                .foregroundStyle(Theme.darkTextSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.darkBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}
