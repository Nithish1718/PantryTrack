import SwiftUI

struct ItemDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let id: PantryItem.ID
    let inventory: InventoryViewModel
    @State private var editItem: PantryItem?
    @State private var confirmDelete = false
    @State private var isDeleting = false
    @State private var isUpdatingStock = false
    @State private var message: String?

    private var item: PantryItem? { inventory.items.first { $0.id == id } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let item {
                    TimelineView(.everyMinute) { timeline in
                        heading(item, now: timeline.date)
                    }
                    attributes(item)
                    stockActions(item)
                    notes(item)
                    if let message {
                        ErrorNotice(message: message)
                    }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete item", systemImage: "trash")
                    }
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .disabled(isDeleting || isUpdatingStock)
                    if isDeleting {
                        ProgressView("Deleting item…").frame(maxWidth: .infinity)
                    }
                } else {
                    EmptyPanel(
                        title: "Item unavailable",
                        detail: "This grocery is no longer in your pantry.",
                        icon: "basket"
                    )
                }
            }
            .padding(18)
        }
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle("Item details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let item {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit") { editItem = item }
                        .fontWeight(.semibold)
                        .disabled(isDeleting || isUpdatingStock)
                }
            }
        }
        .sheet(item: $editItem) { item in
            ItemFormView(inventory: inventory, item: item)
        }
        .confirmationDialog("Delete this pantry item?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete item", role: .destructive) {
                guard let item else { return }
                Task { await remove(item) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The item and its storage notes will be removed from your pantry.")
        }
    }

    private func heading(_ item: PantryItem, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            CategoryThumbnail(category: item.category, size: 66)
            Text(item.name)
                .font(.system(.largeTitle, design: .serif, weight: .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            StatusPill(status: item.expiryDate.freshness(on: now))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface()
    }

    private func attributes(_ item: PantryItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            attribute("Quantity", value: item.quantity == 0 ? "0 units · Out of stock" : item.units)
            Divider()
            attribute("Category", value: item.category.rawValue)
            Divider()
            attribute("Storage location", value: item.location.rawValue)
            Divider()
            attribute("Expiry date", value: item.expiryDate.formatted)
        }
        .padding(16)
        .surface()
    }

    private func attribute(_ label: String, value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                Text(label).foregroundStyle(Theme.muted).fixedSize()
                Spacer(minLength: 12)
                Text(value).fontWeight(.semibold).fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(label).foregroundStyle(Theme.muted)
                Text(value).fontWeight(.semibold)
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func stockActions(_ item: PantryItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Quick stock update").font(.headline)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    stockButton("Use one", icon: "minus", change: -1, item: item)
                    stockButton("Add one", icon: "plus", change: 1, item: item)
                }
                VStack(alignment: .leading, spacing: 10) {
                    stockButton("Use one", icon: "minus", change: -1, item: item)
                    stockButton("Add one", icon: "plus", change: 1, item: item)
                }
            }
            if isUpdatingStock {
                ProgressView("Updating stock…")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface()
    }

    private func stockButton(_ title: String, icon: String, change: Int, item: PantryItem) -> some View {
        Button {
            Task { await adjustStock(item, change: change) }
        } label: {
            Label(title, systemImage: icon)
        }
        .buttonStyle(.bordered)
        .disabled(isUpdatingStock || isDeleting || inventory.isSaving || !(0...999).contains(item.quantity + change))
    }

    private func adjustStock(_ item: PantryItem, change: Int) async {
        guard !isUpdatingStock, !isDeleting else { return }
        isUpdatingStock = true
        message = nil
        defer { isUpdatingStock = false }
        do {
            try await inventory.adjustQuantity(item, by: change)
        } catch {
            message = error.localizedDescription
        }
    }

    private func notes(_ item: PantryItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Storage notes")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(item.notes.isEmpty ? "No notes added." : item.notes)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .textSelection(.enabled)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface()
    }

    private func remove(_ item: PantryItem) async {
        isDeleting = true
        message = nil
        defer { isDeleting = false }
        do {
            try await inventory.delete(item)
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}
