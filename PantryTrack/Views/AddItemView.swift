import SwiftUI

@MainActor
struct AddItemView: View {
    let pantry: PantryViewModel
    let onCancel: () -> Void
    let onSave: () -> Void

    var body: some View {
        ItemFormView(title: "Add item", onCancel: onCancel) { draft in
            try pantry.save(draft, editing: nil)
            onSave()
        }
    }
}
