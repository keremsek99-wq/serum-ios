import Foundation

/// Yuzde metni bolgeye gore: TR "%62", EN "62%". Tahmini degerlerde basa "~" gelir.
enum Percent {
    static func text(_ fraction: Double, approximate: Bool = false, locale: Locale = .current) -> String {
        let value = fraction.formatted(.percent.locale(locale).precision(.fractionLength(0)))
        return approximate ? "~" + value : value
    }
}
