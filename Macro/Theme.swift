import UIKit
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

enum Palette {
    static let paper = Color(light: 0xF7F2E8, dark: 0x121110)
    static let card = Color(light: 0xFFFDF8, dark: 0x1C1A17)
    static let ink = Color(light: 0x1C1B18, dark: 0xF6F1E7)
    static let inkSoft = Color(light: 0x6B655A, dark: 0xA39C90)
    static let green = Color(light: 0x1F4D3A, dark: 0x7CBE9A)
    static let greenSoft = Color(light: 0xE4EADF, dark: 0x22322A)
    static let orange = Color(light: 0xB85E2C, dark: 0xE0925C)
    static let blue = Color(light: 0x39698A, dark: 0x86B4CE)
    static let track = Color(light: 0xE7DFCF, dark: 0x2C2924)
    static let hairline = Color(light: 0xE5DCCB, dark: 0x302C26)
}

struct CardBackground: ViewModifier {
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Palette.hairline, lineWidth: 1)
            )
    }
}

extension View {
    func card(padding: CGFloat = 18) -> some View {
        modifier(CardBackground(padding: padding))
    }

    func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.1)
            .foregroundStyle(Palette.inkSoft)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var enabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.paper)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Palette.green.opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.35))
            )
    }
}
