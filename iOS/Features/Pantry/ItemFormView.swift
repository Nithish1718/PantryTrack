import SwiftUI

struct ItemFormView: View {
    @Environment(\.dismiss) private var dismiss
    let inventory: InventoryViewModel
    @State private var form: ItemFormModel
    @State private var message: String?
    @State private var isSaving = false

    init(inventory: InventoryViewModel, item: PantryItem? = nil) {
        self.inventory = inventory
        _form = State(initialValue: ItemFormModel(item: item))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Grocery") {
                    TextField("Item name", text: $form.name)
                        .textInputAutocapitalization(.words)
                    Picker("Category", selection: $form.category) {
                        ForEach(FoodCategory.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Storage location", selection: $form.location) {
                        ForEach(StorageLocation.allCases) { location in
                            Label(location.rawValue, systemImage: location.symbol).tag(location)
                        }
                    }
                }
                Section {
                    Stepper(value: $form.quantity, in: 0...999) {
                        LabeledContent("Quantity", value: form.quantity.formatted())
                    }
                    DatePicker("Expiry date", selection: $form.expiry, displayedComponents: .date)
                } header: {
                    Text("Stock")
                } footer: {
                    Text("Set quantity to 0 to mark this item out of stock.")
                }
                Section("Storage notes") {
                    TextField("Add a note (optional)", text: $form.notes, axis: .vertical)
                        .lineLimit(3...6)
                }
                if let message {
                    Section { ErrorNotice(message: message) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper)
            .scrollDismissesKeyboard(.interactively)
            .disabled(isSaving)
            .navigationTitle(form.isEditing ? "Edit item" : "Add item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView().accessibilityLabel("Saving item")
                    } else {
                        Button("Save") { Task { await save() } }.fontWeight(.semibold)
                    }
                }
            }
            .interactiveDismissDisabled(isSaving)
        }
    }

    private func save() async {
        guard !isSaving else { return }
        isSaving = true
        message = nil
        defer { isSaving = false }
        do {
            try await inventory.save(form)
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}
