import SwiftUI
import UIKit

enum Theme {
    static let paper = adaptive(0xF7F7EF, 0x131A16)
    static let surface = adaptive(0xFFFFFF, 0x202A23)
    static let line = adaptive(0xE2E6D8, 0x39453B)
    static let ink = adaptive(0x18291F, 0xF0F4E8)
    static let muted = adaptive(0x536458, 0xB2C0B3)
    static let accent = adaptive(0x28634B, 0xA7DEB2)
    static let forest = color(0x233E32)
    static let lime = color(0xD9F199)

    static let freshFill = adaptive(0xE8F3DF, 0x2B4232)
    static let freshInk = adaptive(0x31593E, 0xC6E8BD)
    static let soonFill = adaptive(0xFFF0C8, 0x483920)
    static let soonInk = adaptive(0x704D13, 0xF9DA91)
    static let expiredFill = adaptive(0xFBE7E0, 0x4B2D27)
    static let expiredInk = adaptive(0x9A3427, 0xF6B5A7)

    private static func color(_ rgb: UInt32) -> Color {
        Color(uiColor: uiColor(rgb))
    }

    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            uiColor(traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    private static func uiColor(_ rgb: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((rgb >> 16) & 255) / 255,
            green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255,
            alpha: 1
        )
    }
}

struct Surface: ViewModifier {
    var radius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(Theme.line, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    func surface(radius: CGFloat = 22) -> some View {
        modifier(Surface(radius: radius))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 14)
            .foregroundStyle(Theme.lime)
            .background(Theme.forest, in: RoundedRectangle(cornerRadius: 15))
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}
