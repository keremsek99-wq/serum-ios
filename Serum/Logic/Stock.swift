import Foundation

enum Stock {
    /// Kalan flakon sayisi. Ilk kutunun girildigi gunun basindan itibaren her doz kaydi bir flakon dusurur.
    /// Gun basi kullanilir, cunku kullanici cogu zaman once dozu kaydedip kutuyu sonra girer.
    /// Hic kutu girilmemisse nil doner.
    static func remaining(boxes: [SupplyBox], doses: [DoseLog]) -> Int? {
        guard let firstBox = boxes.map(\.date).min() else { return nil }
        let first = Calendar.current.startOfDay(for: firstBox)
        let total = boxes.reduce(0) { $0 + $1.vialCount }
        let used = doses.filter { $0.date >= first }.count
        return max(0, total - used)
    }

    static func reminder(remaining: Int, intervalDays: Int) -> String {
        switch remaining {
        case 0:
            return "Kutu bitti. Yeni kutu şimdi gerekli."
        case 1:
            return "Son flakon. Yeni kutuyu bu hafta al."
        default:
            return "\(remaining) doz yeter. Yeni kutu hatırlatması \((remaining - 1) * intervalDays) gün sonra."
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
