import SwiftUI

@MainActor
struct ItemDetailView: View {
    let pantry: PantryViewModel
    let itemID: PantryItem.ID
    let now: Date
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmingDelete = false
    @State private var error: String?

    var body: some View {
        Group {
            if let item = pantry.item(withID: itemID) {
                detail(item)
                    .navigationTitle("Item details")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Edit") { editing = true }
                        }
                    }
                    .sheet(isPresented: $editing) {
                        NavigationStack { EditItemView(pantry: pantry, item: item) }
                    }
                    .confirmationDialog("Delete \(item.name)?", isPresented: $confirmingDelete,
                                        titleVisibility: .visible) {
                        Button("Delete item", role: .destructive, action: deleteItem)
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This removes the item from your pantry.")
                    }
            } else {
                ContentUnavailableView("Item unavailable", systemImage: "basket")
            }
        }
        .alert("Couldn’t delete item", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    private func detail(_ item: PantryItem) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: item.category.symbol)
                        .font(.title)
                        .foregroundStyle(PantryTheme.accent)
                        .accessibilityHidden(true)
                    Text(item.name)
                        .font(.system(.largeTitle, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    ItemStatusBadge(item: item, now: now)
                }
                .padding(.vertical, 10)
            }
            Section("Inventory") {
                LabeledContent("Quantity", value: item.quantityDescription)
                LabeledContent("Category", value: item.category.rawValue)
                LabeledContent("Storage", value: item.location.rawValue)
                LabeledContent("Added", value: item.addedAt.formatted(date: .abbreviated, time: .omitted))
            }
            Section("Expiry") {
                if let expiry = item.expiry.date() {
                    LabeledContent("Expiry date", value: expiry.formatted(date: .abbreviated, time: .omitted))
                }
                Text(FreshnessStatus.expiryDescription(daysRemaining: item.expiry.daysRemaining(from: now)))
            }
            if !item.notes.isEmpty {
                Section("Notes") { Text(item.notes) }
            }
            Section {
                Button(role: .destructive) { confirmingDelete = true } label: {
                    Label("Delete item", systemImage: "trash")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(PantryTheme.background.ignoresSafeArea())
    }

    private func deleteItem() {
        do {
            try pantry.delete(itemID)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
