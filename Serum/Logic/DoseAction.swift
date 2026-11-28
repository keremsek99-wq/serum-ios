import Foundation
import SwiftData

/// Bildirimdeki "Dozu kaydet" uygulamayi one getirmeden dozu yazar.
@MainActor
enum DoseAction {
    static func logFromNotification() {
        guard let context = Store.shared?.mainContext else { return }
        guard let medication = try? context.fetch(FetchDescriptor<Medication>()).first else { return }
        let text = medication.doseText
        let log = DoseLog(
            date: .now,
            medicationName: medication.name,
            doseText: text,
            doseMg: medication.doseMg ?? DoseAmount.milligrams(from: text)
        )
        context.insert(log)
        guard context.saveReporting() else { return }
        Reminders.sync(context: context)
    }
}
