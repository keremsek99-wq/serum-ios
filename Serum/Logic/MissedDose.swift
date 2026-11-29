import Foundation

/// Kacirilan doz icin urun bilgisindeki pencere. Kisisel tavsiye degildir.
enum LateDose {
    private static let key = "serum.skippedDoses"

    static func isSkipped(name: String, due: Date, defaults: UserDefaults = .standard, calendar: Calendar = .current) -> Bool {
        let stamp = defaults.dictionary(forKey: key) as? [String: Double]
        guard let stored = stamp?[name] else { return false }
        let skipped = Date(timeIntervalSince1970: stored)
        return calendar.isDate(skipped, inSameDayAs: due)
    }

    static func skip(name: String, due: Date, defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        var stamp = defaults.dictionary(forKey: key) as? [String: Double] ?? [:]
        stamp[name] = calendar.startOfDay(for: due).timeIntervalSince1970
        defaults.set(stamp, forKey: key)
    }

    /// Atlanan gun bir sonraki araligi baslatir. Birden fazla atlama, kayitli son gune kadar ilerler.
    static func effectiveNext(lastDose: Date?, intervalDays: Int, name: String, defaults: UserDefaults = .standard, calendar: Calendar = .current) -> Date? {
        guard var next = DoseSchedule.nextDate(afterLastDose: lastDose, intervalDays: intervalDays, calendar: calendar) else { return nil }
        let stamp = defaults.dictionary(forKey: key) as? [String: Double]
        guard let stored = stamp?[name] else { return next }
        let skippedDay = calendar.startOfDay(for: Date(timeIntervalSince1970: stored))
        let step = max(1, intervalDays)
        var hops = 0
        while calendar.startOfDay(for: next) <= skippedDay, hops < 52 {
            guard let advanced = calendar.date(byAdding: .day, value: step, to: calendar.startOfDay(for: next)) else { break }
            next = advanced
            hops += 1
        }
        return next
    }
}

enum MissedDose {
    /// Planlanan doz gununden bugune kac tam gun gectigi. Bugun doz gunuyse 0.
    static func daysLate(lastDose: Date?, intervalDays: Int, now: Date, calendar: Calendar = .current) -> Int {
        guard let due = DoseSchedule.nextDate(afterLastDose: lastDose, intervalDays: intervalDays, calendar: calendar) else { return 0 }
        let days = calendar.dateComponents([.day], from: due, to: calendar.startOfDay(for: now)).day ?? 0
        return max(0, days)
    }

    /// Urun bilgisi ozeti. Her metin "tavsiye degildir" diye biter.
    /// Kaynaklar (ABD urun bilgisi, doz bolumu):
    /// - Ozempic: kacirilan dozdan sonra 5 gun icinde alinabilir; 5 gunden fazlaysa atlanir.
    /// - Wegovy: sonraki planli doza 2 gunden (48 saat) fazla varsa alinabilir; azsa atlanir.
    /// - Mounjaro / Zepbound: 4 gun (96 saat) icinde; fazlaysa atlanir.
    /// - Trulicity: sonraki doza en az 3 gun (72 saat) varsa alinabilir; azsa atlanir.
    /// - Rybelsus: kacirilan doz atlanir, ertesi gun devam. Ayni gun cift doz yok.
    /// - Saxenda: sonraki planli dozla devam. 3 gunden fazla ara icin doktoruna sor (0,6 mg ile yeniden baslama urun bilgisinde gecer).
    /// - Victoza: sonraki planli dozla devam. Telafi dozu yok.
    /// - Retatrutid: onayli urun bilgisi yok.
    static func note(presetID: String?, daysLate: Int) -> String {
        let late = daysLate > 0 ? String(localized: "Planlanan günden \(daysLate) gün geçti.") + " " : ""
        let body: String
        switch presetID {
        case "ozempic":
            body = String(localized: "Ozempic ürün bilgisi, kaçırılan dozdan sonraki 5 gün içinde alınabileceğini, 5 günden fazla geçtiyse o dozun atlanıp olağan güne dönüleceğini yazar.")
        case "wegovy":
            body = String(localized: "Wegovy ürün bilgisi, sonraki planlı doza 2 günden fazla varsa kaçırılan dozun alınabileceğini, 2 günden azsa atlanacağını yazar.")
        case "mounjaro", "zepbound", "tirzepatid":
            body = String(localized: "Tirzepatid ürün bilgisi (Mounjaro, Zepbound), kaçırılan dozdan sonraki 4 gün içinde alınabileceğini, 4 günden fazla geçtiyse atlanacağını yazar.")
        case "trulicity":
            body = String(localized: "Trulicity ürün bilgisi, sonraki doza en az 3 gün varsa kaçırılan dozun alınabileceğini, 3 günden azsa atlanacağını yazar.")
        case "rybelsus":
            body = String(localized: "Rybelsus ürün bilgisi, kaçırılan dozun atlanıp ertesi gün devam edilmesini yazar. Aynı gün iki doz alınmaz.")
        case "saxenda":
            body = String(localized: "Saxenda ürün bilgisi, kaçırılan dozun telafi edilmeden sonraki planlı dozla devam edilmesini yazar. Ara 3 günü geçtiyse doktoruna sor.")
        case "victoza":
            body = String(localized: "Victoza ürün bilgisi, kaçırılan dozun telafi edilmeden sonraki planlı dozla devam edilmesini yazar.")
        case "semaglutid":
            body = String(localized: "Semaglutidde pencere ürüne göre değişir: Ozempic için 5 gün, Wegovy için sonraki doza 2 günden fazla olması geçer.")
        case "retatrutid":
            body = String(localized: "Retatrutid için onaylı ürün bilgisi yok. Kaçırılan dozda doktoruna sor.")
        default:
            body = String(localized: "Bu ilaç için hazır bir ürün metni yok. Kaçırılan dozda kutu prospektüsüne bak veya doktoruna sor.")
        }
        return late + body + " " + String(localized: "Bu tıbbi tavsiye değildir.")
    }
}
