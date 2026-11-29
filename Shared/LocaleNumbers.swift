import Foundation

/// Sayi bicimi. Ekranda telefonun bolgesi kullanilir; CSV yedegi `csv` ile sabit kalir.
enum NumberLocale {
    /// CSV disa aktarma ve geri yukleme bu bicimi bekler.
    static let csv = Locale(identifier: "tr_TR")
}

/// Uygulama ve widget ortak sayi okuyucusu.
enum LocaleNumber {
    /// "16.031,91", "16,031.91", "16031,91", "16031.91", "16031" ve "₺1.200,50" / "1,200.50 USD" kabul edilir.
    /// Iki ayirici varsa sondaki ondaliktir. Tek ayirici ve tam uc hane belirsizdir:
    /// o zaman bolgenin ondalik isareti karar verir ("1,500" TR'de 1,5, EN'de 1500).
    static func parse(_ text: String, locale: Locale = .current) -> Double? {
        guard !text.contains("-"), !text.contains("\u{2212}") else { return nil }
        var t = text.filter { $0.isASCII && ($0.isNumber || $0 == "," || $0 == ".") }
        guard t.contains(where: \.isNumber) else { return nil }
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
            if count > 1 || (digitsAfter == 3 && String(separator) != localeDecimal) {
                t = t.replacingOccurrences(of: String(separator), with: "")
            } else {
                decimal(separator)
            }
        }
        guard let value = Double(t), value >= 0 else { return nil }
        return value
    }
}

/// Kayitli ilac adi degismez (eslesme ve yedek buna bagli); yalnizca ekranda molekul
/// adlari telefonun diline gore yazilir: Tirzepatid -> Tirzepatide. Widget de kullanir.
enum DrugName {
    static func display(_ stored: String) -> String {
        switch stored {
        case "Tirzepatid": return String(localized: "Tirzepatid", comment: "Molecule name")
        case "Semaglutid": return String(localized: "Semaglutid", comment: "Molecule name")
        case "Liraglutid": return String(localized: "Liraglutid", comment: "Molecule name")
        case "Dulaglutid": return String(localized: "Dulaglutid", comment: "Molecule name")
        case "Diğer": return String(localized: "Diğer", comment: "Other medicine")
        default: return stored
        }
    }
}
