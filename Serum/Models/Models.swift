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
    /// Doz metninden cozulen miligram. Cozulemezse nil; seviye tahmini o dozu esit agirlikta sayar.
    var doseMg: Double? = nil

    init(name: String, doseText: String, intervalDays: Int, halfLifeDays: Double?, createdAt: Date = .now) {
        self.name = name
        self.doseText = doseText
        self.intervalDays = intervalDays
        self.halfLifeDays = halfLifeDays
        self.createdAt = createdAt
        self.doseMg = DoseAmount.milligrams(from: doseText)
    }

    /// Verilen gunde gecerli olan doz metni. Bugunku degisiklik dunu etkilemez.
    func doseText(on date: Date, calendar: Calendar = .current) -> String {
        DoseHistory.text(current: doseText, prior: priorDoseText, changedAt: doseTextChangedAt, on: date, calendar: calendar)
    }

    /// Ilaci degistirir (ornegin Ozempic'ten Mounjaro'ya). Doz metni ve eski doz kayitlari durur.
    func adoptMedication(name: String, halfLifeDays: Double?, intervalDays: Int) {
        self.name = name
        self.halfLifeDays = halfLifeDays
        self.intervalDays = intervalDays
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
        doseMg = DoseAmount.milligrams(from: next.dose)
    }
}

@Model
final class DoseLog {
    var date: Date
    var medicationName: String
    var doseText: String
    var doseMg: Double? = nil

    init(date: Date = .now, medicationName: String, doseText: String, doseMg: Double? = nil) {
        self.date = date
        self.medicationName = medicationName
        self.doseText = doseText
        self.doseMg = doseMg ?? DoseAmount.milligrams(from: doseText)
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
    /// Bos ise eski kayit: tek ilac varsa ona baglanir. Dolu ise yalnizca o ilacin stoku.
    var medicationName: String = ""
    var vialCount: Int
    /// Bir kalemdeki doz sayisi. Eski flakon kayitlari 1 doz kabul edilir.
    var dosesPerPen: Int = 1
    /// Odenen tutar, TL.
    var pricePaid: Double

    init(date: Date = .now, doseText: String, vialCount: Int, pricePaid: Double, dosesPerPen: Int = 1, medicationName: String = "") {
        self.date = date
        self.doseText = doseText
        self.medicationName = medicationName
        self.vialCount = vialCount
        self.pricePaid = pricePaid
        self.dosesPerPen = max(1, dosesPerPen)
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

/// Dozla ayni anda secilen enjeksiyon bolgesi. Bos birakilabilir; doz kaydinin kendisi degismez.
@Model
final class DoseSite {
    var date: Date
    var site: String

    init(date: Date, site: String) {
        self.date = date
        self.site = site
    }
}

/// Kullanicinin isaretledigi belirti. Gunluk sorudan bagimsizdir.
@Model
final class SymptomNote {
    var date: Date
    var kind: String
    var severity: String

    init(date: Date = .now, kind: String, severity: String) {
        self.date = date
        self.kind = kind
        self.severity = severity
    }
}

/// Gunluk su bardagi ve protein isareti. Gunde tek kayit tutulur.
@Model
final class DailyHabit {
    var date: Date
    var waterGlasses: Int
    var proteinMarked: Bool

    init(date: Date = .now, waterGlasses: Int, proteinMarked: Bool) {
        self.date = date
        self.waterGlasses = waterGlasses
        self.proteinMarked = proteinMarked
    }
}

/// Depo semasinin surumleri. Model degistiginde yeni bir surum eklenir ve gecis plani yazilir;
/// boylece eski surumle olusturulmus depo acilirken veri kaybolmaz.
enum SerumSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [SerumSchemaV1.Medication.self, SerumSchemaV4.DoseLog.self, DailyAnswer.self, SerumSchemaV4.SupplyBox.self, WeightEntry.self]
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
        [SerumSchemaV4.Medication.self, SerumSchemaV4.DoseLog.self, DailyAnswer.self, SerumSchemaV4.SupplyBox.self, WeightEntry.self]
    }
}

/// Bolge ve belirti notu ekler. Onceki kayitlarin alanlari ayni kalir.
enum SerumSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [SerumSchemaV4.Medication.self, SerumSchemaV4.DoseLog.self, DailyAnswer.self, SerumSchemaV4.SupplyBox.self, WeightEntry.self, DoseSite.self, SymptomNote.self]
    }
}

/// Gunluk su ve protein isareti. Miligram ve kalem alani yoktur; canli modellerle karismasin.
enum SerumSchemaV4: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(4, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            SerumSchemaV4.Medication.self,
            SerumSchemaV4.DoseLog.self,
            DailyAnswer.self,
            SerumSchemaV4.SupplyBox.self,
            WeightEntry.self,
            DoseSite.self,
            SymptomNote.self,
            DailyHabit.self
        ]
    }

    @Model
    final class Medication {
        var name: String
        var doseText: String
        var intervalDays: Int
        var halfLifeDays: Double?
        var createdAt: Date
        var isMaintenance: Bool = false
        var priorDoseText: String = ""
        var doseTextChangedAt: Date? = nil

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
    final class SupplyBox {
        var date: Date
        var doseText: String
        var vialCount: Int
        var pricePaid: Double

        init(date: Date = .now, doseText: String, vialCount: Int, pricePaid: Double) {
            self.date = date
            self.doseText = doseText
            self.vialCount = vialCount
            self.pricePaid = pricePaid
        }
    }
}

/// Miligram dozu ve kalem basina doz. Retatrutid yarilanma omru ayrica temizlenir.
enum SerumSchemaV5: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(5, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Medication.self, DoseLog.self, DailyAnswer.self, SupplyBox.self, WeightEntry.self, DoseSite.self, SymptomNote.self, DailyHabit.self]
    }
}

enum SerumMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SerumSchemaV1.self, SerumSchemaV2.self, SerumSchemaV3.self, SerumSchemaV4.self, SerumSchemaV5.self]
    }

    static var stages: [MigrationStage] {
        [migrateV1toV2, migrateV2toV3, migrateV3toV4, migrateV4toV5]
    }

    /// Yeni alanlar varsayilan degerle eklenir: priorDoseText bos, doseTextChangedAt yok.
    static let migrateV1toV2 = MigrationStage.lightweight(
        fromVersion: SerumSchemaV1.self,
        toVersion: SerumSchemaV2.self
    )

    /// DoseSite ve SymptomNote tablolari eklenir. Eski doz, tarti ve kutu kayitlari tasinir.
    static let migrateV2toV3 = MigrationStage.lightweight(
        fromVersion: SerumSchemaV2.self,
        toVersion: SerumSchemaV3.self
    )

    /// DailyHabit tablosu eklenir.
    static let migrateV3toV4 = MigrationStage.lightweight(
        fromVersion: SerumSchemaV3.self,
        toVersion: SerumSchemaV4.self
    )

    /// doseMg ve dosesPerPen eklenir. Eski flakon sayisi kalem sayisi olur; doz/kalem varsayilan 1.
    static let migrateV4toV5 = MigrationStage.lightweight(
        fromVersion: SerumSchemaV4.self,
        toVersion: SerumSchemaV5.self
    )
}
