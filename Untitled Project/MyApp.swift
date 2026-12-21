import SwiftUI
import FirebaseCore

@main struct MyApp: App {
    // Created lazily on first render, after Firebase is configured below.
    @StateObject private var auth = AuthManager()
    @StateObject private var data = DataManager()
    @State private var profile = UserProfile()

    init() {
        // Reads GoogleService-Info.plist and sets up the shared Firebase app.
        FirebaseApp.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(auth)
                .environmentObject(data)
                .environment(\.userProfile, profile)
        }
    }
}
