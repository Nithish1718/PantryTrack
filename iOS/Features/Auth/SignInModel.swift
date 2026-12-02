import Foundation

enum SignInMode: String, CaseIterable, Identifiable {
    case signIn = "Sign in"
    case register = "Create account"

    var id: Self { self }
}

struct SignInModel {
    var email = ""
    var password = ""
    var mode = SignInMode.signIn
    var rememberBiometrics = true

    func credentials() throws -> AccountCredentials {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard email.unicodeScalars.count <= 254,
              email.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil else {
            throw APIError(status: 0, message: "Enter a valid email address.")
        }
        guard (8...128).contains(password.unicodeScalars.count) else {
            throw APIError(status: 0, message: "Your password must be 8 to 128 characters.")
        }
        return AccountCredentials(email: email, password: password)
    }
}
