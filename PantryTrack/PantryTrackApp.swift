import SwiftUI

@main
@MainActor
struct PantryTrackApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var auth = AuthViewModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if auth.state == .unlocked {
                    MainTabsView(auth: auth)
                } else {
                    LoginView(auth: auth)
                }
            }
            .tint(PantryTheme.accent)
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        PantryTheme.background.ignoresSafeArea()
                        Image(systemName: "leaf.fill")
                            .font(.largeTitle)
                            .foregroundStyle(PantryTheme.accent)
                    }
                    .accessibilityHidden(true)
                }
            }
            .task {
                if auth.state == .loading { auth.refreshCredential() }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { auth.lock() }
                if phase == .active {
                    auth.refreshBiometrics()
                    if auth.state == .unavailable { auth.refreshCredential() }
                }
            }
        }
    }
}
