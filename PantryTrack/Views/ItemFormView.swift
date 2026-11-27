import SwiftUI

@MainActor
struct ItemFormView: View {
    let title: String
    let onCancel: () -> Void
    let onSave: (ItemDraft) throws -> Void
    @State private var draft: ItemDraft
    @State private var error: String?

    init(title: String, item: PantryItem? = nil, onCancel: @escaping () -> Void,
         onSave: @escaping (ItemDraft) throws -> Void) {
        self.title = title
        self.onCancel = onCancel
        self.onSave = onSave
        _draft = State(initialValue: ItemDraft(item: item))
    }

    var body: some View {
        Form {
            Section("Grocery") {
                TextField("Item name", text: $draft.name)
                    .textInputAutocapitalization(.words)
                Picker("Category", selection: $draft.category) {
                    ForEach(FoodCategory.allCases) { category in
                        Text(category.rawValue).tag(category)
                    }
                }
            }
            Section {
                TextField("Quantity", text: $draft.quantity)
                    .keyboardType(.decimalPad)
                Picker("Unit", selection: $draft.unit) {
                    ForEach(QuantityUnit.allCases) { unit in
                        Text(unit.rawValue).tag(unit)
                    }
                }
                Picker("Storage", selection: $draft.location) {
                    ForEach(StorageLocation.allCases) { location in
                        Text(location.rawValue).tag(location)
                    }
                }
            } header: {
                Text("Stock & storage")
            } footer: {
                Text("Use 0 to mark an item out of stock.")
            }

            Section("Expiry") {
                DatePicker("Expiry date", selection: $draft.expiry, displayedComponents: .date)
            }
            Section("Notes") {
                TextField("Optional notes", text: $draft.notes, axis: .vertical)
                    .lineLimit(2...5)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollContentBackground(.hidden)
        .background(PantryTheme.background.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
            ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).bold() }
        }
        .alert("Couldn’t save item", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    private func save() {
        do {
            try onSave(draft)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
