import Foundation

struct DailyQuestion {
    let id: String
    let kicker: String
    let text: String
    let options: [String]
}

/// Gunde tek soru. Soru, son dozdan bu yana gecen gune gore secilir.
enum QuestionPicker {
    /// Gunluk sorudan bagimsiz, her gun acilabilen tarti sorusu.
    static let weight = DailyQuestion(id: "tarti", kicker: "Tartı", text: "Bugün kaç kilosun?", options: [])

    static func question(daysSinceDose: Int?) -> DailyQuestion {
        switch daysSinceDose {
        case .some(0...2):
            return DailyQuestion(
                id: "bulanti",
                kicker: (daysSinceDose ?? 0) == 0 ? "Doz günü" : "Dozdan sonraki \(daysSinceDose ?? 0). gün",
                text: "Bulantı var mı?",
                options: ["Yok", "Hafif", "Orta", "Şiddetli"]
            )
        case .some(3...4):
            return DailyQuestion(
                id: "istah",
                kicker: "Hafta ortası",
                text: "İştahın nasıl?",
                options: ["Çok az", "Az", "Normal", "Fazla"]
            )
        default:
            return DailyQuestion(
                id: "tarti",
                kicker: "Doz öncesi",
                text: "Bugün kaç kilosun?",
                options: []
            )
        }
    }
}
