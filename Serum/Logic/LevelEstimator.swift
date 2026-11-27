import Foundation

/// Vucuttaki ilac seviyesinin kaba tahmini.
/// Basit ustel azalma kullanir, emilim suresini hesaba katmaz.
/// Sonuc tibbi bir olcum degildir; arayuzde her zaman "tahmini" etiketiyle gosterilir.
enum LevelEstimator {
    /// 0...1 arasi deger. 1, duzenli kullanimda doz sonrasi ulasilan tepe seviyedir.
    static func level(doses: [Date], halfLifeDays: Double, intervalDays: Int, at now: Date = .now) -> Double {
        guard halfLifeDays > 0, intervalDays > 0 else { return 0 }
        let k = log(2) / halfLifeDays
        let sum = doses
            .filter { $0 <= now }
            .reduce(0.0) { partial, date in
                partial + exp(-k * now.timeIntervalSince(date) / 86_400)
            }
        let steadyPeak = 1 / (1 - exp(-k * Double(intervalDays)))
        return min(1, max(0, sum / steadyPeak))
    }
}

/// Kurulumda sunulan hazir secenekler. Yarilanma omurleri urun bilgisindeki yaklasik degerlerdir.
struct MedicationPreset: Identifiable, Hashable {
    let id: String
    let title: String
    let halfLifeDays: Double?
    let intervalDays: Int

    static let all: [MedicationPreset] = [
        MedicationPreset(id: "semaglutid", title: "Semaglutid", halfLifeDays: 7, intervalDays: 7),
        MedicationPreset(id: "tirzepatid", title: "Tirzepatid", halfLifeDays: 5, intervalDays: 7),
        MedicationPreset(id: "diger", title: "Diğer", halfLifeDays: nil, intervalDays: 7)
    ]
}
