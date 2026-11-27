import SwiftUI
import UIKit

enum PantryTheme {
    static let background = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.07, green: 0.10, blue: 0.09, alpha: 1)
            : UIColor(red: 0.97, green: 0.96, blue: 0.92, alpha: 1)
    })

    static let surface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.12, green: 0.16, blue: 0.14, alpha: 1)
            : UIColor(red: 1, green: 0.99, blue: 0.97, alpha: 1)
    })

    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.52, green: 0.83, blue: 0.67, alpha: 1)
            : UIColor(red: 0.10, green: 0.36, blue: 0.24, alpha: 1)
    })

    static let forest = Color(red: 0.08, green: 0.25, blue: 0.18)
    static let mint = Color(red: 0.80, green: 0.94, blue: 0.73)

    static let amber = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.74, blue: 0.38, alpha: 1)
            : UIColor(red: 0.52, green: 0.30, blue: 0.06, alpha: 1)
    })

    static let red = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.63, blue: 0.56, alpha: 1)
            : UIColor(red: 0.65, green: 0.20, blue: 0.15, alpha: 1)
    })
}

extension View {
    func pantryCard() -> some View {
        self
            .background(PantryTheme.surface, in: RoundedRectangle(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20).strokeBorder(Color.primary.opacity(0.07))
            }
    }
}

struct PantryPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(PantryTheme.mint)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 12)
            .background(PantryTheme.forest, in: RoundedRectangle(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}
