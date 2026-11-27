import SwiftUI

@MainActor
struct PantryListView: View {
    let pantry: PantryViewModel
    @Binding var query: PantryQuery
    let now: Date
    let addItem: () -> Void

    private var isFiltered: Bool {
        query.scope != .all || query.category != nil || query.location != nil
            || !query.search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        let results = query.results(in: pantry.items, now: now)

        List {
            Section {
                if results.isEmpty {
                    emptyState
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } else {
                    ForEach(results) { item in
                        NavigationLink(value: item.id) {
                            ItemRow(item: item, now: now)
                                .padding(12)
                                .pantryCard()
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
            } header: {
                if !results.isEmpty {
                    Text("\(query.scope.rawValue) · \(results.count)")
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(PantryTheme.background.ignoresSafeArea())
        .searchable(text: $query.search, prompt: "Name, category or location")
        .navigationTitle("Pantry items")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { filters }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: addItem) {
                    Label("Add item", systemImage: "plus")
                }
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(isFiltered ? "No matching items" : "Your pantry is empty",
                  systemImage: isFiltered ? "magnifyingglass" : "basket")
        } description: {
            Text(isFiltered ? "Try a different search or clear your filters." : "Add groceries to start tracking them.")
        } actions: {
            if isFiltered {
                Button("Clear filters") { query = PantryQuery() }
            } else {
                Button("Add item", action: addItem)
            }
        }
    }

    private var filters: some View {
        Menu {
            Picker("Stock & freshness", selection: $query.scope) {
                ForEach(PantryScope.allCases) { scope in
                    Text(scope.rawValue).tag(scope)
                }
            }
            Picker("Category", selection: $query.category) {
                Text("All categories").tag(nil as FoodCategory?)
                ForEach(FoodCategory.allCases) { category in
                    Text(category.rawValue).tag(Optional(category))
                }
            }
            Picker("Storage", selection: $query.location) {
                Text("All locations").tag(nil as StorageLocation?)
                ForEach(StorageLocation.allCases) { location in
                    Text(location.rawValue).tag(Optional(location))
                }
            }
            if isFiltered {
                Button("Clear filters") { query = PantryQuery() }
            }
        } label: {
            Label("Filters", systemImage: isFiltered
                  ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
    }
}
