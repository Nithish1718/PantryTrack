import SwiftUI

@MainActor
struct PantryShell: View {
    private enum Tab: Hashable { case dashboard, pantry, settings }

    @Environment(\.scenePhase) private var scenePhase
    let auth: AuthViewModel
    @State private var inventory: InventoryViewModel
    @State private var selectedTab: Tab = .dashboard
    @State private var pantryPath: [PantryItem.ID] = []
    @State private var showAdd = false

    init(auth: AuthViewModel, client: any PantryClient, session: AccountSession) {
        self.auth = auth
        _inventory = State(initialValue: InventoryViewModel(client: client, session: session) {
            auth.sessionExpired(session)
        })
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                DashboardView(inventory: inventory, openPantry: openPantry, addItem: addItem)
                    .navigationDestination(for: PantryItem.ID.self, destination: itemDetails)
            }
            .tabItem { Label("Dashboard", systemImage: "square.grid.2x2") }
            .tag(Tab.dashboard)

            NavigationStack(path: $pantryPath) {
                InventoryView(inventory: inventory, addItem: addItem)
                    .navigationDestination(for: PantryItem.ID.self, destination: itemDetails)
            }
            .tabItem { Label("Pantry", systemImage: "basket") }
            .tag(Tab.pantry)

            NavigationStack { SettingsView(auth: auth) }
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .task { await inventory.refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await inventory.refresh() }
            }
        }
        .sheet(isPresented: $showAdd, onDismiss: refreshIfNeeded) {
            ItemFormView(inventory: inventory)
        }
    }

    private func openPantry(_ scope: PantryScope) {
        inventory.selectScope(scope)
        pantryPath.removeAll()
        selectedTab = .pantry
    }

    private func addItem() { showAdd = true }

    private func itemDetails(_ id: PantryItem.ID) -> some View {
        ItemDetailView(id: id, inventory: inventory)
    }

    private func refreshIfNeeded() {
        if !inventory.hasLoaded {
            Task { await inventory.refresh() }
        }
    }
}
