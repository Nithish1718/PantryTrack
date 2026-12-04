import Foundation
import Observation

enum PantryMode: String, CaseIterable, Identifiable {
    case onDevice = "On This iPhone"
    case shared = "Shared Server"

    var id: Self { self }
}

@MainActor
@Observable
final class AuthViewModel {
    private enum Keys {
        static let server = "server.endpoint"
        static let mode = "pantry.mode"
        static let biometrics = "session.biometric.endpoint"
    }

    private(set) var endpoint: ServerEndpoint?
    private(set) var mode: PantryMode
    private(set) var session: AccountSession?
    private(set) var isWorking = false
    private(set) var biometricEnabled = false
    private var attemptedLaunch = false
    var message: String?
    var settingsMessage: String?
    let capability = BiometricVault.capability

    init() {
        let configured = Bundle.main.object(forInfoDictionaryKey: "LarderAPIURL") as? String
        let saved = UserDefaults.standard.string(forKey: Keys.server)
        let input = saved ?? configured ?? ServerEndpoint.local
        let resolvedEndpoint = try? ServerEndpoint(input)
        endpoint = resolvedEndpoint
        let storedMode = UserDefaults.standard.string(forKey: Keys.mode).flatMap(PantryMode.init(rawValue:))
        #if targetEnvironment(simulator)
        mode = storedMode ?? .shared
        #else
        let hasSharedSetup = saved != nil || resolvedEndpoint?.url.scheme == "https" ||
            UserDefaults.standard.string(forKey: Keys.biometrics) != nil
        mode = storedMode ?? (hasSharedSetup ? .shared : .onDevice)
        #endif
        updateBiometricState()
    }

    var client: (any PantryClient)? {
        switch mode {
        case .onDevice: DevicePantry.client
        case .shared: endpoint.map { APIClient(endpoint: $0) }
        }
    }

    private var biometricScope: String? {
        switch mode {
        case .onDevice: "on-device"
        case .shared: endpoint?.url.absoluteString
        }
    }

    func setMode(_ next: PantryMode) {
        guard !isWorking, session == nil, mode != next else { return }
        clearBiometrics()
        mode = next
        UserDefaults.standard.set(next.rawValue, forKey: Keys.mode)
        message = nil
    }

    func setEndpoint(_ address: String) throws {
        guard !isWorking, session == nil else {
            throw APIError(status: 0, message: "Return to sign-in before changing the server.")
        }
        let next = try ServerEndpoint(address)
        guard next != endpoint else { return }
        if mode == .shared { clearBiometrics() }
        endpoint = next
        UserDefaults.standard.set(next.url.absoluteString, forKey: Keys.server)
        message = nil
    }

    func unlockAtLaunch() async {
        guard !attemptedLaunch else { return }
        attemptedLaunch = true
        if biometricEnabled && capability != nil {
            await unlock()
        }
    }

    func submit(_ form: SignInModel) async {
        guard !isWorking, let client else {
            if endpoint == nil { message = "Set a valid server address in Connection." }
            return
        }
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
        let previousClient = client
        clearBiometrics()
        lock()
        if let previous, let previousClient {
            try? await previousClient.logout(previous.token)
        }
    }

    private func clearBiometrics() {
        BiometricVault.clear()
        UserDefaults.standard.removeObject(forKey: Keys.biometrics)
        updateBiometricState()
    }

    private func updateBiometricState() {
        let saved = UserDefaults.standard.string(forKey: Keys.biometrics)
        biometricEnabled = saved != nil && saved == biometricScope
    }
}
