import SwiftUI

enum CowColors {
    static let bgDark = Color(hex: 0x0B0E11)
    static let surfacePanel = Color(hex: 0x13171D)
    static let surfaceCard = Color(hex: 0x1B212A)
    static let surfacePad = Color(hex: 0x161B22)
    static let borderSubtle = Color(hex: 0x262F3A)

    static let accentGreen = Color(hex: 0x4FD1C5)
    static let accentGreenDim = Color(hex: 0x2D8A82)
    static let accentCyan = Color(hex: 0x38BDF8)
    static let accentRed = Color(hex: 0xEF4444)

    static let textPrimary = Color(hex: 0xF1F5F9)
    static let textSecondary = Color(hex: 0x94A3B8)
    static let textMuted = Color(hex: 0x64748B)
    static let onAccent = Color(hex: 0x061010)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
