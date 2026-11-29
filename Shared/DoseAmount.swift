import Foundation

/// Doz metninden miligram. "5 mg", "2,5 mg", "0.25" kabul edilir.
enum DoseAmount {
    static func milligrams(from text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "mg", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let value = LocaleNumber.parse(trimmed, locale: NumberLocale.csv), value > 0, value < 100 else { return nil }
        return value
    }

    static func text(milligrams: Double, locale: Locale = .current) -> String {
        let number = milligrams.formatted(.number.locale(locale).precision(.fractionLength(0...2)))
        return number + " mg"
    }

    /// Kayitli doz metnini ekran icin bolgeye gore yazar: "2,5 mg" EN'de "2.5 mg".
    /// Yalnizca "sayi" veya "sayi mg" bicimindeki metin degisir; diger metin oldugu gibi kalir.
    static func display(_ text: String, locale: Locale = .current) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let number = trimmed.replacingOccurrences(of: "mg", with: "", options: [.caseInsensitive, .anchored, .backwards])
            .trimmingCharacters(in: .whitespaces)
        guard !number.isEmpty, number.allSatisfy({ $0.isNumber || $0 == "," || $0 == "." }),
              let value = LocaleNumber.parse(number, locale: NumberLocale.csv) else { return text }
        return self.text(milligrams: value, locale: locale)
    }
}
