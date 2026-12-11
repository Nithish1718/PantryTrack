import FirebaseAuth
import FirebaseCore
import Foundation

@MainActor
struct FirebaseAccount {
    let projectID: String

    init(bundle: Bundle = .main) throws {
        guard let url = bundle.url(forResource: "GoogleService-Info", withExtension: "plist", subdirectory: "Firebase"),
              let options = FirebaseOptions(contentsOfFile: url.path),
              let projectID = options.projectID, !projectID.isEmpty,
              let apiKey = options.apiKey, !apiKey.isEmpty else {
            throw APIError(status: 0, message: "Add GoogleService-Info.plist to iOS/Firebase, then rebuild Larder.")
        }
        guard options.bundleID == bundle.bundleIdentifier else {
            throw APIError(status: 0, message: "The Firebase file and Larder’s Xcode bundle identifier must match.")
        }
        if FirebaseApp.app() == nil {
            FirebaseApp.configure(options: options)
        }
        self.projectID = projectID
    }

    func authenticate(_ credentials: AccountCredentials, registering: Bool) async throws -> AccountSession {
        let auth = Auth.auth()
        let result: AuthDataResult
        if registering {
            result = try await auth.createUser(withEmail: credentials.email, password: credentials.password)
        } else {
            result = try await auth.signIn(withEmail: credentials.email, password: credentials.password)
        }
        return AccountSession(uid: result.user.uid, email: result.user.email ?? credentials.email)
    }

    func resume(_ session: AccountSession) async throws {
        guard let user = Auth.auth().currentUser, user.uid == session.uid else {
            throw APIError(status: 401, message: "Your session has ended. Sign in again to open your pantry.")
        }
        _ = try await user.getIDToken()
    }

    func signOut() throws {
        try Auth.auth().signOut()
    }
}
