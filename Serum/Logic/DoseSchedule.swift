import Foundation

/// Sonraki doz gunu. Aralik takvim gunu cinsindendir; gunluk ilaclar icin 1.
enum DoseSchedule {
    static func nextDate(afterLastDose last: Date?, intervalDays: Int, calendar: Calendar = .current) -> Date? {
        guard intervalDays > 0, let last else { return nil }
        return calendar.date(byAdding: .day, value: intervalDays, to: calendar.startOfDay(for: last))
    }
}
