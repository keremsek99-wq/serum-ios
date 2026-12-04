import Foundation

struct DailyQuestion {
    let id: String
    let kicker: String
    let text: String
    let options: [String]
}

/// Gunde tek soru. Soru, son dozdan bu yana gecen gune gore secilir.
enum QuestionPicker {
    /// Secenekler kayitta Turkce anahtarla tutulur; ekranda telefonun diline cevrilir.
    static func display(_ option: String) -> String {
        String(localized: String.LocalizationValue(option))
    }

    /// Gunluk sorudan bagimsiz, her gun acilabilen tarti sorusu.
    static let weight = DailyQuestion(id: "tarti", kicker: String(localized: "Tartı"), text: String(localized: "Bugün kaç kilosun?"), options: [])

    static func question(daysSinceDose: Int?) -> DailyQuestion {
        switch daysSinceDose {
        case .some(0...2):
            return DailyQuestion(
                id: "bulanti",
                kicker: (daysSinceDose ?? 0) == 0 ? String(localized: "Doz günü") : String(localized: "Dozdan sonraki \(daysSinceDose ?? 0). gün"),
                text: String(localized: "Bulantı var mı?"),
                options: ["Yok", "Hafif", "Orta", "Şiddetli"]
            )
        case .some(3...4):
            return DailyQuestion(
                id: "istah",
                kicker: String(localized: "Hafta ortası"),
                text: String(localized: "İştahın nasıl?"),
                options: ["Çok az", "Az", "Normal", "Fazla"]
            )
        default:
            return DailyQuestion(
                id: "tarti",
                kicker: String(localized: "Doz öncesi"),
                text: String(localized: "Bugün kaç kilosun?"),
                options: []
            )
        }
    }
}
