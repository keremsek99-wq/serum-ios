import Foundation

/// Premium icgoruler. Tibbi sonuc degildir.
enum Insights {
    struct StepChange: Equatable {
        var doseText: String
        var doseCount: Int
        var weightChange: Double?
    }

    static func stepChanges(doses: [(date: Date, doseText: String)], weights: [(date: Date, kg: Double)]) -> [StepChange] {
        let sortedDoses = doses.sorted { $0.date < $1.date }
        let sortedWeights = weights.sorted { $0.date < $1.date }
        var groups: [(doseText: String, start: Date, count: Int)] = []
        for dose in sortedDoses {
            if let last = groups.last, last.doseText == dose.doseText {
                groups[groups.count - 1].count += 1
            } else {
                groups.append((dose.doseText, dose.date, 1))
            }
        }
        return groups.enumerated().map { index, group in
            let end = index + 1 < groups.count ? groups[index + 1].start : Date.distantFuture
            let baseline = sortedWeights.last { $0.date <= group.start } ?? sortedWeights.first { $0.date > group.start && $0.date < end }
            let latest = sortedWeights.last { $0.date < end }
            var change: Double?
            if let baseline, let latest, latest.date > baseline.date {
                change = latest.kg - baseline.kg
            }
            return StepChange(doseText: group.doseText, doseCount: group.count, weightChange: change)
        }
    }

    /// Negatif deger kilo kaybidir. Iki tartidan azsa nil.
    static func averageWeeklyLoss(weights: [(date: Date, kg: Double)]) -> Double? {
        let sorted = weights.sorted { $0.date < $1.date }
        guard let first = sorted.first, let last = sorted.last, last.date > first.date else { return nil }
        let weeks = last.date.timeIntervalSince(first.date) / (7 * 86_400)
        guard weeks > 0 else { return nil }
        return (last.kg - first.kg) / weeks
    }

    /// Dozdan sonraki pencere icindeki belirti sayisi ve pencere disindakiler.
    static func symptomSplit(symptoms: [Date], doses: [Date], windowDays: Int = 2) -> (near: Int, far: Int) {
        guard windowDays > 0 else { return (0, symptoms.count) }
        var near = 0
        for symptom in symptoms {
            let close = doses.contains { dose in
                let delta = symptom.timeIntervalSince(dose) / 86_400
                return delta >= 0 && delta <= Double(windowDays)
            }
            if close { near += 1 }
        }
        return (near, symptoms.count - near)
    }

    /// Beklenen doz araliklarina gore kayit orani. 0...1.
    static func adherence(doseDates: [Date], intervalDays: Int, now: Date, calendar: Calendar = .current) -> Double? {
        let sorted = doseDates.sorted()
        guard let first = sorted.first, intervalDays > 0 else { return nil }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: first), to: calendar.startOfDay(for: now)).day ?? 0
        let expected = max(1, days / intervalDays + 1)
        return min(1, Double(sorted.count) / Double(expected))
    }
}
