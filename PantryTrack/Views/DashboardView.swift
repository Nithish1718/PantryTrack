import SwiftUI

@MainActor
struct DashboardView: View {
    let summary: DashboardViewModel
    let openScope: (PantryScope) -> Void
    let addItem: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero
                LazyVGrid(columns: Array(
                    repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
                    count: typeSize.isAccessibilitySize ? 1 : 2
                ), spacing: 12) {
                    metric(.all, icon: "basket", color: PantryTheme.accent, title: "Total items")
                    metric(.expiringSoon, icon: "clock", color: PantryTheme.amber, title: "Expiring soon")
                    metric(.expired, icon: "calendar.badge.exclamationmark", color: PantryTheme.red, title: "Expired")
                    metric(.outOfStock, icon: "shippingbox", color: .secondary, title: "Out of stock")
                }

                if summary.items.isEmpty {
                    ContentUnavailableView(
                        "Your pantry is empty",
                        systemImage: "basket",
                        description: Text("Add a grocery item to start tracking its expiry.")
                    )
                    .frame(maxWidth: .infinity)
                } else {
                    if !summary.upcoming.isEmpty {
                        itemSection("Use soon", items: summary.upcoming)
                    }
                    itemSection("Recently added", items: summary.recent)
                }
            }
            .padding(16)
        }
        .background(PantryTheme.background.ignoresSafeArea())
        .navigationTitle("My Pantry")
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(summary.now, format: .dateTime.weekday(.wide).month(.abbreviated).day())
            } icon: {
                Image(systemName: "leaf")
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(PantryTheme.mint)

            Text("What’s in stock?")
                .font(.system(.title, design: .serif, weight: .bold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)

            Button(action: addItem) {
                Label("Add groceries", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .foregroundStyle(PantryTheme.forest)
                    .background(PantryTheme.mint, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .bottomTrailing) {
            Image(systemName: "leaf.circle")
                .font(.system(size: 116, weight: .ultraLight))
                .foregroundStyle(.white.opacity(0.13))
                .rotationEffect(.degrees(-20))
                .offset(x: 18, y: 28)
                .accessibilityHidden(true)
        }
        .background(PantryTheme.forest)
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    private func metric(_ scope: PantryScope, icon: String, color: Color, title: String) -> some View {
        Button {
            openScope(scope)
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                Image(systemName: icon).foregroundStyle(color).accessibilityHidden(true)
                Text(summary.count(for: scope), format: .number)
                    .font(.title2.bold().monospacedDigit())
                    .foregroundStyle(.primary)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .pantryCard()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func itemSection(_ title: String, items: [PantryItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(.title3, design: .serif, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            ForEach(items) { item in
                NavigationLink(value: item.id) {
                    ItemRow(item: item, now: summary.now)
                        .padding(12)
                        .pantryCard()
                }
                .buttonStyle(.plain)
            }
        }
    }
}
