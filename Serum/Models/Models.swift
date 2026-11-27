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
    /// Doz metni bugun degistiyse, degisiklikten onceki metin. Dunun kaydi bunu kullanir.
    var priorDoseText: String = ""
    /// Guncel doz metninin gecerli olmaya basladigi an. Bos ise hic degismemis demektir.
    var doseTextChangedAt: Date? = nil

    init(name: String, doseText: String, intervalDays: Int, halfLifeDays: Double?, createdAt: Date = .now) {
        self.name = name
        self.doseText = doseText
        self.intervalDays = intervalDays
        self.halfLifeDays = halfLifeDays
        self.createdAt = createdAt
    }

    /// Verilen gunde gecerli olan doz metni. Bugunku degisiklik dunu etkilemez.
    func doseText(on date: Date, calendar: Calendar = .current) -> String {
        DoseHistory.text(current: doseText, prior: priorDoseText, changedAt: doseTextChangedAt, on: date, calendar: calendar)
    }

    /// Doktorun soyledigi yeni dozu kaydeder. Ayni gun icinde ikinci degisiklik, dunku metni korur.
    func adoptDose(_ newText: String, now: Date = .now, calendar: Calendar = .current) {
        let next = DoseHistory.adopting(
            current: doseText,
            prior: priorDoseText,
            changedAt: doseTextChangedAt,
            newText: newText,
            now: now,
            calendar: calendar
        )
        doseText = next.dose
        priorDoseText = next.prior
        doseTextChangedAt = next.changedAt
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

    /// Surum 1'deki ilac kaydi. Doz gecmisi alanlari yoktur. Varlik adi guncel Medication ile ayni kalir.
    @Model
    final class Medication {
        var name: String
        var doseText: String
        var intervalDays: Int
        var halfLifeDays: Double?
        var createdAt: Date
        var isMaintenance: Bool = false

        init(name: String, doseText: String, intervalDays: Int, halfLifeDays: Double?, createdAt: Date = .now) {
            self.name = name
            self.doseText = doseText
            self.intervalDays = intervalDays
            self.halfLifeDays = halfLifeDays
            self.createdAt = createdAt
        }
    }
}

enum SerumSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Medication.self, DoseLog.self, DailyAnswer.self, SupplyBox.self, WeightEntry.self]
    }
}

enum SerumMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SerumSchemaV1.self, SerumSchemaV2.self] }

    static var stages: [MigrationStage] {
        [migrateV1toV2]
    }

    /// Yeni alanlar varsayilan degerle eklenir: priorDoseText bos, doseTextChangedAt yok.
    static let migrateV1toV2 = MigrationStage.lightweight(
        fromVersion: SerumSchemaV1.self,
        toVersion: SerumSchemaV2.self
    )
}
