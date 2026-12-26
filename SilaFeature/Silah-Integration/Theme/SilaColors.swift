import SwiftUI
import UIKit

// ألوان صِلة من التصميم — غيّريها هنا مرة وحدة وتتغير في كل الشاشات
extension Color {
    static let silaPrimary    = Color(hex: 0x574585)   // البنفسجي الغامق: الزر والمايك
    static let silaSoft       = Color(hex: 0xD6D4E7)   // البنفسجي الفاتح: الأزرار المختارة
    static let silaBorder     = Color(hex: 0xC8C8DE)   // حدود الخانات
    static let silaRing       = Color(hex: 0xE0EAEA)   // الحلقة حول المايك
    static let silaBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 43.0/255, green: 46.0/255, blue: 63.0/255, alpha: 1)
            : UIColor(red: 245.0/255, green: 244.0/255, blue: 243.0/255, alpha: 1)
    })

    init(hex: UInt32) {
        self.init(red:   Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8)  & 0xFF) / 255,
                  blue:  Double(hex & 0xFF) / 255)
    }
}
