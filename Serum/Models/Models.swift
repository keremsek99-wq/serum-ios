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
    /// Kullanici Denge (idame) evresini kendisi acar.
    var isMaintenance: Bool = false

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

/// Satin alinan bir kutu. Fiyati kullanici girer; uygulama fiyat onermez.
@Model
final class SupplyBox {
    var date: Date
    var doseText: String
    var vialCount: Int
    /// Odenen tutar, TL.
    var pricePaid: Double

    init(date: Date = .now, doseText: String, vialCount: Int, pricePaid: Double) {
        self.date = date
        self.doseText = doseText
        self.vialCount = vialCount
        self.pricePaid = pricePaid
    }
}

@Model
final class WeightEntry {
    var date: Date
    var kg: Double

    init(date: Date = .now, kg: Double) {
        self.date = date
        self.kg = kg
    }
}

/// Depo semasinin surumleri. Model degistiginde yeni bir surum eklenir ve gecis plani yazilir;
/// boylece eski surumle olusturulmus depo acilirken veri kaybolmaz.
enum SerumSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Medication.self, DoseLog.self, DailyAnswer.self, SupplyBox.self, WeightEntry.self]
    }
}

enum SerumMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SerumSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
