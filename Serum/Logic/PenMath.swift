import Foundation

/// Kullanicinin girdigi sayilarla birim cevirme. Olcum degildir, doz onermez.
enum PenMath {
    /// U-100 insülin enjektöründe 1 mL = 100 birim. units = doz / (mg/mL) * birim/mL.
    static func unitsToDraw(doseMg: Double, concentrationMgPerMl: Double, unitsPerMl: Double = 100) -> Double? {
        guard doseMg > 0, concentrationMgPerMl > 0, unitsPerMl > 0 else { return nil }
        return doseMg / concentrationMgPerMl * unitsPerMl
    }

    /// Flakondaki tam doz sayisi. Kalan hacim * derisim / tek doz.
    static func dosesRemaining(volumeMl: Double, concentrationMgPerMl: Double, doseMg: Double) -> Double? {
        guard volumeMl > 0, concentrationMgPerMl > 0, doseMg > 0 else { return nil }
        return volumeMl * concentrationMgPerMl / doseMg
    }

    /// Cekilecek hacim, mL.
    static func volumeMl(doseMg: Double, concentrationMgPerMl: Double) -> Double? {
        guard doseMg > 0, concentrationMgPerMl > 0 else { return nil }
        return doseMg / concentrationMgPerMl
    }

    static func doseFromClicks(clicks: Int, mgPerClick: Double) -> Double? {
        guard clicks > 0, mgPerClick > 0 else { return nil }
        return Double(clicks) * mgPerClick
    }

    /// Doz, tik basina miligrama tam bolunuyorsa tik sayisi. Bolunmuyorsa nil.
    static func wholeClicks(doseMg: Double, mgPerClick: Double) -> Int? {
        guard doseMg > 0, mgPerClick > 0 else { return nil }
        let raw = doseMg / mgPerClick
        let rounded = raw.rounded()
        guard abs(raw - rounded) < 0.001, rounded >= 1, rounded < 10_000 else { return nil }
        return Int(rounded)
    }
}
