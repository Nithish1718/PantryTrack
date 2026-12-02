import SwiftUI

@main
@MainActor
struct LarderApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var auth = AuthViewModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if let session = auth.session, let client = auth.client {
                    PantryShell(auth: auth, client: client, session: session)
                        .accessibilityHidden(scenePhase != .active)
                } else {
                    SignInView(auth: auth)
                }
            }
            .overlay {
                if auth.session != nil && scenePhase != .active {
                    ZStack {
                        Theme.paper.ignoresSafeArea()
                        BrandMark(size: 62)
                    }
                    .accessibilityHidden(true)
                }
            }
            .tint(Theme.accent)
            .foregroundStyle(Theme.ink)
        }
    }
}
