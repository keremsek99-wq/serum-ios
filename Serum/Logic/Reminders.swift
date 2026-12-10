import Foundation
@preconcurrency import UserNotifications
import SwiftData

/// Yerel bildirimler: doz gunu ve son flakon. Sunucu yok; bildirimler cihazda planlanir.
enum Reminders {
    private static let doseDayID = "serum.doseDay"
    private static let lastVialID = "serum.lastVial"
    static let doseCategoryID = "serum.doseDay"
    static let logDoseActionID = "serum.logDose"
    /// Doz bildirimi hangi ilac icin: "Dozu kaydet" eylemi o ilaca yazar, secili ilaca degil.
    static let medicationNameKey = "medicationName"

    /// Ekran goruntusu ve arayuz testlerinde izin penceresi akisi kesmesin diye kapali.
    static var isDisabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.string(forKey: "seedState") != nil || defaults.bool(forKey: "uiTesting")
    }

    enum Status {
        case on, off, notAsked, unavailable

        var text: String {
            switch self {
            case .on: return String(localized: "Doz günü ve son flakon için bildirim açık.")
            case .off: return String(localized: "Bildirimler kapalı. iPhone Ayarlar'dan Serum için açabilirsin.")
            case .notAsked: return String(localized: "İlk doz kaydından sonra bildirim izni sorulur.")
            case .unavailable: return String(localized: "Bu oturumda bildirimler devre dışı.")
            }
        }
    }

    /// Doz gunu bildiriminin saati. Kullanici Profil'den veya kurulumda secer; varsayilan 09:00.
    static let hourKey = "reminderHour"
    static let defaultHour = 9
    static let hourChoices = [7, 8, 9, 10, 12, 18, 20, 21]

    static func hour(defaults: UserDefaults = .standard) -> Int {
        let stored = defaults.object(forKey: hourKey) as? Int ?? defaultHour
        return (0...23).contains(stored) ? stored : defaultHour
    }

    /// "09:00" bicimi.
    static func hourLabel(_ hour: Int) -> String {
        String(format: "%02d:00", hour)
    }

    static func status() async -> Status {
        if isDisabled { return .unavailable }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return .on
        case .denied: return .off
        case .notDetermined: return .notAsked
        @unknown default: return .off
        }
    }

    /// Kayitlardan sonra cagrilir: izin yoksa ister, sonra bildirimleri bastan planlar.
    /// titrationAt urun bilgisindeki tipik beklemenin bittigi gundur; doz onerisi degildir.
    static func registerCategories() {
        let log = UNNotificationAction(identifier: logDoseActionID, title: String(localized: "Dozu kaydet"), options: [])
        let category = UNNotificationCategory(identifier: doseCategoryID, actions: [log], intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    struct Plan: Equatable {
        var token: String
        var name: String = ""
        var nextDose: Date?
        var remaining: Int?
        var unit: String
        var daysLate: Int
        var skipped: Bool
    }

    static func token(for name: String) -> String {
        let value = name.unicodeScalars.reduce(0) { ($0 &* 33 &+ Int($1.value)) & 0xFFFF }
        return String(value, radix: 16)
    }

    static func refresh(plans: [Plan]) async {
        guard !isDisabled else { return }
        let center = UNUserNotificationCenter.current()
        registerCategories()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        let pending = await center.pendingNotificationRequests()
        let stale = pending.map(\.identifier).filter {
            $0 == doseDayID || $0 == lastVialID || $0.hasPrefix("serum.dose.") || $0.hasPrefix("serum.stock.") || $0.hasPrefix("serum.late.")
        }
        center.removePendingNotificationRequests(withIdentifiers: stale)
        guard granted else { return }

        let calendar = Calendar.current
        for plan in plans {
            if let nextDose = plan.nextDose,
               let fire = calendar.date(bySettingHour: Reminders.hour(), minute: 0, second: 0, of: nextDose), fire > .now {
                await schedule(
                    id: "serum.dose.\(plan.token)",
                    title: doseDayTitle(name: plan.name, multipleDrugs: plans.count > 1),
                    body: String(localized: "Hazırsın. Çekirdeğe basılı tutup kaydet."),
                    at: fire,
                    category: doseCategoryID,
                    userInfo: [medicationNameKey: plan.name]
                )
            }
            if Stock.isLow(plan.remaining), let fire = stockFireDate(now: .now, calendar: calendar) {
                await schedule(
                    id: "serum.stock.\(plan.token)",
                    title: stockTitle(unit: plan.unit),
                    body: String(localized: "Kalan doz bir veya daha az. Bu bir hatırlatma, doz önermez."),
                    at: fire,
                    category: nil
                )
            }
            if plan.daysLate >= 1, !plan.skipped,
               let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)),
               let fire = calendar.date(bySettingHour: Reminders.hour(), minute: 0, second: 0, of: tomorrow), fire > .now {
                await schedule(
                    id: "serum.late.\(plan.token)",
                    title: String(localized: "Doz kaydı duruyor"),
                    body: String(localized: "Bu bir hatırlatma. Serum doz önermez."),
                    at: fire,
                    category: nil
                )
            }
        }
    }

    /// Depodaki guncel kayitlara gore bildirimleri bastan planlar.
    /// Doz, kutu veya kayit duzeltmesinden sonra, diske yazildiktan sonra cagrilir.
    @MainActor
    static func sync(context: ModelContext) {
        guard !isDisabled else { return }
        let medications = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        guard !medications.isEmpty else {
            cancelAll()
            return
        }
        let doses = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? []
        let boxes = (try? context.fetch(FetchDescriptor<SupplyBox>())) ?? []
        Task { await refresh(plans: plans(medications: medications, doses: doses, boxes: boxes)) }
    }

    /// Bildirim metnine gitmeden, ilac basina sonraki gun, gecikme ve stok.
    @MainActor
    static func plans(
        medications: [Medication],
        doses: [DoseLog],
        boxes: [SupplyBox],
        now: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> [Plan] {
        medications.map { medication in
            let own = doses.filter { $0.medicationName == medication.name }.sorted { $0.date > $1.date }
            let next = LateDose.effectiveNext(
                lastDose: own.first?.date,
                intervalDays: medication.intervalDays,
                name: medication.name,
                defaults: defaults,
                calendar: calendar
            )
            let late = next.map { max(0, calendar.dateComponents([.day], from: $0, to: calendar.startOfDay(for: now)).day ?? 0) } ?? 0
            return Plan(
                token: token(for: medication.name),
                name: medication.name,
                nextDose: next,
                remaining: Stock.remaining(boxes: boxes, doses: doses, medicationName: medication.name),
                unit: StockUnit.current(for: medication.name, defaults: defaults),
                daysLate: late,
                skipped: false
            )
        }
    }

    /// Planli bildirimlerin en yakini. Hic yoksa nil.
    static func nextScheduled() async -> Date? {
        guard !isDisabled else { return nil }
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return pending.compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }.min()
    }

    static func cancelAll() {
        guard !isDisabled else { return }
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    /// Bugun 20:00; o saat gectiyse yarin 20:00. Eskiden saat gecince "1 dakika sonra" kuruluyordu:
    /// aksam her acilista ve her kayitta yeni bir "bitiyor" bildirimi geliyordu.
    static func stockFireDate(now: Date, calendar: Calendar = .current) -> Date? {
        guard let today = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: now) else { return nil }
        if today > now { return today }
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return nil }
        return calendar.date(bySettingHour: 20, minute: 0, second: 0, of: tomorrow)
    }

    /// Tablet ilaclarda "kalem" denmez.
    static func stockTitle(unit: String) -> String {
        switch unit {
        case StockUnit.tablet: return String(localized: "Tabletler bitiyor")
        case StockUnit.vial: return String(localized: "Flakon bitiyor")
        default: return String(localized: "Kalem bitiyor")
        }
    }

    /// Birden fazla ilac varsa bildirim hangi ilac icin oldugunu soyler.
    static func doseDayTitle(name: String, multipleDrugs: Bool) -> String {
        guard multipleDrugs, !name.isEmpty else { return String(localized: "Doz günü.") }
        return String(localized: "Doz günü: \(MedicationPreset.displayName(name))")
    }

    private static func schedule(
        id: String, title: String, body: String, at date: Date, category: String?, userInfo: [String: String] = [:]
    ) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = userInfo
        if let category { content.categoryIdentifier = category }
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

extension ModelContext {
    /// Diske yazar. Basarisiz olursa bellekteki degisikligi geri alir ki ekran kaydedilmemis veriyi gostermesin.
    func saveReporting() -> Bool {
        do {
            try save()
            return true
        } catch {
            rollback()
            return false
        }
    }
}
