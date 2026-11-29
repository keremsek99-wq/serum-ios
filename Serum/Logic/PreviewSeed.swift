import Foundation
import SwiftData

/// "-seedState <ad>" baslatma argumaniyla ornek veri yukler. Yalnizca ekran goruntusu ve test icindir.
enum PreviewSeed {
    /// Ornek ilac adi uygulama diliyle: TR "Tirzepatid", diger dillerde "Tirzepatide".
    static var drug: String {
        Bundle.main.preferredLocalizations.first == "tr" ? "Tirzepatid" : "Tirzepatide"
    }

    @MainActor
    static func apply(_ state: String, to context: ModelContext) {
        if state == "dossier" {
            applyDossier(to: context)
            return
        }
        if state == "plateau" {
            applyPlateau(to: context)
            return
        }
        let dayOffsets: [Int]
        switch state {
        case "doseDay":
            dayOffsets = [-7, -14, -21]
        case "midweek":
            dayOffsets = [-3, -10, -17]
        case "preDose":
            dayOffsets = [-5, -12, -19]
        default:
            return
        }

        context.insert(Medication(name: drug, doseText: "5 mg", intervalDays: 7, halfLifeDays: 5))
        for offset in dayOffsets {
            let date = Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
            context.insert(DoseLog(date: date, medicationName: drug, doseText: "5 mg"))
        }
        let boxDate = Calendar.current.date(byAdding: .day, value: (dayOffsets.min() ?? 0) - 1, to: .now) ?? .now
        context.insert(SupplyBox(date: boxDate, doseText: "5 mg", vialCount: 4, pricePaid: 16_031.91))
        let firstDose = dayOffsets.min() ?? 0
        for (offset, kg) in [(firstDose - 1, 92.4), (firstDose + 6, 91.2), (firstDose + 13, 90.3)] {
            let date = Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
            context.insert(WeightEntry(date: date, kg: kg))
        }
        if state == "midweek" {
            let yesterday = Calendar.current.date(byAdding: .day, value: -2, to: .now) ?? .now
            context.insert(DailyAnswer(date: yesterday, questionID: "bulanti", answer: "Hafif"))
        }
        try? context.save()
    }

    /// Iki doz basamakli 11 haftalik ornek: 4 doz 2,5 mg, 7 doz 5 mg.
    @MainActor
    private static func applyDossier(to context: ModelContext) {
        func day(_ offset: Int) -> Date {
            Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
        }
        context.insert(Medication(name: drug, doseText: "5 mg", intervalDays: 7, halfLifeDays: 5))
        for offset in [-73, -66, -59, -52] {
            context.insert(DoseLog(date: day(offset), medicationName: drug, doseText: "2,5 mg"))
        }
        for offset in [-45, -38, -31, -24, -17, -10, -3] {
            context.insert(DoseLog(date: day(offset), medicationName: drug, doseText: "5 mg"))
        }
        for (offset, kg) in [(-74, 97.7), (-46, 94.8), (-4, 90.3)] {
            context.insert(WeightEntry(date: day(offset), kg: kg))
        }
        for (offset, answer) in [(-72, "Hafif"), (-65, "Hafif"), (-58, "Orta"), (-44, "Hafif"), (-37, "Hafif"), (-30, "Orta"), (-23, "Hafif"), (-16, "Hafif"), (-9, "Yok")] {
            context.insert(DailyAnswer(date: day(offset), questionID: "bulanti", answer: answer))
        }
        for (offset, dose, price) in [(-74, "2,5 mg", 12_294.55), (-46, "5 mg", 16_031.91), (-18, "5 mg", 16_031.91)] {
            context.insert(SupplyBox(date: day(offset), doseText: dose, vialCount: 4, pricePaid: price))
        }
        try? context.save()
    }

    /// 8 doz ve son 3 haftada sabit kilo: Plato evresi.
    @MainActor
    private static func applyPlateau(to context: ModelContext) {
        func day(_ offset: Int) -> Date {
            Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
        }
        context.insert(Medication(name: drug, doseText: "5 mg", intervalDays: 7, halfLifeDays: 5))
        for offset in stride(from: -3, through: -52, by: -7) {
            context.insert(DoseLog(date: day(offset), medicationName: drug, doseText: "5 mg"))
        }
        for (offset, kg) in [(-50, 95.0), (-30, 91.0), (-18, 90.4), (-11, 90.2), (-4, 90.5)] {
            context.insert(WeightEntry(date: day(offset), kg: kg))
        }
        try? context.save()
    }
}
