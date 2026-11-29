import Foundation

enum Stock {
    /// Kalan flakon sayisi. Ilk kutunun girildigi gunun basindan itibaren her doz kaydi bir flakon dusurur.
    /// Gun basi kullanilir, cunku kullanici cogu zaman once dozu kaydedip kutuyu sonra girer.
    /// Hic kutu girilmemisse nil doner.
    static func remaining(boxes: [SupplyBox], doses: [DoseLog], medicationName: String? = nil) -> Int? {
        let chosenBoxes = boxes.filter { box in
            guard let medicationName else { return true }
            return box.medicationName.isEmpty || box.medicationName == medicationName
        }
        let chosenDoses = doses.filter { dose in
            guard let medicationName else { return true }
            return dose.medicationName == medicationName
        }
        guard let firstBox = chosenBoxes.map(\.date).min() else { return nil }
        let first = Calendar.current.startOfDay(for: firstBox)
        let total = chosenBoxes.reduce(0) { $0 + $1.vialCount * max(1, $1.dosesPerPen) }
        let used = chosenDoses.filter { $0.date >= first }.count
        return max(0, total - used)
    }

    static func isLow(_ remaining: Int?) -> Bool {
        guard let remaining else { return false }
        return remaining <= 1
    }

    /// Eski kayitlarda her kalem 1 dozdur; o zaman birim "kalem". Yeni kayit doz sayisini soyler.
    static func label(remaining slots: Int?, boxes: [SupplyBox]) -> String {
        guard let slots else { return String(localized: "Ekle") }
        if boxes.allSatisfy({ max(1, $0.dosesPerPen) == 1 }) {
            return String(localized: "\(slots) kalem")
        }
        return String(localized: "\(slots) doz")
    }

    /// Stok birimi ekranda telefonun diliyle: "kalem" EN'de "pen", "tablet" "tablet".
    static func unitWord(_ unit: String) -> String {
        unit == "tablet" ? String(localized: "tablet", comment: "Stock unit, singular") : String(localized: "kalem", comment: "Stock unit, singular")
    }

    /// Sayi ve birim, cogul ekiyle: "3 kalem" / "3 pens", "1 tablet" / "1 tablet".
    static func count(_ value: Int, unit: String) -> String {
        unit == "tablet" ? String(localized: "\(value) tablet") : String(localized: "\(value) kalem")
    }

    static func reminder(remaining: Int, intervalDays: Int, unit: String = "kalem") -> String {
        switch remaining {
        case 0:
            return String(localized: "Kutu bitti. Yeni kutu şimdi gerekli.")
        case 1:
            return String(localized: "Son \(unitWord(unit)). Yeni kutuyu bu hafta al.")
        default:
            return String(localized: "\(remaining) doz yeter, yaklaşık \(remaining * intervalDays) gün.")
        }
    }
}

/// Sayi bicimi. Ekranda telefonun bolgesi kullanilir; CSV yedegi `csvLocale` ile sabit kalir.
enum NumberLocale {
    /// CSV disa aktarma ve geri yukleme bu bicimi bekler.
    static let csv = Locale(identifier: "tr_TR")
}

enum Money {
    /// Para birimi Turk lirasi kalir; sayi bicimi bolgeye uyar: "16.031,91 TL" / "16,031.91 TL".
    static func tl(_ value: Double, locale: Locale = .current) -> String {
        value.formatted(.number.locale(locale).precision(.fractionLength(2))) + " TL"
    }

    /// "16.031,91", "16,031.91", "16031,91", "16031.91" ve "16031" kabul edilir.
    /// Iki ayirici varsa sondaki ondaliktir. Tek ayirici ve tam uc hane belirsizdir:
    /// o zaman bolgenin ondalik isareti karar verir ("1,500" TR'de 1,5, EN'de 1500).
    static func parse(_ text: String, locale: Locale = .current) -> Double? {
        var t = text.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "TL", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
        guard !t.isEmpty else { return nil }
        let localeDecimal = locale.decimalSeparator ?? ","
        let commas = t.filter { $0 == "," }.count
        let dots = t.filter { $0 == "." }.count
        func decimal(_ separator: Character) {
            let other: Character = separator == "," ? "." : ","
            t = t.replacingOccurrences(of: String(other), with: "").replacingOccurrences(of: String(separator), with: ".")
        }
        if commas > 0 && dots > 0 {
            decimal(t.lastIndex(of: ",")! > t.lastIndex(of: ".")! ? "," : ".")
        } else if commas > 0 || dots > 0 {
            let separator: Character = commas > 0 ? "," : "."
            let count = max(commas, dots)
            let digitsAfter = t.distance(from: t.lastIndex(of: separator)!, to: t.endIndex) - 1
            if count > 1 {
                t = t.replacingOccurrences(of: String(separator), with: "")
            } else if digitsAfter == 3 && String(separator) != localeDecimal {
                t = t.replacingOccurrences(of: String(separator), with: "")
            } else {
                decimal(separator)
            }
        }
        guard let value = Double(t), value >= 0 else { return nil }
        return value
    }
}

enum Weight {
    static func kg(_ value: Double, signed: Bool = false, locale: Locale = .current) -> String {
        let number = abs(value).formatted(.number.locale(locale).precision(.fractionLength(1)))
        guard signed else { return number + " kg" }
        if value < -0.05 { return "\u{2212}" + number + " kg" }
        if value > 0.05 { return "+" + number + " kg" }
        return 0.0.formatted(.number.locale(locale).precision(.fractionLength(1))) + " kg"
    }

    /// Ilk kayittan son kayda degisim. Iki kayittan az varsa nil.
    static func change(_ entries: [WeightEntry]) -> Double? {
        let sorted = entries.sorted { $0.date < $1.date }
        guard sorted.count >= 2, let first = sorted.first, let last = sorted.last else { return nil }
        return last.kg - first.kg
    }

    static func parse(_ text: String, locale: Locale = .current) -> Double? {
        guard let value = Money.parse(text.replacingOccurrences(of: "kg", with: ""), locale: locale), (20...400).contains(value) else { return nil }
        return value
    }
}
