import SwiftUI

struct SettingsView: View {
    let auth: AuthViewModel
    @State private var confirmSignOut = false

    var body: some View {
        List {
            Section("Account") {
                if let session = auth.session {
                    Label(session.email, systemImage: "person.crop.circle")
                        .accessibilityLabel("Signed in as \(session.email)")
                }
                if auth.mode == .onDevice {
                    LabeledContent("Pantry storage", value: "On this device")
                } else if let endpoint = auth.endpoint {
                    LabeledContent("Connected server", value: endpoint.label)
                        .accessibilityValue(endpoint.url.absoluteString)
                }
            }
            ExpiryReminderSettings()
            Section("Privacy") {
                if let capability = auth.capability {
                    Toggle(isOn: Binding(get: { auth.biometricEnabled }, set: auth.setBiometrics)) {
                        Label("\(capability.title) unlock", systemImage: capability.symbol)
                    }
                }
                Button {
                    auth.lock()
                } label: {
                    Label("Lock pantry", systemImage: "lock")
                }
                if let message = auth.settingsMessage {
                    ErrorNotice(message: message)
                }
            }
            Section {
                Button(role: .destructive) {
                    confirmSignOut = true
                } label: {
                    Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Sign out of Larder?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Sign out", role: .destructive) { Task { await auth.signOut() } }
            Button("Cancel", role: .cancel) {}
        }
    }
}
