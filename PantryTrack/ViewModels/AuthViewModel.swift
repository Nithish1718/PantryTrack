import Foundation
import LocalAuthentication
import Observation

@MainActor
@Observable
final class AuthViewModel {
    enum State: Equatable {
        case loading
        case unavailable
        case setup
        case locked
        case unlocked
    }

    private(set) var state: State = .loading
    private(set) var error: String?
    private(set) var isAuthenticating = false
    private(set) var biometricOption: (title: String, icon: String)?
    private let service = AuthenticationService()
    private var attempt = UUID()

    func refreshCredential() {
        do {
            state = try service.hasPassword() ? .locked : .setup
            biometricOption = service.biometricOption
            error = nil
        } catch {
            state = .unavailable
            self.error = error.localizedDescription
        }
    }

    func setUp(password: String, confirmation: String) {
        guard state == .setup else { return }
        guard password.count >= 8, password.utf8.count <= 512,
              !password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            error = "Use at least eight characters and at most 512 bytes for your password."
            return
        }
        guard password == confirmation else {
            error = "The passwords don’t match."
            return
        }
        do {
            try service.setUp(password: password)
            unlock()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func signIn(password: String) {
        guard state == .locked, !isAuthenticating else { return }
        guard !password.isEmpty, password.utf8.count <= 512 else {
            error = "Enter your PantryTrack password."
            return
        }
        do {
            try service.verify(password: password)
            unlock()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func signInWithBiometrics() async {
        guard state == .locked, !isAuthenticating else { return }
        let currentAttempt = UUID()
        attempt = currentAttempt
        isAuthenticating = true
        error = nil
        do {
            let success = try await service.authenticateWithBiometrics()
            guard attempt == currentAttempt else { return }
            isAuthenticating = false
            if success { unlock() } else { error = AuthError.biometricsUnavailable.localizedDescription }
        } catch {
            guard attempt == currentAttempt else { return }
            isAuthenticating = false
            if let failure = error as? LAError,
               [.userCancel, .systemCancel, .appCancel].contains(failure.code) { return }
            self.error = AuthError.biometricsUnavailable.localizedDescription
            biometricOption = service.biometricOption
        }
    }

    func lock() {
        attempt = UUID()
        isAuthenticating = false
        error = nil
        if state == .unlocked { state = .locked }
    }

    func refreshBiometrics() {
        biometricOption = service.biometricOption
    }

    private func unlock() {
        error = nil
        state = .unlocked
    }
}
