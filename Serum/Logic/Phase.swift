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
        case .start: return "BAŞLANGIÇ"
        case .rise: return "YÜKSELİŞ"
        case .plateau: return "PLATO"
        case .balance: return "DENGE"
        }
    }

    var shortTitle: String {
        switch self {
        case .start: return "Başlangıç"
        case .rise: return "Yükseliş"
        case .plateau: return "Plato"
        case .balance: return "Denge"
        }
    }

    var kicker: String { "EVRE \(rawValue) · \(title)" }

    var summary: String {
        switch self {
        case .start:
            return "İlk dozlar. Vücut alışıyor. Günlük soru yan etkiye odaklanır."
        case .rise:
            return "Tedavi yerine oturdu. Kilo ve yan etki her doz basamağında ayrı izlenir."
        case .plateau:
            return "Kilo son 3 haftada dar bir aralıkta. Bu bir evre, hata değil. Doz kararı doktorunla."
        case .balance:
            return "Hedef artık kilo vermek değil, korumak. Çekirdek haftalık dengeyi gösterir."
        }
    }

    var colors: PhaseColors {
        switch self {
        case .start:
            return PhaseColors(highlight: Color(hex: 0xFFFFFF), main: Color(hex: 0xF2F2F2), shade: Color(hex: 0x8A8A8A))
        case .rise:
            return PhaseColors(highlight: Color(hex: 0xF6FFC2), main: Color(hex: 0xD7FF3A), shade: Color(hex: 0x7E9A0C))
        case .plateau:
            return PhaseColors(highlight: Color(hex: 0xFFE3A6), main: Color(hex: 0xFFB020), shade: Color(hex: 0x9A6200))
        case .balance:
            return PhaseColors(highlight: Color(hex: 0xC9FFF6), main: Color(hex: 0x3DE0C8), shade: Color(hex: 0x12806F))
        }
    }

    /// Kural sirasi: kullanici Denge'yi sectiyse Denge; 4 dozdan azsa Baslangic;
    /// son 21 gunde en az 3 tarti var ve aralarindaki fark 0,6 kg'i gecmiyorsa Plato; aksi halde Yukselis.
    static func current(doseCount: Int, weights: [WeightEntry], isMaintenance: Bool, now: Date = .now) -> Phase {
        if isMaintenance { return .balance }
        if doseCount < 4 { return .start }
        let cutoff = Calendar.current.date(byAdding: .day, value: -21, to: now) ?? now
        let recent = weights.filter { $0.date >= cutoff }.map(\.kg)
        if recent.count >= 3, let low = recent.min(), let high = recent.max(), high - low <= 0.6 {
            return .plateau
        }
        return .rise
    }
}
