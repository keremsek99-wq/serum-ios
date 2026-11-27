import Foundation
import SwiftData

/// "-seedState <ad>" baslatma argumaniyla ornek veri yukler. Yalnizca ekran goruntusu ve test icindir.
enum PreviewSeed {
    @MainActor
    static func apply(_ state: String, to context: ModelContext) {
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

        context.insert(Medication(name: "Tirzepatid", doseText: "5 mg", intervalDays: 7, halfLifeDays: 5))
        for offset in dayOffsets {
            let date = Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
            context.insert(DoseLog(date: date, medicationName: "Tirzepatid", doseText: "5 mg"))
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
}
