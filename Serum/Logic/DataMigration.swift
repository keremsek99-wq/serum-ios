import Foundation
import SwiftData

/// Surum 5 acilinca bir kez calisir. Doz metnini miligrama cevirir.
/// Retatrutid hazir ayari kaldirildigi icin yarilanma omru silinir; ad ve doz kayitlari durur.
enum DataMigration {
    static let retatrutideKey = "serum.v5.retatrutideCleared"

    @MainActor
    static func repair(_ context: ModelContext, clearRetatrutide: Bool) {
        let medications = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        for medication in medications {
            if medication.doseMg == nil {
                medication.doseMg = DoseAmount.milligrams(from: medication.doseText)
            }
            if clearRetatrutide, isRetatrutide(medication.name) {
                medication.halfLifeDays = nil
            }
        }
        let doses = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? []
        for dose in doses where dose.doseMg == nil {
            dose.doseMg = DoseAmount.milligrams(from: dose.doseText)
        }
        if let owner = medications.min(by: { $0.createdAt < $1.createdAt }) {
            let boxes = (try? context.fetch(FetchDescriptor<SupplyBox>())) ?? []
            for box in boxes where box.medicationName.isEmpty {
                box.medicationName = owner.name
            }
        }
        if context.hasChanges {
            _ = context.saveReporting()
        }
    }

    static func isRetatrutide(_ name: String) -> Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "tr_TR"))
            == "retatrutid"
    }
}
