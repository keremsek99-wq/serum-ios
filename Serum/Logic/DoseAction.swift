import Foundation
import SwiftData

/// Bildirimdeki "Dozu kaydet" uygulamayi one getirmeden dozu yazar.
@MainActor
enum DoseAction {
    /// medicationName: bildirimin ait oldugu ilac. Yoksa (eski bildirim) secili ilac.
    static func logFromNotification(medicationName: String? = nil, now: Date = .now) {
        guard let context = Store.shared?.mainContext else { return }
        let medications = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        let stamp = UserDefaults.standard.double(forKey: ActiveMedication.stampKey)
        guard let medication = target(medications: medications, medicationName: medicationName, stamp: stamp) else { return }
        let existing = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? []
        // Bildirim merkezinde kalan eski bildirim, uygulamada zaten kaydedilmis dozu ikinci kez yazmasin.
        guard !alreadyLogged(doses: existing, medicationName: medication.name, now: now) else { return }
        let text = medication.doseText
        let log = DoseLog(
            date: now,
            medicationName: medication.name,
            doseText: text,
            doseMg: medication.doseMg ?? DoseAmount.milligrams(from: text)
        )
        context.insert(log)
        guard context.saveReporting() else { return }
        let doses = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? []
        let active = ActiveMedication.pick(medications, stamp: stamp) ?? medication
        let ordered = [active] + medications.filter { $0.persistentModelID != active.persistentModelID }
        SnapshotSync.sync(
            context: context,
            medications: ordered,
            doses: doses,
            canLogFromWidget: PlusEntitlement.shared.isPremium
        )
        Reminders.sync(context: context)
    }

    /// Bildirimdeki ilac hala kayitliysa o; degilse secili ilac.
    static func target(medications: [Medication], medicationName: String?, stamp: Double) -> Medication? {
        if let medicationName, let named = medications.first(where: { $0.name == medicationName }) {
            return named
        }
        return ActiveMedication.pick(medications, stamp: stamp)
    }

    /// Ayni ilac icin bugun bir doz zaten var mi.
    static func alreadyLogged(doses: [DoseLog], medicationName: String, now: Date, calendar: Calendar = .current) -> Bool {
        doses.contains { $0.medicationName == medicationName && calendar.isDate($0.date, inSameDayAs: now) }
    }
}
