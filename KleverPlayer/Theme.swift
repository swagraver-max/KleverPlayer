import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

enum PlayerTheme {
    static let bg = Color(hex: 0x070B14)
    static let card = Color(hex: 0x121A2B)
    static let accent = Color(hex: 0x3CE39A)
    static let accent2 = Color(hex: 0x7C5CFF)
    static let text = Color(hex: 0xF0EBFF)
    static let dim = Color(hex: 0x9CA7C0)
}
