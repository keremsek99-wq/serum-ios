import Foundation

struct DailyQuestion {
    let id: String
    let kicker: String
    let text: String
    let options: [String]
}

/// Gunde tek soru. Soru, son dozdan bu yana gecen gune gore secilir.
enum QuestionPicker {
    static func question(daysSinceDose: Int?) -> DailyQuestion {
        switch daysSinceDose {
        case .some(0...2):
            return DailyQuestion(
                id: "bulanti",
                kicker: "Dozdan sonraki \(max(1, (daysSinceDose ?? 0))). gün",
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
                text: "Bugün tartıldın mı?",
                options: ["Tartıldım", "Sonra"]
            )
        }
    }
}
