import Foundation
import SwiftData

/// Serum+ kapilari. Doz kaydi, seviye, hatirlatma, kilo, uyari ve yedek ucretsiz kalir.
enum PlusGate {
    static func canPreparePDF(isPremium: Bool, usedThisMonth: Int, freeAllowance: Int = 1) -> Bool {
        isPremium || usedThisMonth < freeAllowance
    }

    static func canAddDrug(existingCount: Int, isPremium: Bool) -> Bool {
        isPremium || existingCount < 1
    }

    static func canLogFromWidget(isPremium: Bool) -> Bool {
        isPremium
    }

    /// Ilk doz yokken satin alma ekrani acilmaz.
    static func offer(hasLoggedDose: Bool, isPremium: Bool) -> PlusOffer {
        if isPremium { return .unlocked }
        if !hasLoggedDose { return .waitForFirstDose }
        return .paywall
    }
}

enum PlusOffer: Equatable {
    case unlocked
    case waitForFirstDose
    case paywall
}

enum PDFQuota {
    static func monthKey(now: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month], from: now)
        return "serum.pdf.\(parts.year ?? 0).\(parts.month ?? 0)"
    }

    static func used(defaults: UserDefaults = .standard, now: Date = .now, calendar: Calendar = .current) -> Int {
        defaults.integer(forKey: monthKey(now: now, calendar: calendar))
    }

    static func recordUse(defaults: UserDefaults = .standard, now: Date = .now, calendar: Calendar = .current) {
        let key = monthKey(now: now, calendar: calendar)
        defaults.set(defaults.integer(forKey: key) + 1, forKey: key)
    }
}

enum ActiveMedication {
    static let stampKey = "serum.activeCreatedAt"

    static func pick(_ medications: [Medication], stamp: Double) -> Medication? {
        guard !medications.isEmpty else { return nil }
        if stamp > 0, let match = medications.first(where: { abs($0.createdAt.timeIntervalSince1970 - stamp) < 1 }) {
            return match
        }
        return medications.min(by: { $0.createdAt < $1.createdAt })
    }
}
