import SwiftUI

/// ألوان التطبيق: نفس تيل البرنامج على الكمبيوتر وصفحة الموبايل.
enum Theme {
    static let accent = Color(hex: 0x0F766E)
    static let accent2 = Color(hex: 0x0D9488)
    static let ink = Color(hex: 0x16202A)
    static let muted = Color(hex: 0x6B7A89)
    static let line = Color(hex: 0xE2E8ED)
    static let bg = Color(hex: 0xF2F5F7)
    static let card = Color.white
    static let good = Color(hex: 0x15803D)
    static let goodBG = Color(hex: 0xE7F5EC)
    static let bad = Color(hex: 0xB91C1C)
    static let badBG = Color(hex: 0xFDEAEA)
    static let warn = Color(hex: 0xB45309)
    static let warnBG = Color(hex: 0xFDF3E3)
    static let soft = Color(hex: 0xE9EFF1)
    /// علامة «فيه صنف غير مشفّر»: لون مش مستخدم في أي حالة تانية
    static let uncoded = Color(hex: 0x6D28D9)
    static let uncodedBG = Color(hex: 0xF1EBFF)
    static let radius: CGFloat = 16
    static let grad = LinearGradient(colors: [Theme.accent, Theme.accent2],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)
    static let shadow = Color.black.opacity(0.07)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255.0,
                  green: Double((hex >> 8) & 0xFF) / 255.0,
                  blue: Double(hex & 0xFF) / 255.0,
                  opacity: 1.0)
    }
}
