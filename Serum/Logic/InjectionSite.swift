import Foundation

/// Enjeksiyon bolgesi. Sira: karin, uyluk, kol, sonra basa doner.
enum InjectionSite: String, CaseIterable, Identifiable {
    case abdomen = "Karın"
    case thigh = "Uyluk"
    case arm = "Kol"

    var id: String { rawValue }

    /// Ekranda gosterilen ad; kayitta Turkce ham deger kalir.
    var title: String { String(localized: String.LocalizationValue(rawValue)) }

    /// Son kayitli bolgeden bir sonraki. Bilinmeyen veya bos metinde nil.
    static func next(after previous: String?) -> InjectionSite? {
        guard let previous, let current = InjectionSite(rawValue: previous) else { return nil }
        let all = Self.allCases
        guard let index = all.firstIndex(of: current) else { return nil }
        return all[(index + 1) % all.count]
    }

    static func hint(after previous: String?) -> String {
        guard let previous, !previous.isEmpty, let upcoming = next(after: previous) else {
            return String(localized: "Bölge seçmek zorunlu değil. Seçersen bir sonraki dozda sırayı hatırlatır.")
        }
        let last = InjectionSite(rawValue: previous)?.title ?? previous
        return String(localized: "Son bölge \(last). Sıradaki: \(upcoming.title).")
    }
}
