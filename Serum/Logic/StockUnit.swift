import Foundation

/// Stokun birimi: kalem, flakon veya tablet. Ilac adina gore saklanir.
/// Turkiye'de Mounjaro (tirzepatid) flakon olarak satilir; bu yuzden orada varsayilan flakondur.
enum StockUnit {
    static let pen = "kalem"
    static let vial = "flakon"
    static let tablet = "tablet"

    static func key(for name: String) -> String { "serum.stockUnit.\(name)" }

    /// Kullanici secmediyse: agizdan ilac tablet; Turkiye'de tirzepatid flakon; digerleri kalem.
    static func defaultUnit(for name: String, region: String? = Locale.current.region?.identifier) -> String {
        defaultUnit(preset: MedicationPreset.matching(name: name), region: region)
    }

    static func defaultUnit(preset: MedicationPreset?, region: String? = Locale.current.region?.identifier) -> String {
        guard let preset else { return pen }
        if preset.route == .oral { return tablet }
        if preset.molecule == "Tirzepatid", region == "TR" { return vial }
        return pen
    }

    static func current(for name: String, defaults: UserDefaults = .standard) -> String {
        if let stored = defaults.string(forKey: key(for: name)), [pen, vial, tablet].contains(stored) {
            return stored
        }
        return defaultUnit(for: name)
    }

    static func set(_ unit: String, for name: String, defaults: UserDefaults = .standard) {
        defaults.set(unit, forKey: key(for: name))
    }

    /// Yeni kutu icin varsayilan adet ve birim basina doz. Flakon kutusu 4 tek dozluk flakondur.
    static func boxDefaults(_ unit: String) -> (count: Int, dosesPerUnit: Int) {
        switch unit {
        case vial: return (4, 1)
        case tablet: return (30, 1)
        default: return (1, 4)
        }
    }
}
