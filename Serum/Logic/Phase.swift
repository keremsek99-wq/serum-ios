import SwiftUI

struct PhaseColors {
    let highlight: Color
    let main: Color
    let shade: Color
}

/// Tedavinin evresi. Kullanicinin kayitlarindan turetilir; tibbi bir degerlendirme degildir.
enum Phase: Int, CaseIterable, Identifiable {
    case start = 1, rise, plateau, balance

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .start: return String(localized: "BAŞLANGIÇ")
        case .rise: return String(localized: "YÜKSELİŞ")
        case .plateau: return String(localized: "PLATO")
        case .balance: return String(localized: "DENGE")
        }
    }

    var shortTitle: String {
        switch self {
        case .start: return String(localized: "Başlangıç")
        case .rise: return String(localized: "Yükseliş")
        case .plateau: return String(localized: "Plato")
        case .balance: return String(localized: "Denge")
        }
    }

    var kicker: String { String(localized: "EVRE \(rawValue) · \(title)") }

    /// Sayfa uzerindeki evre yazisi. Kure ayni parlak renkleri kullanir.
    var label: Color {
        switch self {
        case .start: return Theme.adaptive(dark: 0xF2F2F2, light: 0x3A3A3A)
        case .rise: return Theme.accent
        case .plateau: return Theme.adaptive(dark: 0xFFB020, light: 0x8A4E00)
        case .balance: return Theme.adaptive(dark: 0x3DE0C8, light: 0x0C5C50)
        }
    }

    var summary: String {
        switch self {
        case .start:
            return String(localized: "İlk dozlar. Vücut alışıyor. Günlük soru yan etkiye odaklanır.")
        case .rise:
            return String(localized: "Tedavi yerine oturdu. Kilo ve yan etki her doz basamağında ayrı izlenir.")
        case .plateau:
            return String(localized: "Kilo son 3 haftada dar bir aralıkta. Bu bir evre, hata değil. Doz kararı doktorunla.")
        case .balance:
            return String(localized: "Hedef artık kilo vermek değil, korumak. Çekirdek haftalık dengeyi gösterir.")
        }
    }

    var colors: PhaseColors {
        switch self {
        case .start:
            // Acik limon: gri kure "kapali" gorunuyordu. Yukselis ile ayni aile, daha soluk.
            return PhaseColors(highlight: Color(hex: 0xFFFFFF), main: Color(hex: 0xE6FF86), shade: Color(hex: 0x93AD1F))
        case .rise:
            return PhaseColors(highlight: Color(hex: 0xF6FFC2), main: Color(hex: 0xD7FF3A), shade: Color(hex: 0x7E9A0C))
        case .plateau:
            return PhaseColors(highlight: Color(hex: 0xFFE3A6), main: Color(hex: 0xFFB020), shade: Color(hex: 0x9A6200))
        case .balance:
            return PhaseColors(highlight: Color(hex: 0xC9FFF6), main: Color(hex: 0x3DE0C8), shade: Color(hex: 0x12806F))
        }
    }

    /// Kural sirasi: kullanici Denge'yi sectiyse Denge; 4 dozdan azsa Baslangic;
    /// son 21 gunde en az 3 ayri gunde tarti var, ilk ve son tarti arasi en az 14 gun
    /// ve aralarindaki fark 0,6 kg'i gecmiyorsa Plato; aksi halde Yukselis.
    /// Ayni gunun birden fazla tartisi tek sayilir (gunun son tartisi).
    static func current(doseCount: Int, weights: [WeightEntry], isMaintenance: Bool, now: Date = .now) -> Phase {
        if isMaintenance { return .balance }
        if doseCount < 4 { return .start }
        let cutoff = Calendar.current.date(byAdding: .day, value: -21, to: now) ?? now
        let calendar = Calendar.current
        var latestPerDay: [Date: WeightEntry] = [:]
        for entry in weights where entry.date >= cutoff {
            let day = calendar.startOfDay(for: entry.date)
            if let existing = latestPerDay[day], existing.date > entry.date { continue }
            latestPerDay[day] = entry
        }
        let days = latestPerDay.keys.sorted()
        let values = latestPerDay.values.map(\.kg)
        if days.count >= 3, let firstDay = days.first, let lastDay = days.last,
           (calendar.dateComponents([.day], from: firstDay, to: lastDay).day ?? 0) >= 14,
           let low = values.min(), let high = values.max(), high - low <= 0.6 {
            return .plateau
        }
        return .rise
    }
}
