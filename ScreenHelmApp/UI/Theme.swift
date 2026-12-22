import AppKit
import SwiftUI

/// ScreenHelm's colours: warm greys around the amber of its icon, each with
/// a light and a dark version.
enum Theme {
    static let page = Color(nsColor: pageColor)
    static let sidebar = dynamic(0xF4F1EE, 0x1F1A17)
    static let card = dynamic(0xFFFFFF, 0x241F1C)
    /// Areas set into a card: the desk, a shape's background, a badge.
    static let inset = dynamic(0xF3EFEC, 0x302B27)
    static let line = dynamic(0xE8E2DE, 0x35302C)
    static let strongLine = dynamic(0xD4CBC4, 0x49413C)
    /// The empty part of the dial, and the displays' stands.
    static let track = dynamic(0xE4DDD8, 0x3E3732)

    static let text = dynamic(0x221B16, 0xF3F4F6)
    static let softText = dynamic(0x4D443D, 0xD0CBC8)
    static let faintText = dynamic(0x6C625A, 0xABA29C)

    /// Fills: the dial, switches, the main button. Too light for text on white.
    static let accent = dynamic(0xFB923C, 0xFFB066)
    /// Text, icons and outlines in the accent.
    static let accentText = dynamic(0x9A4208, 0xFFB066)
    /// Text on an accent fill.
    static let onAccent = Color(nsColor: color(0x2B1202))
    /// The dial's part above 100%.
    static let boost = dynamic(0xEA580C, 0xF97316)
    /// The chosen part of a segmented control: the system writes on it in
    /// white or black by its own choice, unreadable on the accent itself.
    static let selection = dynamic(0xFFE0C2, 0x7A4A20)
    static let accentWash = dynamic(0xFFB066, 0xFFB066, lightAlpha: 0.33, darkAlpha: 0.14)

    static let good = dynamic(0x15803D, 0x4ADE80)
    static let goodWash = dynamic(0x22C55E, 0x4ADE80, lightAlpha: 0.14, darkAlpha: 0.13)
    static let danger = dynamic(0xC52A2A, 0xFF7B7B)
    static let warning = dynamic(0x9A4208, 0xFFB066)

    /// The displays on the desk.
    static let bezel = dynamic(0x2A2320, 0x080605)
    static let screen = dynamic(0xDDD3CB, 0x3A322D)
    static let chosenScreen = dynamic(0xFDBA7D, 0x8A3F12)
    static let screenText = dynamic(0x221B16, 0xFFFFFF)
    static let screenDetail = dynamic(0x5A2A0A, 0xF1DDD0)

    static let pageColor = dynamicColor(0xFBFAF8, 0x171412)

    private static func dynamic(_ light: UInt32, _ dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: dynamicColor(light, dark, lightAlpha: lightAlpha, darkAlpha: darkAlpha))
    }

    private static func dynamicColor(_ light: UInt32, _ dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? color(dark, darkAlpha) : color(light, lightAlpha)
        }
    }

    private static func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}
