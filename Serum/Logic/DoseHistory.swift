import Foundation

/// Doz metninin hangi gunde gecerli oldugu. SwiftData modelinden bagimsiz, test edilebilir.
enum DoseHistory {
    /// Degisiklik, sorgulanan gunden sonra olduysa onceki metin doner.
    static func text(current: String, prior: String, changedAt: Date?, on date: Date, calendar: Calendar = .current) -> String {
        guard let changedAt, !prior.isEmpty else { return current }
        if calendar.startOfDay(for: changedAt) > calendar.startOfDay(for: date) {
            return prior
        }
        return current
    }

    /// Yeni doz metnini uygular. Ayni gun icindeki ikinci yazim, gun basindaki eski metni prior olarak birakir.
    static func adopting(
        current: String,
        prior: String,
        changedAt: Date?,
        newText: String,
        now: Date,
        calendar: Calendar = .current
    ) -> (dose: String, prior: String, changedAt: Date?) {
        let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != current else { return (current, prior, changedAt) }
        let changedToday = changedAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false
        let keptPrior = changedToday && !prior.isEmpty ? prior : current
        return (trimmed, keptPrior, now)
    }
}

/// Ayni takvim gununde tek tarti. Son tarti tutulur, digerleri silinir.
enum WeightDay {
    static func sameDayIndexes(in dates: [Date], on day: Date, calendar: Calendar = .current) -> (keep: Int?, drop: [Int]) {
        let indexes = dates.indices.filter { calendar.isDate(dates[$0], inSameDayAs: day) }
        guard let keep = indexes.max(by: { dates[$0] < dates[$1] }) else { return (nil, []) }
        return (keep, indexes.filter { $0 != keep })
    }
}
