import SwiftUI

/// ألوان التطبيق: نفس تيل البرنامج على الكمبيوتر وصفحة الموبايل.
enum Theme {
    // نفس ثيم برنامج الكمبيوتر: أزرق ورمادي
    static let accent = Color(hex: 0x2563EB)
    static let accent2 = Color(hex: 0x3B82F6)
    static let ink = Color(hex: 0x0F1F3D)
    static let muted = Color(hex: 0x5B6B85)
    static let line = Color(hex: 0xD8DFEA)
    static let bg = Color(hex: 0xE8ECF2)
    static let card = Color.white
    /// الأسطح والأشرطة
    static let soft = Color(hex: 0xEEF1F6)
    /// الزرار الفاتح
    static let lightButton = Color(hex: 0xD3E3F8)
    static let lightButtonPressed = Color(hex: 0xBED5F4)
    static let good = Color(hex: 0x15803D)
    static let goodBG = Color(hex: 0xE7F5EC)
    static let bad = Color(hex: 0xB91C1C)
    static let badBG = Color(hex: 0xFDEAEA)
    static let warn = Color(hex: 0xB45309)
    static let warnBG = Color(hex: 0xFDF3E3)
    /// علامة «فيه صنف غير مكود»: لون مش مستخدم في أي حالة تانية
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
