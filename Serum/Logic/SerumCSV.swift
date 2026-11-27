import Foundation

/// Kayitlarin cihaz ici CSV cikti. Ayirici noktali virguldur; Turkce Excel boyle acar.
enum SerumCSV {
    struct Row: Equatable {
        var kind: String
        var date: Date
        var detail: String
        var value: String
    }

    static func text(medicationName: String, doseText: String, intervalDays: Int, rows: [Row], exportedAt: Date = .now) -> String {
        var lines = ["tür;tarih;ayrıntı;değer"]
        lines.append([
            "ilaç",
            iso(exportedAt),
            escape(medicationName),
            escape("aralık \(intervalDays) gün · \(doseText)")
        ].joined(separator: ";"))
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

    static func escape(_ value: String) -> String {
        if value.contains(";") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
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
