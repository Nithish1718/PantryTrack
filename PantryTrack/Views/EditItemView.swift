import SwiftUI

@MainActor
struct EditItemView: View {
    let pantry: PantryViewModel
    let item: PantryItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ItemFormView(title: "Edit item", item: item, onCancel: { dismiss() }) { draft in
            try pantry.save(draft, editing: item.id)
            dismiss()
        }
    }
}
