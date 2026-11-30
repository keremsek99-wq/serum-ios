import Foundation
import SwiftData
import WidgetKit

/// Bekleyen widget dozlarini depoya alir ve guncel goruntuyu paylasilan Anahtar Zinciri grubuna yazar.
@MainActor
enum SnapshotSync {
    static func sync(context: ModelContext, medications: [Medication], doses: [DoseLog], canLogFromWidget: Bool) {
        var pendingByName: [String: [Date]] = [:]
        for drug in SnapshotStore.read()?.drugs ?? [] {
            pendingByName[drug.name, default: []].append(contentsOf: drug.pendingDoseDates)
        }
        var inserted = false
        for medication in medications {
            let pending = pendingByName[medication.name] ?? []
            let existing = Set(doses.filter { $0.medicationName == medication.name }.map { Int($0.date.timeIntervalSince1970) })
            for date in pending where !existing.contains(Int(date.timeIntervalSince1970)) {
                let text = medication.doseText
                context.insert(DoseLog(
                    date: date,
                    medicationName: medication.name,
                    doseText: text,
                    doseMg: medication.doseMg ?? DoseAmount.milligrams(from: text)
                ))
                inserted = true
            }
        }
        if inserted, !context.saveReporting() { return }
        let fresh = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? doses
        SnapshotStore.write(make(medications: medications, doses: fresh, canLogFromWidget: canLogFromWidget))
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Kayit olmadan, yalnizca widget goruntusunu guncel hakla yeniden yazar (or. Serum+ acildi veya bitti).
    static func republish(context: ModelContext, activeStamp: Double, canLogFromWidget: Bool) {
        let medications = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        guard let active = ActiveMedication.pick(medications, stamp: activeStamp) else { return }
        let ordered = [active] + medications.filter { $0.persistentModelID != active.persistentModelID }
        let doses = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? []
        sync(context: context, medications: ordered, doses: doses, canLogFromWidget: canLogFromWidget)
    }

    static func make(medications: [Medication], doses: [DoseLog], canLogFromWidget: Bool, now: Date = .now) -> SerumSnapshot {
        let lines = medications.map { medication in
            let own = doses.filter { $0.medicationName == medication.name }.map(\.date).sorted().suffix(16)
            return DrugSnapshot(
                name: medication.name,
                doseText: medication.doseText,
                doseMilligrams: medication.doseMg ?? DoseAmount.milligrams(from: medication.doseText) ?? 0,
                halfLifeDays: medication.halfLifeDays,
                intervalDays: medication.intervalDays,
                recentDoseDates: Array(own),
                pendingDoseDates: []
            )
        }
        return SerumSnapshot(drugs: lines, canLogFromWidget: canLogFromWidget && !lines.isEmpty, updatedAt: now)
    }
}
