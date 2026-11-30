import SwiftUI

/// Palette colori ispirata al tema Tungsten di Cakewalk Sonar.
public enum SonarTheme {
    public static let backgroundPrimary = Color(hex: "#1A1B1E")
    public static let backgroundSecondary = Color(hex: "#23252A")
    public static let backgroundPanel = Color(hex: "#2B2D33")
    public static let borderSubtle = Color(hex: "#3B3E47")

    public static let textPrimary = Color(hex: "#ECEEF2")
    public static let textSecondary = Color(hex: "#9EA4B0")

    public static let accentOrange = Color(hex: "#E88B28")
    public static let accentBlue = Color(hex: "#3A8FD6")
    public static let recordRed = Color(hex: "#E04343")
    public static let soloGreen = Color(hex: "#46B862")
    public static let muteAmber = Color(hex: "#D9A726")
    public static let playGreen = Color(hex: "#45C466")

    public static let trackColors: [String] = [
        "#3A8FD6",
        "#E88B28",
        "#46B862",
        "#A366D9",
        "#D9536F",
        "#3BB5A8"
    ]
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (a, r, g, b) = (255, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 58, 143, 214)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
