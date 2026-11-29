import Foundation

/// Vucuttaki ilac seviyesinin kaba tahmini.
/// Basit ustel azalma kullanir, emilim suresini hesaba katmaz.
/// Sonuc tibbi bir olcum degildir; arayuzde her zaman "tahmini" etiketiyle gosterilir.
enum LevelEstimator {
    /// 0...1 arasi deger. 1, duzenli kullanimda doz sonrasi ulasilan tepe seviyedir.
    /// intervalDays takvim araligidir: haftalik ilac 7, gunluk ilac 1. Yarilanma omru kesirli olabilir.
    static func level(doses: [Date], halfLifeDays: Double, intervalDays: Double, at now: Date = .now) -> Double {
        guard halfLifeDays > 0, intervalDays > 0 else { return 0 }
        let k = log(2) / halfLifeDays
        let sum = doses
            .filter { $0 <= now }
            .reduce(0.0) { partial, date in
                partial + exp(-k * now.timeIntervalSince(date) / 86_400)
            }
        let steadyPeak = 1 / (1 - exp(-k * intervalDays))
        return min(1, max(0, sum / steadyPeak))
    }

    /// Her dozu miligramiyla olcer. Referans, guncel dozun duzenli kullanimindeki tepedir.
    /// Ayni miligramla tekrarlanan dozlar, miligramsiz tahminle ayni orani verir.
    static func level(
        entries: [(date: Date, milligrams: Double)],
        halfLifeDays: Double,
        intervalDays: Double,
        referenceMilligrams: Double,
        at now: Date = .now
    ) -> Double {
        guard halfLifeDays > 0, intervalDays > 0, referenceMilligrams > 0 else { return 0 }
        let k = log(2) / halfLifeDays
        let sum = entries
            .filter { $0.date <= now && $0.milligrams > 0 }
            .reduce(0.0) { partial, entry in
                partial + entry.milligrams * exp(-k * now.timeIntervalSince(entry.date) / 86_400)
            }
        let steadyPeak = referenceMilligrams / (1 - exp(-k * intervalDays))
        guard steadyPeak > 0 else { return 0 }
        return min(1, max(0, sum / steadyPeak))
    }
}
