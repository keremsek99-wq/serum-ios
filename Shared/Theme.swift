import SwiftUI
import UIKit

enum Theme {
    static let ground = adaptive(dark: 0x0A0A0A, light: 0xF4F4EF)
    static let surface = adaptive(dark: 0x161616, light: 0xFFFFFF)
    static let line = adaptive(dark: 0x2E2E2E, light: 0xD5D5CE)
    static let ink = adaptive(dark: 0xFFFFFF, light: 0x141414)
    static let muted = adaptive(dark: 0xA3A3A3, light: 0x5C5C56)
    /// Kucuk etiket ve tint. Acik zeminde koyu zeytin, koyu zeminde limon.
    static let accent = adaptive(dark: 0xD7FF3A, light: 0x3F5600)
    /// Dugme ve secili kart. Iki modda da limon; uzerindeki yazi onAccent.
    static let accentFill = Color(hex: 0xD7FF3A)
    static let onAccent = Color(hex: 0x14180A)
    /// Cekirdek koyu kalir; parlak dolgu ustune koyu yazi biner.
    static let coreBase = Color(hex: 0x151A04)
    static let coreHighlight = Color(hex: 0xF6FFC2)
    static let coreShade = Color(hex: 0x7E9A0C)

    static func adaptive(dark: UInt32, light: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    /// Baslik fontu: sistem fontunun dar ve kalin kesimi.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold).width(.condensed)
    }

    static func label(_ size: CGFloat = 12) -> Font {
        .system(size: size, weight: .semibold)
    }
}

/// Govde metni Dynamic Type ile buyur. Varsayilan boyutta `size` ile ayni kalir.
struct SerumScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    var weight: Font.Weight

    init(size: CGFloat, weight: Font.Weight = .regular) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}

extension View {
    func serumText(_ size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(SerumScaledFont(size: size, weight: weight))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
