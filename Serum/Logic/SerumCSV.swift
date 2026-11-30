import Foundation

/// Kayitlarin cihaz ici CSV cikti. Ayirici noktali virguldur; Turkce Excel boyle acar.
enum SerumCSV {
    struct Row: Equatable {
        var kind: String
        var date: Date
        var detail: String
        var value: String
    }

    /// Ilac satiri. Her ilac ayri yazilir; geri yuklemede doz metni de okunur.
    struct Drug: Equatable {
        var name: String
        var doseText: String
        var intervalDays: Int
    }

    static func text(medicationName: String, doseText: String, intervalDays: Int, rows: [Row], exportedAt: Date = .now) -> String {
        text(drugs: [Drug(name: medicationName, doseText: doseText, intervalDays: intervalDays)], rows: rows, exportedAt: exportedAt)
    }

    static func text(drugs: [Drug], rows: [Row], exportedAt: Date = .now) -> String {
        var lines = ["tür;tarih;ayrıntı;değer"]
        for drug in drugs {
            lines.append([
                "ilaç",
                iso(exportedAt),
                escape(drug.name),
                escape("aralık \(drug.intervalDays) gün · \(drug.doseText)")
            ].joined(separator: ";"))
        }
        for row in rows.sorted(by: { $0.date < $1.date }) {
            lines.append([
                escape(row.kind),
                iso(row.date),
                escape(row.detail),
                escape(row.value)
            ].joined(separator: ";"))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Excel/Numbers bu karakterle baslayan hucreyi formul sayar. Kullanicinin yazdigi ilac adi
    /// veya not "=..." ile baslarsa dosyayi acan bilgisayarda formul calismasin diye basina ' konur.
    static let formulaStarts: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]

    static func escape(_ value: String) -> String {
        var value = value
        if let first = value.first, formulaStarts.contains(first) {
            value = "'" + value
        }
        if value.contains(";") || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    /// escape'in ekledigi ' isaretini geri alir.
    static func unescapeFormula(_ value: String) -> String {
        guard value.hasPrefix("'"), let second = value.dropFirst().first, formulaStarts.contains(second) else { return value }
        return String(value.dropFirst())
    }

    private static func iso(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
