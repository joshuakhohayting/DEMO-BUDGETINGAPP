import SwiftUI

/// App color palette, sourced from the "Design System — Foundations" sheet.
/// Senior-friendly financial / home-utility style guide: high contrast,
/// minimum 4.5:1 contrast ratios, large touch targets.
enum Theme {

    // MARK: - Raw Palette

    /// Navy (Primary) — #1B2A4A
    static let navy = Color(hex: 0x1B2A4A)

    /// Blue — #2563EB
    static let blue = Color(hex: 0x2563EB)

    /// Light Blue — #DBEAFE
    static let lightBlue = Color(hex: 0xDBEAFE)

    /// Green — #16A34A
    static let green = Color(hex: 0x16A34A)

    /// Light Green — #DCFCE7
    static let lightGreen = Color(hex: 0xDCFCE7)

    /// Orange — #EA580C
    static let orange = Color(hex: 0xEA580C)

    /// Light Orange — #FFF7ED
    static let lightOrange = Color(hex: 0xFFF7ED)

    /// Red — #DC2626
    static let red = Color(hex: 0xDC2626)

    /// Light Red — #FEF2F2
    static let lightRed = Color(hex: 0xFEF2F2)

    /// White — #FFFFFF
    static let white = Color(hex: 0xFFFFFF)

    /// Light Gray — #F5F5F5
    static let lightGray = Color(hex: 0xF5F5F5)

    /// Medium Gray — #D4D4D4
    static let mediumGray = Color(hex: 0xD4D4D4)

    /// Dark Gray — #404040
    static let darkGray = Color(hex: 0x404040)

    /// Near Black — #1A1A1A
    static let nearBlack = Color(hex: 0x1A1A1A)

    // MARK: - Semantic Roles

    /// Primary brand color, used for primary buttons and key CTAs.
    static let primary = navy

    /// Accent color for links, selected tabs, and informational highlights.
    static let accent = blue

    /// Screen background.
    static let background = lightGray

    /// Card and sheet surfaces.
    static let surface = white

    /// Default border and divider color.
    static let border = mediumGray

    /// Primary body text.
    static let textPrimary = nearBlack

    /// Secondary / supporting text.
    static let textSecondary = darkGray

    /// Text placed on top of `primary` or other dark fills.
    static let textOnPrimary = white

    // MARK: - Status Colors

    /// Informational state (e.g. "Electric bill increased").
    static let info = blue
    static let infoBackground = lightBlue

    /// Success state (e.g. savings funded, on track).
    static let success = green
    static let successBackground = lightGreen

    /// Warning state (e.g. high heat risk, nearing budget).
    static let warning = orange
    static let warningBackground = lightOrange

    /// Danger / error state (e.g. payment overdue, invalid field).
    static let danger = red
    static let dangerBackground = lightRed

    // MARK: - Dark Mode Surfaces

    /// Dark mode screen background (deep navy).
    static let darkBackground = Color(hex: 0x0B1220)

    /// Dark mode card surface.
    static let darkSurface = Color(hex: 0x111B2E)

    /// Dark mode raised elements: progress tracks, icon wells, tab bar.
    static let darkSurfaceElevated = Color(hex: 0x1E293B)

    /// Dark mode card border / divider.
    static let darkBorder = Color(hex: 0x24304A)

    /// Dark mode secondary text.
    static let darkTextSecondary = Color(hex: 0xA3A3A3)
}

// MARK: - Hex Initializer

extension Color {
    /// Creates an opaque color from a 24-bit RGB hex value, e.g. `0x1B2A4A`.
    init(hex: UInt32) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }
}
