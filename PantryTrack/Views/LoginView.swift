import SwiftUI

@MainActor
struct LoginView: View {
    let auth: AuthViewModel
    @State private var password = ""
    @State private var confirmation = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "basket.fill")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(PantryTheme.mint)
                        .frame(width: 68, height: 68)
                        .background(PantryTheme.forest, in: RoundedRectangle(cornerRadius: 20))
                        .accessibilityHidden(true)
                    Text("PantryTrack")
                        .font(.system(.largeTitle, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Keep track of what you have and what expires next.")
                        .foregroundStyle(.secondary)
                }

                switch auth.state {
                case .setup, .locked:
                    credentials
                case .loading:
                    ProgressView("Opening PantryTrack…")
                case .unavailable:
                    VStack(alignment: .leading, spacing: 12) {
                        Text(auth.error ?? "Your login could not be loaded.")
                        Button("Try again", action: auth.refreshCredential)
                            .buttonStyle(.bordered)
                    }
                case .unlocked:
                    EmptyView()
                }
            }
            .padding(24)
            .padding(.top, 40)
            .frame(maxWidth: 460, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(PantryTheme.background.ignoresSafeArea())
    }

    private var credentials: some View {
        let isSetup = auth.state == .setup

        return VStack(alignment: .leading, spacing: 15) {
            Text(isSetup ? "Create your password" : "Unlock your pantry")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if isSetup {
                Text("Use at least eight characters. You can also unlock with Face ID or Touch ID when it’s set up on this device.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if !isSetup, let biometrics = auth.biometricOption {
                Button {
                    Task { await auth.signInWithBiometrics() }
                } label: {
                    Label(biometrics.title, systemImage: biometrics.icon)
                        .frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.bordered)
                .disabled(auth.isAuthenticating)
            }

            SecureField("Password", text: $password)
                .textContentType(isSetup ? .newPassword : .password)
                .submitLabel(isSetup ? .next : .go)
                .onSubmit { if !isSetup { submit() } }
                .padding(12)
                .background(PantryTheme.background, in: RoundedRectangle(cornerRadius: 10))
            if isSetup {
                SecureField("Confirm password", text: $confirmation)
                    .textContentType(.newPassword)
                    .submitLabel(.go)
                    .onSubmit(submit)
                    .padding(12)
                    .background(PantryTheme.background, in: RoundedRectangle(cornerRadius: 10))
            }

            if let error = auth.error {
                Text(error).font(.footnote).foregroundStyle(PantryTheme.red)
            }

            Button(isSetup ? "Create password" : "Unlock with password", action: submit)
                .buttonStyle(PantryPrimaryButtonStyle())
                .disabled(auth.isAuthenticating)
        }
        .padding(18)
        .pantryCard()
    }

    private func submit() {
        if auth.state == .setup {
            auth.setUp(password: password, confirmation: confirmation)
        } else {
            auth.signIn(password: password)
        }
    }
}
