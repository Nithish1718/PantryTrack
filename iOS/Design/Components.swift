import SwiftUI

struct BrandMark: View {
    var size: CGFloat = 36

    var body: some View {
        Image("BrandMark")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct CategoryThumbnail: View {
    let category: FoodCategory
    var size: CGFloat = 48

    var body: some View {
        Image(category.thumbnail)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct StatusPill: View {
    let status: Freshness

    var body: some View {
        Label(status.rawValue, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .foregroundStyle(ink)
            .background(fill, in: Capsule())
    }

    private var symbol: String {
        switch status {
        case .fresh: "leaf"
        case .expiringSoon: "clock"
        case .expired: "exclamationmark.circle"
        }
    }

    private var ink: Color {
        switch status {
        case .fresh: Theme.freshInk
        case .expiringSoon: Theme.soonInk
        case .expired: Theme.expiredInk
        }
    }

    private var fill: Color {
        switch status {
        case .fresh: Theme.freshFill
        case .expiringSoon: Theme.soonFill
        case .expired: Theme.expiredFill
        }
    }
}

struct ErrorNotice: View {
    let message: String
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(message, systemImage: "exclamationmark.circle")
                .font(.subheadline)
                .foregroundStyle(Theme.expiredInk)
            if let retry {
                Button("Try again", action: retry)
                    .font(.subheadline.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.expiredFill, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct EmptyPanel: View {
    let title: String
    let detail: String
    let icon: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 9) {
            Image(systemName: icon)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Theme.freshInk)
                .frame(width: 52, height: 52)
                .background(Theme.freshFill, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .padding(.top, 3)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(24)
        .surface()
    }
}

struct ItemRow: View {
    let item: PantryItem
    let now: Date

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CategoryThumbnail(category: item.category)
            VStack(alignment: .leading, spacing: 5) {
                Text(item.name)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Text("\(item.location.rawValue) · \(item.expiryDate.formatted)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    StatusPill(status: item.expiryDate.freshness(on: now))
                    if item.quantity == 0 {
                        Text("Out of stock")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.expiredInk)
                    }
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.muted)
                .padding(.top, 4)
                .accessibilityHidden(true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface(radius: 18)
        .accessibilityElement(children: .combine)
    }
}
