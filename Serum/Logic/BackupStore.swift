import Foundation
import SwiftData

enum BackupStore {
    @MainActor
    static func make(context: ModelContext) -> SerumBackup {
        let medications = (try? context.fetch(FetchDescriptor<Medication>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        let doses = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? []
        let weights = (try? context.fetch(FetchDescriptor<WeightEntry>())) ?? []
        let symptoms = (try? context.fetch(FetchDescriptor<SymptomNote>())) ?? []
        let habits = (try? context.fetch(FetchDescriptor<DailyHabit>())) ?? []
        let boxes = (try? context.fetch(FetchDescriptor<SupplyBox>())) ?? []
        let answers = (try? context.fetch(FetchDescriptor<DailyAnswer>())) ?? []
        let sites = (try? context.fetch(FetchDescriptor<DoseSite>())) ?? []
        return SerumBackup(
            medications: medications.map {
                .init(
                    name: $0.name,
                    doseText: $0.doseText,
                    doseMg: $0.doseMg,
                    intervalDays: $0.intervalDays,
                    halfLifeDays: $0.halfLifeDays,
                    isMaintenance: $0.isMaintenance,
                    priorDoseText: $0.priorDoseText,
                    createdAt: $0.createdAt,
                    doseTextChangedAt: $0.doseTextChangedAt
                )
            },
            doses: doses.map { .init(date: $0.date, medicationName: $0.medicationName, doseText: $0.doseText, doseMg: $0.doseMg) },
            weights: weights.map { .init(date: $0.date, kg: $0.kg) },
            symptoms: symptoms.map { .init(date: $0.date, kind: $0.kind, severity: $0.severity) },
            habits: habits.map { .init(date: $0.date, waterGlasses: $0.waterGlasses, proteinMarked: $0.proteinMarked) },
            boxes: boxes.map { .init(date: $0.date, doseText: $0.doseText, vialCount: $0.vialCount, dosesPerPen: $0.dosesPerPen, pricePaid: $0.pricePaid, medicationName: $0.medicationName) },
            answers: answers.map { .init(date: $0.date, questionID: $0.questionID, answer: $0.answer) },
            sites: sites.map { .init(date: $0.date, site: $0.site) },
            currencyCode: Currency.current.rawValue
        )
    }

    /// Mevcut kayitlarin yerini yedek alir. Silme ve ekleme tek kayitta yapilir:
    /// cozum veya kayit basarisizsa eski veri yerinde kalir.
    @MainActor
    static func restore(_ data: Data, context: ModelContext) -> Bool {
        guard let backup = BackupCodec.decode(data: data) else { return false }
        do {
            try Store.eraseAll(context, save: false)
        } catch {
            context.rollback()
            return false
        }
        for medication in backup.medications {
            let item = Medication(
                name: medication.name,
                doseText: medication.doseText,
                intervalDays: medication.intervalDays,
                // Eski bir yedek retatrutid icin yarilanma omru tasiyabilir; seviye tahmini geri gelmesin.
                halfLifeDays: DataMigration.isRetatrutide(medication.name) ? nil : medication.halfLifeDays,
                createdAt: medication.createdAt
            )
            item.doseMg = medication.doseMg ?? DoseAmount.milligrams(from: medication.doseText)
            item.isMaintenance = medication.isMaintenance
            item.priorDoseText = medication.priorDoseText
            item.doseTextChangedAt = medication.doseTextChangedAt
            context.insert(item)
        }
        for dose in backup.doses {
            context.insert(DoseLog(date: dose.date, medicationName: dose.medicationName, doseText: dose.doseText, doseMg: dose.doseMg))
        }
        for weight in backup.weights {
            context.insert(WeightEntry(date: weight.date, kg: weight.kg))
        }
        for symptom in backup.symptoms {
            context.insert(SymptomNote(date: symptom.date, kind: symptom.kind, severity: symptom.severity))
        }
        for habit in backup.habits {
            context.insert(DailyHabit(date: habit.date, waterGlasses: habit.waterGlasses, proteinMarked: habit.proteinMarked))
        }
        for box in backup.boxes {
            context.insert(SupplyBox(date: box.date, doseText: box.doseText, vialCount: box.vialCount, pricePaid: box.pricePaid, dosesPerPen: box.dosesPerPen, medicationName: box.medicationName))
        }
        for answer in backup.answers {
            context.insert(DailyAnswer(date: answer.date, questionID: answer.questionID, answer: answer.answer))
        }
        for site in backup.sites {
            context.insert(DoseSite(date: site.date, site: site.site))
        }
        guard context.saveReporting() else {
            context.rollback()
            return false
        }
        SnapshotStore.clear()
        // Eski yedekte para birimi yoksa TRY.
        UserDefaults.standard.set(Currency(code: backup.currencyCode).rawValue, forKey: Currency.storageKey)
        return true
    }
}
