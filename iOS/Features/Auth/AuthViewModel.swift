import Foundation
import Observation

@MainActor
@Observable
final class AuthViewModel {
    private enum Keys {
        static let biometrics = "session.biometric.endpoint"
    }

    let client: APIClient?
    let configurationError: String?
    private(set) var session: AccountSession?
    private(set) var isWorking = false
    private(set) var biometricEnabled = false
    private var attemptedLaunch = false
    var message: String?
    var settingsMessage: String?
    let capability = BiometricVault.capability

    init() {
        let configured = Bundle.main.object(forInfoDictionaryKey: "LarderAPIURL") as? String
        #if targetEnvironment(simulator)
        let isSimulator = true
        #else
        let isSimulator = false
        #endif
        let endpoint = Result { try ServerEndpoint.configured(configured, isSimulator: isSimulator) }
        switch endpoint {
        case .success(let endpoint):
            client = APIClient(endpoint: endpoint)
            configurationError = nil
        case .failure(let error):
            client = nil
            configurationError = error.localizedDescription
        }
        updateBiometricState()
    }

    private var biometricScope: String? {
        client?.endpoint.url.absoluteString
    }

    func unlockAtLaunch() async {
        guard !attemptedLaunch else { return }
        attemptedLaunch = true
        if biometricEnabled && capability != nil {
            await unlock()
        }
    }

    func submit(_ form: SignInModel) async {
        guard !isWorking, let client else { return }
        isWorking = true
        message = nil
        settingsMessage = nil
        defer { isWorking = false }
        do {
            let result = try await client.authenticate(form.credentials(), registering: form.mode == .register)
            try Task.checkCancellation()
            clearBiometrics()
            session = result
            if form.rememberBiometrics && capability != nil {
                setBiometrics(true)
            }
        } catch where Task.isCancelled {
            return
        } catch {
            message = error.localizedDescription
        }
    }

    func unlock() async {
        guard !isWorking, biometricEnabled, let capability else { return }
        isWorking = true
        message = nil
        defer { isWorking = false }
        do {
            let result = try await BiometricVault.unlock(reason: "Unlock your pantry with \(capability.title).")
            try Task.checkCancellation()
            session = result
        } catch is CancellationError {
            return
        } catch {
            message = error.localizedDescription
        }
    }

    func setBiometrics(_ enabled: Bool) {
        settingsMessage = nil
        guard enabled else {
            clearBiometrics()
            return
        }
        guard let session, let biometricScope, capability != nil else { return }
        do {
            try BiometricVault.save(session)
            UserDefaults.standard.set(biometricScope, forKey: Keys.biometrics)
            updateBiometricState()
        } catch {
            clearBiometrics()
            settingsMessage = error.localizedDescription
        }
    }

    func lock() {
        session = nil
        message = nil
    }

    func sessionExpired(_ expired: AccountSession) {
        guard session == expired else { return }
        clearBiometrics()
        session = nil
        message = "Your session has ended. Sign in again to open your pantry."
    }

    func signOut() async {
        guard !isWorking else { return }
        let previous = session
        clearBiometrics()
        lock()
        if let previous, let client {
            try? await client.logout(previous.token)
        }
    }

    private func clearBiometrics() {
        BiometricVault.clear()
        UserDefaults.standard.removeObject(forKey: Keys.biometrics)
        updateBiometricState()
    }

    private func updateBiometricState() {
        let saved = UserDefaults.standard.string(forKey: Keys.biometrics)
        biometricEnabled = capability != nil && saved != nil && saved == biometricScope
    }
}
