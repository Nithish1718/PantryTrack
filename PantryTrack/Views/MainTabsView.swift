import Combine
import SwiftUI

@MainActor
struct MainTabsView: View {
    enum Tab: Hashable {
        case home, pantry, add, profile
    }

    let auth: AuthViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var pantry = PantryViewModel()
    @State private var tab: Tab = .home
    @State private var query = PantryQuery()
    @State private var pantryPath: [UUID] = []
    @State private var formID = UUID()
    @State private var now = Date.now
    private let clock = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if pantry.hasLoaded {
                tabs
            } else if let message = pantry.loadError {
                ContentUnavailableView {
                    Label("Pantry unavailable", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try again", action: pantry.load).buttonStyle(.borderedProminent)
                    Button("Lock pantry", action: auth.lock)
                }
            } else {
                ProgressView("Loading pantry…")
            }
        }
        .task { pantry.load() }
        .onReceive(clock) { now = $0 }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = .now }
        }
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            NavigationStack {
                DashboardView(
                    summary: DashboardViewModel(items: pantry.items, now: now),
                    openScope: showPantry,
                    addItem: { tab = .add }
                )
                .navigationDestination(for: UUID.self) { itemID in
                    ItemDetailView(pantry: pantry, itemID: itemID, now: now)
                }
            }
            .tabItem { Label("Home", systemImage: "house") }
            .tag(Tab.home)

            NavigationStack(path: $pantryPath) {
                PantryListView(pantry: pantry, query: $query, now: now, addItem: { tab = .add })
                    .navigationDestination(for: UUID.self) { itemID in
                        ItemDetailView(pantry: pantry, itemID: itemID, now: now)
                    }
            }
            .tabItem { Label("Pantry", systemImage: "basket") }
            .tag(Tab.pantry)

            NavigationStack {
                AddItemView(pantry: pantry, onCancel: {
                    tab = .home
                    formID = UUID()
                }, onSave: {
                    showPantry(.all)
                    formID = UUID()
                })
                .id(formID)
            }
            .tabItem { Label("Add item", systemImage: "plus.circle") }
            .tag(Tab.add)

            NavigationStack {
                ProfileView(pantry: pantry, lock: auth.lock, showDashboard: { tab = .home })
            }
            .tabItem { Label("Profile", systemImage: "person.crop.circle") }
            .tag(Tab.profile)
        }
    }

    private func showPantry(_ scope: PantryScope) {
        query = PantryQuery(scope: scope)
        pantryPath = []
        tab = .pantry
    }
}
