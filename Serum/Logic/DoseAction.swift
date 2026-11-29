import Foundation
import SwiftData

/// Bildirimdeki "Dozu kaydet" uygulamayi one getirmeden dozu yazar.
@MainActor
enum DoseAction {
    static func logFromNotification() {
        guard let context = Store.shared?.mainContext else { return }
        let medications = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        let stamp = UserDefaults.standard.double(forKey: ActiveMedication.stampKey)
        guard let medication = ActiveMedication.pick(medications, stamp: stamp) else { return }
        let text = medication.doseText
        let log = DoseLog(
            date: .now,
            medicationName: medication.name,
            doseText: text,
            doseMg: medication.doseMg ?? DoseAmount.milligrams(from: text)
        )
        context.insert(log)
        guard context.saveReporting() else { return }
        let doses = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? []
        let ordered = [medication] + medications.filter { $0.persistentModelID != medication.persistentModelID }
        SnapshotSync.sync(
            context: context,
            medications: ordered,
            doses: doses,
            canLogFromWidget: PlusEntitlement.shared.isPremium
        )
        Reminders.sync(context: context)
    }
}
