import Foundation

/// Urun bilgisindeki tipik basamak takvimi. Doz onerisi degildir.
enum TitrationPlan {
    struct Upcoming: Equatable {
        let nextStrength: String
        /// Bu basamakta urun bilgisinin andigi en kisa bekleme.
        let minimumDays: Int
        /// Mevcut dozun basladigi gunden itibaren en erken artis gunu.
        let earliest: Date
        /// earliest bugunden sonraysa hala bekleniyor.
        let waiting: Bool
    }

    /// Basamaklar ve basamaklar arasi en kisa gun. Onayli takvimi olmayan ilaclar nil.
    /// Ozempic, Wegovy, Mounjaro, Zepbound, Trulicity: genellikle en az 4 hafta (28 gun).
    /// Rybelsus: 30 gun. Saxenda ve Victoza: 7 gun.
    static func ladder(presetID: String) -> (steps: [String], minimumDays: Int)? {
        switch presetID {
        case "ozempic":
            return (["0,25 mg", "0,5 mg", "1 mg", "2 mg"], 28)
        case "wegovy":
            return (["0,25 mg", "0,5 mg", "1 mg", "1,7 mg", "2,4 mg"], 28)
        case "rybelsus":
            return (["3 mg", "7 mg", "14 mg"], 30)
        case "tirzepatid", "mounjaro", "zepbound":
            return (MedicationPreset.tirzepatideStrengths, 28)
        case "saxenda":
            return (["0,6 mg", "1,2 mg", "1,8 mg", "2,4 mg", "3 mg"], 7)
        case "victoza":
            return (["0,6 mg", "1,2 mg", "1,8 mg"], 7)
        case "trulicity":
            return (["0,75 mg", "1,5 mg", "3 mg", "4,5 mg"], 28)
        default:
            return nil
        }
    }

    static func upcoming(presetID: String, currentDose: String, startedAt: Date, now: Date = .now, calendar: Calendar = .current) -> Upcoming? {
        guard let ladder = ladder(presetID: presetID) else { return nil }
        let current = normalize(currentDose)
        guard let index = ladder.steps.firstIndex(where: { normalize($0) == current }) else { return nil }
        let nextIndex = index + 1
        guard nextIndex < ladder.steps.count else { return nil }
        let start = calendar.startOfDay(for: startedAt)
        guard let earliest = calendar.date(byAdding: .day, value: ladder.minimumDays, to: start) else { return nil }
        let waiting = earliest > calendar.startOfDay(for: now)
        return Upcoming(nextStrength: ladder.steps[nextIndex], minimumDays: ladder.minimumDays, earliest: earliest, waiting: waiting)
    }

    /// Bildirim icin yalnizca gelecekteki en erken gun. Sure dolmussa veya basamak yoksa nil.
    static func reminderDate(presetID: String, currentDose: String, startedAt: Date, now: Date = .now, calendar: Calendar = .current) -> Date? {
        guard let plan = upcoming(presetID: presetID, currentDose: currentDose, startedAt: startedAt, now: now, calendar: calendar),
              plan.waiting else { return nil }
        return plan.earliest
    }

    static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".", with: ",")
    }
}
