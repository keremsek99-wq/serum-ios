import Foundation
import SwiftData

/// Kullanicinin girdigi ilac. Isim ve doz serbest metindir; uygulama doz onermez.
@Model
final class Medication {
    var name: String
    var doseText: String
    var intervalDays: Int
    /// Yalnizca yarilanma omru yayimlanmis onayli ilaclarda dolu. Bos ise seviye tahmini gosterilmez.
    var halfLifeDays: Double?
    var createdAt: Date

    init(name: String, doseText: String, intervalDays: Int, halfLifeDays: Double?, createdAt: Date = .now) {
        self.name = name
        self.doseText = doseText
        self.intervalDays = intervalDays
        self.halfLifeDays = halfLifeDays
        self.createdAt = createdAt
    }
}

@Model
final class DoseLog {
    var date: Date
    var medicationName: String
    var doseText: String

    init(date: Date = .now, medicationName: String, doseText: String) {
        self.date = date
        self.medicationName = medicationName
        self.doseText = doseText
    }
}

@Model
final class DailyAnswer {
    var date: Date
    var questionID: String
    var answer: String

    init(date: Date = .now, questionID: String, answer: String) {
        self.date = date
        self.questionID = questionID
        self.answer = answer
    }
}
