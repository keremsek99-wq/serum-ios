import Foundation

/// Su ve protein isareti, gunde tek kayit.
enum HabitDay {
    static func sameDayIndex(in dates: [Date], on day: Date, calendar: Calendar = .current) -> Int? {
        dates.indices.filter { calendar.isDate(dates[$0], inSameDayAs: day) }.max(by: { dates[$0] < dates[$1] })
    }
}
