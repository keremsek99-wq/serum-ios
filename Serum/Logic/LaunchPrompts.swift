import Foundation

// MARK: - Yenilikler (What's New)

/// Bir surumun "Yenilikler" ekraninda gosterilen tek satiri.
struct WhatsNewItem: Identifiable, Equatable {
    let id: String
    let symbol: String
    let title: String
    let detail: String
}

/// Yalnizca ana surum (major) yukseltmelerinde gosterilen notlar.
struct WhatsNewRelease: Equatable {
    let major: Int
    let items: [WhatsNewItem]
}

/// Veriye dayali katalog. Yeni bir ana surum icin `releases` listesine bir oge eklemek yeter.
/// Metinler dozla ilgili oneri icermez (App Store 1.4.2); yalnizca uygulamanin yaptigini anlatir.
enum WhatsNewCatalog {
    /// Hesaplanan ozellik: metinler o anki dilde okunur.
    static var releases: [WhatsNewRelease] {
        [
            WhatsNewRelease(major: 1, items: [
                WhatsNewItem(
                    id: "plus",
                    symbol: "sparkles",
                    title: String(localized: "Serum+ geldi"),
                    detail: String(localized: "Sınırsız doktor PDF’i, widget’tan kayıt, birden fazla ilaç ve içgörüler. Yıllık planda 1 hafta ücretsiz deneme. Doz kaydı, hatırlatma ve yedek ücretsiz kalır.")
                ),
                WhatsNewItem(
                    id: "reminders",
                    symbol: "bell.badge",
                    title: String(localized: "Daha güvenilir hatırlatmalar"),
                    detail: String(localized: "Bildirimden girilen kayıt doğru ilaca yazılır, aynı gün çift kayıt olmaz, kalem azalınca akşam bir kez haber verilir.")
                ),
                WhatsNewItem(
                    id: "backup",
                    symbol: "arrow.clockwise.icloud",
                    title: String(localized: "Yedekten eksiksiz geri yükleme"),
                    detail: String(localized: "CSV yedeği her ilacı, bölgeleri ve stoku olduğu gibi geri getirir.")
                ),
                WhatsNewItem(
                    id: "widget",
                    symbol: "apps.iphone",
                    title: String(localized: "Ana ekran widget’ı"),
                    detail: String(localized: "Sıradaki doza kalan süre ana ekranında. Serum+ ile widget’tan tek dokunuşla kayıt.")
                )
            ])
        ]
    }

    static func release(forMajor major: Int) -> WhatsNewRelease? {
        releases.first { $0.major == major }
    }
}

// MARK: - Degerlendirme ekrani icin gercek kullanici yorumlari

/// App Store'dan izinle alinmis gercek bir yorum. Uydurma veya ornek yorum eklenmez.
struct ReviewQuote: Identifiable, Equatable {
    let id: String
    let text: String
    let author: String
}

enum ReviewQuotes {
    /// Bos oldugu surece degerlendirme ekraninda yorum bolumu gizlidir.
    /// Yalnizca gercek App Store yorumlari, yazarinin izniyle eklenir.
    static let all: [ReviewQuote] = []

    static func visible(_ quotes: [ReviewQuote]) -> Bool { !quotes.isEmpty }
}

// MARK: - Destek ve App Store baglantilari

enum ReviewLinks {
    static let appStoreID = "6840014077"
    static let writeReview = URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")!

    /// Sitede yayinlanmis bir destek e-postasi yok; adres eklenince geri bildirim dogrudan
    /// e-posta taslagi acar. O zamana kadar destek sayfasina gider.
    static let supportEmail: String? = nil

    static func supportPage(languageCode: String?) -> URL {
        languageCode == "tr"
            ? URL(string: "https://serum-app-murex.vercel.app/support.html")!
            : URL(string: "https://serum-app-murex.vercel.app/en/support.html")!
    }

    /// Geri bildirim hedefi: e-posta varsa mailto, yoksa destek sayfasi.
    static func feedback(email: String? = supportEmail, version: String, languageCode: String?) -> URL {
        guard let email, !email.isEmpty else { return supportPage(languageCode: languageCode) }
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = email
        parts.queryItems = [URLQueryItem(name: "subject", value: "Serum \(version) – geri bildirim / feedback")]
        return parts.url ?? supportPage(languageCode: languageCode)
    }
}

// MARK: - Ne zaman gosterilir

/// Kalici durum. UserDefaults'ta tek JSON olarak durur.
struct LaunchPromptState: Codable, Equatable {
    /// Yenilikler ekraninin son gosterildigi (veya ilk kurulumda atlandigi) ana surum.
    var lastSeenMajor: Int?
    /// Uygulamanin acildigi farkli gunler ("yyyy-MM-dd"), en yenileri.
    var openDays: [String] = []
    /// Degerlendirme ekraninin en son gosterildigi an.
    var reviewLastShown: Date?
    /// Kullanici "Puan ver"e bastiysa ekran bir daha gelmez.
    var reviewRated = false
}

enum LaunchPrompt: Equatable {
    case none
    case whatsNew(WhatsNewRelease)
    case review
}

/// Yenilikler ve degerlendirme ekraninin kurallari. Saf mantik; birim testleri burada.
///
/// - Yenilikler yalnizca ana surum yukselince gelir. Ilk kurulumda gelmez (karsilama ekrani var).
/// - Degerlendirme ekrani Yenilikler'in hemen ardindan, ya da en az 3 doz kaydi ve 2 farkli
///   gunde acilistan sonra gelir. Ilk gun hic gelmez.
/// - Gosterildikten sonra 120 gun gelmez. "Puan ver"e basildiysa hic gelmez.
/// - "Uygulamayi begendin mi?" gibi bir suzgec yoktur (App Store 5.6.1); odul de yoktur.
enum LaunchPromptPolicy {
    static let cooldownDays = 120
    static let minimumDoses = 3
    static let minimumOpenDays = 2
    static let keptOpenDays = 14

    static func major(of version: String) -> Int {
        Int(version.split(separator: ".").first.map(String.init) ?? "") ?? 0
    }

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Acilis gununu kaydeder; ayni gun ikinci kez sayilmaz.
    static func recordOpen(_ state: inout LaunchPromptState, now: Date, calendar: Calendar = .current) {
        let key = dayKey(now, calendar: calendar)
        guard !state.openDays.contains(key) else { return }
        state.openDays.append(key)
        state.openDays.sort()
        if state.openDays.count > keptOpenDays {
            state.openDays.removeFirst(state.openDays.count - keptOpenDays)
        }
    }

    /// Kullanicinin uygulamayla ilk gunu mu? Ilk acilis kaydi ve en eski doz kaydindan erken olani esas alinir.
    static func isFirstDay(_ state: LaunchPromptState, earliestActivity: Date?, now: Date, calendar: Calendar = .current) -> Bool {
        let today = dayKey(now, calendar: calendar)
        var first = state.openDays.first ?? today
        if let earliestActivity {
            first = min(first, dayKey(earliestActivity, calendar: calendar))
        }
        return first >= today
    }

    static func inCooldown(_ state: LaunchPromptState, now: Date, calendar: Calendar = .current) -> Bool {
        guard let shown = state.reviewLastShown,
              let until = calendar.date(byAdding: .day, value: cooldownDays, to: shown) else { return false }
        return now < until
    }

    /// Yenilikler'den hemen sonra degerlendirme ekrani gelebilir mi?
    static func reviewAllowed(_ state: LaunchPromptState, earliestActivity: Date?, now: Date, calendar: Calendar = .current) -> Bool {
        !state.reviewRated
            && !inCooldown(state, now: now, calendar: calendar)
            && !isFirstDay(state, earliestActivity: earliestActivity, now: now, calendar: calendar)
    }

    /// Yenilikler olmadan kendi basina degerlendirme ekrani gelebilir mi?
    static func reviewDue(_ state: LaunchPromptState, doseCount: Int, earliestActivity: Date?, now: Date, calendar: Calendar = .current) -> Bool {
        reviewAllowed(state, earliestActivity: earliestActivity, now: now, calendar: calendar)
            && doseCount >= minimumDoses
            && state.openDays.count >= minimumOpenDays
    }

    /// Acilista ne gosterilecegine karar verir ve durumu gunceller (acilis gunu, gorulen surum).
    ///
    /// - Parameter hasMedication: Kurulum bitmis mi. Bitmemisse (ilk kurulum) yalnizca surum not edilir.
    static func decide(
        state: inout LaunchPromptState,
        version: String,
        hasMedication: Bool,
        doseCount: Int,
        earliestActivity: Date?,
        now: Date,
        calendar: Calendar = .current,
        releases: [WhatsNewRelease] = WhatsNewCatalog.releases
    ) -> LaunchPrompt {
        recordOpen(&state, now: now, calendar: calendar)
        let current = major(of: version)
        guard hasMedication else {
            // Ilk kurulum: karsilama ekrani yeniligi anlatir; bu surumun notlari gosterilmez.
            state.lastSeenMajor = max(state.lastSeenMajor ?? current, current)
            return .none
        }
        // Kaydi olan ama surum bilgisi tutulmamis kullanici, bu ozellikten onceki bir yapidan geliyor.
        let seen = state.lastSeenMajor ?? 0
        if current > seen {
            state.lastSeenMajor = current
            if let release = releases.first(where: { $0.major == current }), !release.items.isEmpty {
                return .whatsNew(release)
            }
        }
        if reviewDue(state, doseCount: doseCount, earliestActivity: earliestActivity, now: now, calendar: calendar) {
            return .review
        }
        return .none
    }

    static func markReviewShown(_ state: inout LaunchPromptState, now: Date) {
        state.reviewLastShown = now
    }

    static func markRated(_ state: inout LaunchPromptState) {
        state.reviewRated = true
    }
}

/// Durumun UserDefaults'ta saklanmasi.
enum LaunchPromptStore {
    static let key = "launchPrompts.state"

    static func load(_ defaults: UserDefaults = .standard) -> LaunchPromptState {
        guard let data = defaults.data(forKey: key),
              let state = try? JSONDecoder().decode(LaunchPromptState.self, from: data) else {
            return LaunchPromptState()
        }
        return state
    }

    static func save(_ state: LaunchPromptState, _ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: key)
        }
    }

    static func update(_ defaults: UserDefaults = .standard, _ change: (inout LaunchPromptState) -> Void) {
        var state = load(defaults)
        change(&state)
        save(state, defaults)
    }
}
