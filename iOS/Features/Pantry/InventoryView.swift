import SwiftUI

struct InventoryView: View {
    @Bindable var inventory: InventoryViewModel
    let addItem: () -> Void

    var body: some View {
        ScrollView {
            TimelineView(.everyMinute) { timeline in
                let items = inventory.filter.apply(to: inventory.items, now: timeline.date)
                LazyVStack(alignment: .leading, spacing: 10) {
                    searchField
                    filters
                    if let error = inventory.loadError {
                        ErrorNotice(message: error) { Task { await inventory.refresh() } }
                    }
                    if inventory.hasLoaded || !inventory.items.isEmpty {
                        Text(items.count == 1 ? "1 item" : "\(items.count) items")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.muted)
                            .padding(.vertical, 4)
                        if items.isEmpty {
                            emptyState
                        }
                        ForEach(items) { item in
                            NavigationLink(value: item.id) { ItemRow(item: item, now: timeline.date) }
                                .buttonStyle(.plain)
                        }
                    } else if inventory.loadError == nil {
                        ProgressView("Loading pantry…")
                            .frame(maxWidth: .infinity, minHeight: 120)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle("Pantry")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await inventory.refresh() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add item", systemImage: "plus", action: addItem)
                    .labelStyle(.iconOnly)
                    .fontWeight(.semibold)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.muted)
                .accessibilityHidden(true)
            TextField("Search groceries", text: $inventory.filter.search)
                .accessibilityLabel("Search groceries")
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !inventory.filter.search.isEmpty {
                Button("Clear search", systemImage: "xmark.circle.fill") {
                    inventory.filter.search = ""
                }
                .labelStyle(.iconOnly)
                .foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .surface(radius: 14)
    }

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Menu {
                    Picker("Availability", selection: $inventory.filter.scope) {
                        ForEach(PantryScope.allCases) { Text($0.rawValue).tag($0) }
                    }
                } label: {
                    filterLabel(inventory.filter.scope.rawValue, active: inventory.filter.scope != .all)
                }
                .accessibilityHint("Filter by freshness or stock")
                Menu {
                    Picker("Category", selection: $inventory.filter.category) {
                        Text("All categories").tag(nil as FoodCategory?)
                        ForEach(FoodCategory.allCases) { Text($0.rawValue).tag(Optional($0)) }
                    }
                } label: {
                    filterLabel(inventory.filter.category?.rawValue ?? "Category", active: inventory.filter.category != nil)
                }
                .accessibilityHint("Filter by category")
                Menu {
                    Picker("Location", selection: $inventory.filter.location) {
                        Text("All locations").tag(nil as StorageLocation?)
                        ForEach(StorageLocation.allCases) { Text($0.rawValue).tag(Optional($0)) }
                    }
                } label: {
                    filterLabel(inventory.filter.location?.rawValue ?? "Location", active: inventory.filter.location != nil)
                }
                .accessibilityHint("Filter by storage location")
            }
        }
        .scrollIndicators(.hidden)
    }

    private func filterLabel(_ title: String, active: Bool) -> some View {
        HStack(spacing: 5) {
            Text(title)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .accessibilityHidden(true)
        }
        .font(.subheadline.weight(.medium))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .foregroundStyle(active ? Theme.freshInk : Theme.ink)
        .background(active ? Theme.freshFill : Theme.surface, in: Capsule())
        .overlay {
            Capsule().strokeBorder(Theme.line, lineWidth: 1).allowsHitTesting(false)
        }
        .frame(minHeight: 44)
    }

    @ViewBuilder
    private var emptyState: some View {
        if inventory.filter.isActive {
            EmptyPanel(
                title: "No matching items",
                detail: "Try a different search or clear your filters.",
                icon: "magnifyingglass", actionTitle: "Clear filters"
            ) {
                inventory.selectScope(.all)
            }
        } else {
            EmptyPanel(
                title: "No groceries yet",
                detail: "Add your first pantry, fridge, or freezer item.",
                icon: "basket", actionTitle: "Add an item", action: addItem
            )
        }
    }
}
