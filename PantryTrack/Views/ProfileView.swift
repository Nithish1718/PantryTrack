import SwiftUI

@MainActor
struct ProfileView: View {
    let pantry: PantryViewModel
    let lock: () -> Void
    let showDashboard: () -> Void
    @State private var error: String?

    var body: some View {
        List {
            Section {
                Button(action: lock) {
                    Label("Lock pantry", systemImage: "lock")
                }
            } header: {
                Text("Security")
            } footer: {
                Text("PantryTrack locks when you leave the app. Use your password, Face ID or Touch ID to return.")
            }
            Section {
                Button(action: addExamples) {
                    Label("Load sample groceries", systemImage: "basket")
                }
                .disabled(!pantry.items.isEmpty)
            } header: {
                Text("Sample data")
            } footer: {
                Text("Available with an empty pantry. Adds milk, rice, tomatoes and eggs with example expiry dates.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(PantryTheme.background.ignoresSafeArea())
        .navigationTitle("Profile")
        .alert("Couldn’t add samples", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    private func addExamples() {
        do {
            try pantry.addExamples()
            showDashboard()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
