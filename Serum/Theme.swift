import SwiftUI

enum Theme {
    static let ground = Color(hex: 0x0A0A0A)
    static let surface = Color(hex: 0x161616)
    static let line = Color(hex: 0x2E2E2E)
    static let muted = Color(hex: 0xA3A3A3)
    static let accent = Color(hex: 0xD7FF3A)
    static let coreBase = Color(hex: 0x151A04)
    static let coreHighlight = Color(hex: 0xF6FFC2)
    static let coreShade = Color(hex: 0x7E9A0C)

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
