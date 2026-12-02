import SwiftUI

struct DashboardView: View {
    let inventory: InventoryViewModel
    let openPantry: (PantryScope) -> Void
    let addItem: () -> Void

    var body: some View {
        ScrollView {
            TimelineView(.everyMinute) { timeline in
                let summary = DashboardSummary(items: inventory.items, now: timeline.date)
                VStack(alignment: .leading, spacing: 22) {
                    hero(at: timeline.date)
                    if let error = inventory.loadError {
                        ErrorNotice(message: error) { Task { await inventory.refresh() } }
                    }
                    if inventory.hasLoaded || !inventory.items.isEmpty {
                        overview(summary)
                        recentlyStocked(summary.recent, now: timeline.date)
                    } else if inventory.loadError == nil {
                        ProgressView("Loading pantry…")
                            .frame(maxWidth: .infinity, minHeight: 120)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
        }
        .background(Theme.paper.ignoresSafeArea())
        .refreshable { await inventory.refresh() }
        .navigationTitle("Dashboard")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                HStack(spacing: 7) {
                    BrandMark(size: 27)
                    Text("Larder").font(.headline)
                }
                .accessibilityHidden(true)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add item", systemImage: "plus", action: addItem)
                    .labelStyle(.iconOnly)
                    .fontWeight(.semibold)
            }
        }
    }

    private func hero(at now: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.lime)
            Text("Your pantry")
                .font(.system(.largeTitle, design: .serif, weight: .bold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Text("See what’s stocked and what to use first.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.88))
        }
        .padding(.horizontal, 20)
        .padding(.top, 23)
        .padding(.bottom, 96)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .bottomTrailing) {
            Image("PantryHero")
                .resizable()
                .scaledToFit()
                .frame(height: 99)
                .padding(.trailing, 11)
                .accessibilityHidden(true)
        }
        .background(Theme.forest, in: RoundedRectangle(cornerRadius: 25))
        .clipShape(RoundedRectangle(cornerRadius: 25))
    }

    private func overview(_ summary: DashboardSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("At a glance")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        totalCard(summary)
                        expiringCard(summary)
                    }
                    HStack(spacing: 10) {
                        stockCard(summary)
                        expiredCard(summary)
                    }
                }
                VStack(spacing: 10) {
                    totalCard(summary)
                    expiringCard(summary)
                    stockCard(summary)
                    expiredCard(summary)
                }
            }
        }
    }

    private func totalCard(_ summary: DashboardSummary) -> some View {
        metric("Total items", count: summary.total, icon: "basket", scope: .all,
               fill: Theme.freshFill, ink: Theme.freshInk)
    }

    private func expiringCard(_ summary: DashboardSummary) -> some View {
        metric("Expiring soon", count: summary.expiring, icon: "clock", scope: .expiring,
               fill: Theme.soonFill, ink: Theme.soonInk)
    }

    private func stockCard(_ summary: DashboardSummary) -> some View {
        metric("Out of stock", count: summary.outOfStock, icon: "tray", scope: .outOfStock,
               fill: Theme.expiredFill, ink: Theme.expiredInk)
    }

    private func expiredCard(_ summary: DashboardSummary) -> some View {
        metric("Expired", count: summary.expired, icon: "exclamationmark.circle", scope: .expired,
               fill: Theme.expiredFill, ink: Theme.expiredInk)
    }

    private func metric(
        _ title: String, count: Int, icon: String, scope: PantryScope, fill: Color, ink: Color
    ) -> some View {
        Button {
            openPantry(scope)
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Image(systemName: icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ink)
                        .frame(width: 33, height: 33)
                        .background(fill, in: RoundedRectangle(cornerRadius: 10))
                    Spacer(minLength: 5)
                    Image(systemName: "arrow.up.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                }
                Text(count, format: .number)
                    .font(.system(.title2, design: .rounded, weight: .bold).monospacedDigit())
                    .foregroundStyle(Theme.ink)
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .surface(radius: 18)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(count)")
    }

    private func recentlyStocked(_ items: [PantryItem], now: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recently stocked")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !items.isEmpty {
                    Button("View all") { openPantry(.all) }
                        .font(.subheadline.weight(.semibold))
                }
            }
            if items.isEmpty {
                EmptyPanel(
                    title: "Your pantry is empty",
                    detail: "Add a grocery to track its quantity and expiry date.",
                    icon: "basket", actionTitle: "Add an item", action: addItem
                )
            } else {
                ForEach(items) { item in
                    NavigationLink(value: item.id) { ItemRow(item: item, now: now) }
                        .buttonStyle(.plain)
                }
            }
        }
    }
}
