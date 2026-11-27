import SwiftUI

struct ItemRow: View {
    let item: PantryItem
    let now: Date

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.category.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(PantryTheme.accent)
                .frame(width: 42, height: 42)
                .background(PantryTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.name).font(.headline).foregroundStyle(.primary)
                Text("\(item.location.rawValue) · \(item.quantityDescription)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if !item.isOutOfStock {
                    Text(FreshnessStatus.expiryDescription(daysRemaining: item.expiry.daysRemaining(from: now)))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ItemStatusBadge(item: item, now: now)
            }
            Spacer(minLength: 5)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct ItemStatusBadge: View {
    let item: PantryItem
    let now: Date

    private var appearance: (text: String, color: Color, icon: String) {
        if item.isOutOfStock { return ("Out of stock", .secondary, "shippingbox") }
        switch item.freshness(on: now) {
        case .fresh: return ("Fresh", PantryTheme.accent, "checkmark.circle")
        case .expiringSoon: return ("Expiring soon", PantryTheme.amber, "clock")
        case .expired: return ("Expired", PantryTheme.red, "exclamationmark.circle")
        }
    }

    var body: some View {
        let badge = appearance
        Label(badge.text, systemImage: badge.icon)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(badge.color)
            .background(badge.color.opacity(0.12), in: Capsule())
    }
}
