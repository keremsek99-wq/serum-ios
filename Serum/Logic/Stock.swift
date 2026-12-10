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
    static func label(remaining slots: Int?, boxes: [SupplyBox], unit: String = StockUnit.pen) -> String {
        guard let slots else { return String(localized: "Ekle") }
        if boxes.allSatisfy({ max(1, $0.dosesPerPen) == 1 }) {
            return count(slots, unit: unit)
        }
        return String(localized: "\(slots) doz")
    }

    /// Stok birimi ekranda telefonun diliyle: "kalem" EN'de "pen", "tablet" "tablet".
    static func unitWord(_ unit: String) -> String {
        switch unit {
        case StockUnit.tablet: return String(localized: "tablet", comment: "Stock unit, singular")
        case StockUnit.vial: return String(localized: "flakon", comment: "Stock unit, singular")
        default: return String(localized: "kalem", comment: "Stock unit, singular")
        }
    }

    /// Sayi ve birim, cogul ekiyle: "3 kalem" / "3 pens", "1 tablet" / "1 tablet".
    static func count(_ value: Int, unit: String) -> String {
        switch unit {
        case StockUnit.tablet: return String(localized: "\(value) tablet")
        case StockUnit.vial: return String(localized: "\(value) flakon")
        default: return String(localized: "\(value) kalem")
        }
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

enum Money {
    /// Para birimi Turk lirasi kalir; sayi bicimi bolgeye uyar: "16.031,91 TL" / "16,031.91 TL".
    static func tl(_ value: Double, locale: Locale = .current) -> String {
        value.formatted(.number.locale(locale).precision(.fractionLength(2))) + " TL"
    }

    /// Para birimi Settings'ten; TRY "16.031,91 TL" bicimini korur, digerleri bolgenin
    /// para bicimini kullanir ("$16,031.91"). Kayitli tutar cevrilmez.
    static func format(_ value: Double, currency: Currency = .current, locale: Locale = .current) -> String {
        if currency == .TRY { return tl(value, locale: locale) }
        return value.formatted(.currency(code: currency.rawValue).locale(locale).precision(.fractionLength(2)))
    }

    /// CSV degeri: sabit Turk sayi bicimi ve birim kodu ("1.200,50 TL", "1.200,50 USD").
    /// Okurken birim yok sayilir, eski dosyalar ayni sekilde okunur.
    static func csv(_ value: Double, currency: Currency = .current) -> String {
        value.formatted(.number.locale(NumberLocale.csv).precision(.fractionLength(2))) + " " + currency.unit
    }

    /// "16.031,91", "16,031.91", "16031,91", "16031.91" ve "16031" kabul edilir; birim yok sayilir.
    static func parse(_ text: String, locale: Locale = .current) -> Double? {
        LocaleNumber.parse(text, locale: locale)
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
