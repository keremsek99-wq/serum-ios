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

    static func reminder(remaining: Int, intervalDays: Int, unit: String = "kalem") -> String {
        switch remaining {
        case 0:
            return String(localized: "Kutu bitti. Yeni kutu şimdi gerekli.")
        case 1:
            return String(localized: "Son \(unit). Yeni kutuyu bu hafta al.")
        default:
            return String(localized: "\(remaining) doz yeter, yaklaşık \(remaining * intervalDays) gün.")
        }
    }
}

enum Money {
    private static let turkish = Locale(identifier: "tr_TR")

    static func tl(_ value: Double) -> String {
        value.formatted(.number.locale(turkish).precision(.fractionLength(2))) + " TL"
    }

    /// "16.031,91", "16031,91", "16031.91" ve "16031" girdilerini kabul eder.
    static func parse(_ text: String) -> Double? {
        var t = text.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "TL", with: "")
            .replacingOccurrences(of: " ", with: "")
        guard !t.isEmpty else { return nil }
        if t.contains(",") {
            t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if let dot = t.lastIndex(of: "."), t.filter({ $0 == "." }).count == 1,
                  t.distance(from: dot, to: t.endIndex) - 1 <= 2 {
            // Tek nokta ve en fazla iki hane: ondalik ayirici olarak yorumla.
        } else {
            t = t.replacingOccurrences(of: ".", with: "")
        }
        guard let value = Double(t), value >= 0 else { return nil }
        return value
    }
}

enum Weight {
    private static let turkish = Locale(identifier: "tr_TR")

    static func kg(_ value: Double, signed: Bool = false) -> String {
        let number = abs(value).formatted(.number.locale(turkish).precision(.fractionLength(1)))
        guard signed else { return number + " kg" }
        if value < -0.05 { return "\u{2212}" + number + " kg" }
        if value > 0.05 { return "+" + number + " kg" }
        return "0,0 kg"
    }

    /// Ilk kayittan son kayda degisim. Iki kayittan az varsa nil.
    static func change(_ entries: [WeightEntry]) -> Double? {
        let sorted = entries.sorted { $0.date < $1.date }
        guard sorted.count >= 2, let first = sorted.first, let last = sorted.last else { return nil }
        return last.kg - first.kg
    }

    static func parse(_ text: String) -> Double? {
        guard let value = Money.parse(text.replacingOccurrences(of: "kg", with: "")), (20...400).contains(value) else { return nil }
        return value
    }
}
