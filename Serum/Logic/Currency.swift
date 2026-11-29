import Foundation

/// Gosterilen para birimi. Yalnizca simge ve bicim degisir; kayitli tutarlar cevrilmez.
enum Currency: String, CaseIterable, Identifiable {
    case TRY, USD, EUR, GBP, GEL

    static let storageKey = "currencyCode"

    /// Ayarlardaki secim; yoksa veya taninmiyorsa TRY.
    static var current: Currency {
        Currency(code: UserDefaults.standard.string(forKey: storageKey))
    }

    /// Bilinmeyen veya eksik kod TRY olur (eski yedekler ve CSV).
    init(code: String?) {
        self = Currency(rawValue: (code ?? "").uppercased()) ?? .TRY
    }

    var id: String { rawValue }

    /// CSV ve tutar alani etiketi. TRY eskisi gibi "TL" yazilir.
    var unit: String { self == .TRY ? "TL" : rawValue }

    /// Ayarlarda: "USD · US Dollar" (telefonun dilinde).
    func title(locale: Locale = .current) -> String {
        let name = locale.localizedString(forCurrencyCode: rawValue) ?? rawValue
        return "\(rawValue) · \(name)"
    }

    /// CSV degerinin sonundaki birimden para birimi ("1.200,50 USD" -> USD). Birim yoksa nil.
    static func fromCSVValue(_ value: String) -> Currency? {
        let letters = value.uppercased().filter { $0.isLetter }
        if letters == "TL" { return .TRY }
        return Currency(rawValue: letters)
    }
}
