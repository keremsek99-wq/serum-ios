import Foundation

/// Kilo grafigi icin gunde tek nokta. Gunun son tartisi tutulur.
enum WeightTrend {
    struct Point: Equatable {
        let day: Date
        let kg: Double
    }

    static func dailyPoints(from entries: [WeightEntry], calendar: Calendar = .current) -> [Point] {
        var latest: [Date: (date: Date, kg: Double)] = [:]
        for entry in entries {
            let day = calendar.startOfDay(for: entry.date)
            if let existing = latest[day], existing.date > entry.date { continue }
            latest[day] = (entry.date, entry.kg)
        }
        return latest.keys.sorted().compactMap { day in
            guard let value = latest[day] else { return nil }
            return Point(day: day, kg: value.kg)
        }
    }

    /// Ilk noktadan son noktaya fark. Iki noktadan azsa nil.
    static func netChange(_ points: [Point]) -> Double? {
        guard points.count >= 2, let first = points.first, let last = points.last else { return nil }
        return last.kg - first.kg
    }
}
