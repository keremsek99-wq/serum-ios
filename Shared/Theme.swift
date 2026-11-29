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
    /// Silme ve uyari. Acik zeminde koyu kirmizi (5.9:1), koyu zeminde mercan (7.1:1).
    static let danger = adaptive(dark: 0xFF6B5E, light: 0xB3261E)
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

/// Metin Dynamic Type ile buyur. Varsayilan boyutta `size` ile ayni kalir.
/// Basliklar `.title` egrisiyle daha yavas buyur; boylece buyuk boyutta tasma olmaz.
struct SerumScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    var weight: Font.Weight
    var condensed: Bool
    var design: Font.Design

    init(size: CGFloat, weight: Font.Weight = .regular, condensed: Bool = false,
         design: Font.Design = .default, relativeTo style: Font.TextStyle = .body) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.condensed = condensed
        self.design = design
    }

    func body(content: Content) -> some View {
        let font = Font.system(size: size, weight: weight, design: design)
        content.font(condensed ? font.width(.condensed) : font)
    }
}

extension View {
    func serumText(_ size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(SerumScaledFont(size: size, weight: weight, design: design))
    }

    /// `Theme.display` karsiligi, Dynamic Type ile buyur.
    func serumDisplay(_ size: CGFloat) -> some View {
        modifier(SerumScaledFont(size: size, weight: .bold, condensed: true, relativeTo: size >= 34 ? .largeTitle : .title2))
    }

    /// `Theme.label` karsiligi, Dynamic Type ile buyur.
    func serumLabel(_ size: CGFloat = 12) -> some View {
        modifier(SerumScaledFont(size: size, weight: .semibold, relativeTo: .caption))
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
