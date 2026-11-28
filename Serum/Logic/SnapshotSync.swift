import Foundation
import SwiftData
import WidgetKit

/// Bekleyen widget dozlarini depoya alir ve guncel goruntuyu App Group dosyasina yazar.
@MainActor
enum SnapshotSync {
    static func sync(context: ModelContext, medication: Medication?, doses: [DoseLog], canLogFromWidget: Bool) {
        let pending = SnapshotStore.read()?.pendingDoseDates ?? []
        if let medication {
            let existing = Set(doses.map { Int($0.date.timeIntervalSince1970) })
            for date in pending where !existing.contains(Int(date.timeIntervalSince1970)) {
                let text = medication.doseText
                context.insert(DoseLog(
                    date: date,
                    medicationName: medication.name,
                    doseText: text,
                    doseMg: medication.doseMg ?? DoseAmount.milligrams(from: text)
                ))
            }
            if !pending.isEmpty, !context.saveReporting() {
                return
            }
        }
        let freshDoses = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? doses
        let own = freshDoses.filter { dose in
            guard let medication else { return true }
            return dose.medicationName == medication.name
        }
        let snapshot = make(medication: medication, doses: own, canLogFromWidget: canLogFromWidget)
        SnapshotStore.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func make(medication: Medication?, doses: [DoseLog], canLogFromWidget: Bool, now: Date = .now) -> SerumSnapshot {
        guard let medication else { return .empty }
        let dates = doses.map(\.date).sorted().suffix(16)
        let mg = medication.doseMg ?? DoseAmount.milligrams(from: medication.doseText) ?? 0
        return SerumSnapshot(
            medicationName: medication.name,
            doseText: medication.doseText,
            doseMilligrams: mg,
            halfLifeDays: medication.halfLifeDays,
            intervalDays: medication.intervalDays,
            recentDoseDates: Array(dates),
            pendingDoseDates: [],
            canLogFromWidget: canLogFromWidget && !medication.name.isEmpty,
            updatedAt: now
        )
    }
}
