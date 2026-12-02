import SwiftUI

@MainActor
struct ConnectionView: View {
    @Environment(\.dismiss) private var dismiss
    let auth: AuthViewModel
    @State private var address: String
    @State private var message: String?

    init(auth: AuthViewModel) {
        self.auth = auth
        _address = State(initialValue: auth.endpoint?.url.absoluteString ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://pantry.example.com", text: $address)
                        .accessibilityLabel("Server URL")
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.URL)
                        .onSubmit(save)
                } header: {
                    Text("Server URL")
                } footer: {
                    Text("Use the HTTPS address of your Larder server. For the iPhone simulator with a server running on your Mac, use http://localhost:8765.")
                }
                if let message {
                    ErrorNotice(message: message)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper)
            .navigationTitle("Connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).fontWeight(.semibold)
                }
            }
        }
    }

    private func save() {
        do {
            try auth.setEndpoint(address)
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}
