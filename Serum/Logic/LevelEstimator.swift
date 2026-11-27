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
}
