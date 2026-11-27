import Foundation
import UserNotifications
import SwiftData

/// Yerel bildirimler: doz gunu ve son flakon. Sunucu yok; bildirimler cihazda planlanir.
enum Reminders {
    private static let doseDayID = "serum.doseDay"
    private static let lastVialID = "serum.lastVial"
    private static let titrationID = "serum.titration"

    /// Ekran goruntusu ve arayuz testlerinde izin penceresi akisi kesmesin diye kapali.
    static var isDisabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.string(forKey: "seedState") != nil || defaults.bool(forKey: "uiTesting")
    }

    enum Status {
        case on, off, notAsked, unavailable

        var text: String {
            switch self {
            case .on: return "Doz günü ve son flakon için bildirim açık."
            case .off: return "Bildirimler kapalı. iPhone Ayarlar'dan Serum için açabilirsin."
            case .notAsked: return "İlk doz kaydından sonra bildirim izni sorulur."
            case .unavailable: return "Bu oturumda bildirimler devre dışı."
            }
        }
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
    static func refresh(nextDose: Date?, remainingVials: Int?, stockUnit: String = "flakon", titrationAt: Date? = nil) async {
        guard !isDisabled else { return }
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        center.removePendingNotificationRequests(withIdentifiers: [doseDayID, lastVialID, titrationID])
        guard granted else { return }

        let calendar = Calendar.current
        if let nextDose {
            if let fire = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: nextDose), fire > .now {
                await schedule(id: doseDayID, title: "Doz günü.", body: "Hazırsın. Çekirdeğe basılı tutup kaydet.", at: fire)
            }
            if remainingVials == 1,
               let twoDaysBefore = calendar.date(byAdding: .day, value: -2, to: nextDose),
               let fire = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: twoDaysBefore), fire > .now {
                await schedule(id: lastVialID, title: "Son \(stockUnit).", body: "Sonraki doz için elinde bir \(stockUnit) kaldı.", at: fire)
            }
        }
        if let titrationAt, let fire = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: titrationAt), fire > .now {
            await schedule(
                id: titrationID,
                title: "Tipik bekleme süresi",
                body: "Ürün bilgisindeki bekleme dolmuş olabilir. Bu bir doz önerisi değildir.",
                at: fire
            )
        }
    }

    /// Depodaki guncel kayitlara gore bildirimleri bastan planlar.
    /// Doz, kutu veya kayit duzeltmesinden sonra, diske yazildiktan sonra cagrilir.
    @MainActor
    static func sync(context: ModelContext) {
        guard !isDisabled else { return }
        guard let medication = try? context.fetch(FetchDescriptor<Medication>()).first else {
            cancelAll()
            return
        }
        let doses = (try? context.fetch(FetchDescriptor<DoseLog>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        let boxes = (try? context.fetch(FetchDescriptor<SupplyBox>())) ?? []
        let calendar = Calendar.current
        let next = DoseSchedule.nextDate(afterLastDose: doses.first?.date, intervalDays: medication.intervalDays, calendar: calendar)
        let remaining = Stock.remaining(boxes: boxes, doses: doses)
        let presetID = MedicationPreset.matching(name: medication.name)?.id
        let started = medication.doseTextChangedAt ?? medication.createdAt
        let titration = presetID.flatMap {
            TitrationPlan.reminderDate(presetID: $0, currentDose: medication.doseText, startedAt: started, calendar: calendar)
        }
        let unit = MedicationPreset.matching(name: medication.name)?.stockUnit ?? "flakon"
        Task { await refresh(nextDose: next, remainingVials: remaining, stockUnit: unit, titrationAt: titration) }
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

    private static func schedule(id: String, title: String, body: String, at date: Date) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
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
