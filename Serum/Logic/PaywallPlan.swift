import Foundation
import StoreKit

/// Paywall'da gosterilen tek plan. Fiyatlar her zaman StoreKit'ten (veya DEBUG'da StoreKit
/// yapilandirma dosyasindan) gelir; ekranda sabit fiyat yazilmaz.
struct PaywallPlan: Identifiable, Equatable {
    enum Kind: Equatable {
        case monthly, yearly, lifetime, other
    }

    let id: String
    /// Donem fiyati (yillik planda yillik tutar).
    let price: Decimal
    /// App Store'un yerel bicimli fiyati, ornegin "₺599,99".
    let displayPrice: String
    let period: PlusPeriod
    let formatStyle: Decimal.FormatStyle.Currency
    /// Kullanici uygunsa tanitim teklifi (ucretsiz deneme vb.). StoreKit bildirmiyorsa nil.
    let intro: PaywallIntro?

    static let monthlyID = "serum.plus.monthly"
    static let yearlyID = "serum.plus.yearly"
    static let lifetimeID = "serum.plus.lifetime"
    /// Paywall acildiginda secili gelen plan.
    static let defaultSelectionID = yearlyID

    var kind: Kind {
        switch id {
        case Self.monthlyID: return .monthly
        case Self.yearlyID: return .yearly
        case Self.lifetimeID: return .lifetime
        default: return .other
        }
    }

    var title: String {
        switch kind {
        case .monthly: return String(localized: "Aylık")
        case .yearly: return String(localized: "Yıllık")
        case .lifetime: return String(localized: "Ömür boyu")
        case .other: return id
        }
    }

    /// Yillik planin aya dusen karsiligi. Yalnizca ek bilgi; asil fiyat her zaman daha belirgin gosterilir (3.1.2).
    var monthlyEquivalentPrice: String? {
        let months: Int
        switch period {
        case .year(let n): months = 12 * n
        default: return nil
        }
        guard months > 1 else { return nil }
        return formatStyle.format(price / Decimal(months))
    }

    /// Ekrandaki sira: yillik (onerilen), aylik, omur boyu.
    static func displayOrder(_ plans: [PaywallPlan]) -> [PaywallPlan] {
        let order = [yearlyID, monthlyID, lifetimeID]
        return plans.sorted {
            (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max)
        }
    }

    /// Yillik planin, 12 ay aylik odemeye gore tasarrufu (tam yuzde, asagi yuvarlanir; abartilmaz).
    /// Yillik daha ucuz degilse veya planlardan biri yoksa nil.
    static func yearlySavingsPercent(in plans: [PaywallPlan]) -> Int? {
        guard let monthly = plans.first(where: { $0.kind == .monthly }),
              let yearly = plans.first(where: { $0.kind == .yearly }),
              monthly.period == .month(1), yearly.period == .year(1) else { return nil }
        return savingsPercent(monthly: monthly.price, yearly: yearly.price)
    }

    static func savingsPercent(monthly: Decimal, yearly: Decimal) -> Int? {
        let fullYear = monthly * 12
        guard fullYear > 0, yearly > 0, yearly < fullYear else { return nil }
        let percent = NSDecimalNumber(decimal: (fullYear - yearly) / fullYear * 100).doubleValue
        let floored = Int(percent.rounded(.down))
        return floored >= 1 ? floored : nil
    }
}

/// StoreKit tanitim teklifi; yalnizca StoreKit bildirdiginde ve kullanici uygunsa vardir.
struct PaywallIntro: Equatable {
    enum Mode: Equatable {
        case freeTrial, payAsYouGo, payUpFront
    }

    let mode: Mode
    /// Teklifin toplam suresi (donem x donem sayisi).
    let duration: PlusPeriod
    let displayPrice: String
}

/// Paywall metinleri. Saf fonksiyonlar; testlerde dogrudan denenir.
enum PaywallCopy {
    static func cta(for plan: PaywallPlan?) -> String {
        guard let plan else { return String(localized: "Devam et") }
        if let intro = plan.intro, intro.mode == .freeTrial {
            return String(localized: "\(intro.duration.durationText) ücretsiz dene")
        }
        switch plan.kind {
        case .yearly: return String(localized: "Yıllık planla devam et")
        case .monthly: return String(localized: "Aylık planla devam et")
        case .lifetime: return String(localized: "Ömür boyu satın al")
        case .other: return String(localized: "Devam et")
        }
    }

    /// Tanitim teklifi satiri. StoreKit teklif bildirmiyorsa nil: deneme yazisi uydurulmaz.
    static func introLine(for plan: PaywallPlan?) -> String? {
        guard let plan, let intro = plan.intro else { return nil }
        let regular = "\(plan.displayPrice) \(plan.period.suffix)"
        switch intro.mode {
        case .freeTrial:
            return String(localized: "\(intro.duration.durationText) ücretsiz, sonra \(regular)")
        case .payAsYouGo, .payUpFront:
            return String(localized: "İlk \(intro.duration.durationText): \(intro.displayPrice), sonra \(regular)")
        }
    }

    /// Plan kartindaki kisa alt satir.
    static func note(for plan: PaywallPlan) -> String? {
        switch plan.kind {
        case .yearly:
            guard let monthly = plan.monthlyEquivalentPrice else { return nil }
            return String(localized: "Aylık karşılığı \(monthly)")
        case .monthly:
            return String(localized: "Esnek, istediğin zaman iptal et")
        case .lifetime:
            return String(localized: "Tek ödeme, abonelik yok")
        case .other:
            return nil
        }
    }

    static func savingsBadge(_ percent: Int) -> String {
        String(localized: "\(Percent.text(Double(percent) / 100)) tasarruf")
    }

    /// CTA altindaki guven satiri.
    static func reassurance(for plan: PaywallPlan?) -> String {
        guard let plan, plan.period.isSubscription else {
            return String(localized: "Tek seferlik ödeme, yenilenmez.")
        }
        return String(localized: "İstediğin zaman App Store’dan iptal edebilirsin.")
    }
}

extension PlusPeriod {
    init(unit: Product.SubscriptionPeriod.Unit, value: Int) {
        switch unit {
        case .day: self = .day(value)
        case .week: self = .week(value)
        case .month: self = .month(value)
        case .year: self = .year(value)
        @unknown default: self = .oneTime
        }
    }

    /// StoreKit yapilandirma dosyasindaki "P1M", "P1Y", "P1W", "P3D" bicimi.
    init?(iso8601 text: String) {
        guard text.hasPrefix("P"), let unit = text.last, let value = Int(text.dropFirst().dropLast()), value > 0 else {
            return nil
        }
        switch unit {
        case "D": self = .day(value)
        case "W": self = .week(value)
        case "M": self = .month(value)
        case "Y": self = .year(value)
        default: return nil
        }
    }

    func multiplied(by count: Int) -> PlusPeriod {
        let count = max(count, 1)
        switch self {
        case .day(let n): return .day(n * count)
        case .week(let n): return .week(n * count)
        case .month(let n): return .month(n * count)
        case .year(let n): return .year(n * count)
        case .oneTime: return .oneTime
        }
    }

    /// "1 hafta", "3 days" gibi sure; telefonun diline gore.
    func localizedDuration(locale: Locale = .current) -> String {
        var components = DateComponents()
        switch self {
        case .day(let n): components.day = n
        case .week(let n): components.weekOfMonth = n
        case .month(let n): components.month = n
        case .year(let n): components.year = n
        case .oneTime: return ""
        }
        let formatter = DateComponentsFormatter()
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        formatter.calendar = calendar
        formatter.unitsStyle = .full
        formatter.allowedUnits = [.day, .weekOfMonth, .month, .year]
        return formatter.string(from: components) ?? ""
    }

    var durationText: String { localizedDuration() }
}

extension PaywallIntro {
    init(_ offer: Product.SubscriptionOffer) {
        switch offer.paymentMode {
        case .freeTrial: mode = .freeTrial
        case .payAsYouGo: mode = .payAsYouGo
        default: mode = .payUpFront
        }
        let period = PlusPeriod(unit: offer.period.unit, value: offer.period.value)
        // Pesin odemede donem sayisi zaten 1'dir; kullandikca ode'de toplam sure gosterilir.
        duration = period.multiplied(by: offer.periodCount)
        displayPrice = offer.displayPrice
    }
}

extension PaywallPlan {
    /// Gercek App Store urunu. Tanitim teklifi yalnizca kullanici uygunsa eklenir.
    init(product: Product) async {
        var intro: PaywallIntro?
        if let subscription = product.subscription,
           let offer = subscription.introductoryOffer,
           await subscription.isEligibleForIntroOffer {
            intro = PaywallIntro(offer)
        }
        self.init(
            id: product.id,
            price: product.price,
            displayPrice: product.displayPrice,
            period: PlusPeriod(product),
            formatStyle: product.priceFormatStyle,
            intro: intro
        )
    }
}

/// StoreKit yapilandirma dosyasindan (Products.storekit) plan listesi.
///
/// `simctl` ile acilan uygulamada StoreKit yapilandirmasi devrede degildir; ekran goruntusu ve
/// UI testleri bu yuzden fiyatlari ayni dosyadan okur. Yalnizca DEBUG derlemesinde kullanilir;
/// fiyatlar App Store Connect'teki liste fiyatlarinin aynisidir ve kodda sabit yazilmaz.
enum PaywallCatalog {
    private static let storefronts: [String: (currency: String, region: String)] = [
        "TUR": ("TRY", "TR"),
        "USA": ("USD", "US"),
        "GBR": ("GBP", "GB"),
        "DEU": ("EUR", "DE")
    ]

    static func bundled(languageCode: String = Locale.current.language.languageCode?.identifier ?? "tr") -> [PaywallPlan] {
        guard let url = Bundle.main.url(forResource: "Products", withExtension: "storekit"),
              let data = try? Data(contentsOf: url) else { return [] }
        return plans(storeKitJSON: data, languageCode: languageCode)
    }

    static func plans(storeKitJSON data: Data, languageCode: String) -> [PaywallPlan] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let settings = root["settings"] as? [String: Any]
        let storefront = settings?["_storefront"] as? String ?? "TUR"
        let money = storefronts[storefront] ?? ("TRY", "TR")
        let style = Decimal.FormatStyle.Currency(code: money.currency, locale: Locale(identifier: "\(languageCode)_\(money.region)"))
        let posix = Locale(identifier: "en_US_POSIX")

        var items = root["products"] as? [[String: Any]] ?? []
        for group in root["subscriptionGroups"] as? [[String: Any]] ?? [] {
            items += group["subscriptions"] as? [[String: Any]] ?? []
        }
        let plans: [PaywallPlan] = items.compactMap { item in
            guard let id = item["productID"] as? String,
                  [PaywallPlan.monthlyID, PaywallPlan.yearlyID, PaywallPlan.lifetimeID].contains(id),
                  let priceText = item["displayPrice"] as? String,
                  let price = Decimal(string: priceText, locale: posix) else { return nil }
            let period = (item["recurringSubscriptionPeriod"] as? String).flatMap(PlusPeriod.init(iso8601:)) ?? .oneTime
            var intro: PaywallIntro?
            if let offer = item["introductoryOffer"] as? [String: Any],
               let offerPeriod = (offer["subscriptionPeriod"] as? String).flatMap(PlusPeriod.init(iso8601:)) {
                let count = offer["numberOfPeriods"] as? Int ?? 1
                let offerPrice = (offer["displayPrice"] as? String).flatMap { Decimal(string: $0, locale: posix) } ?? 0
                switch offer["paymentMode"] as? String {
                case "free"?:
                    intro = PaywallIntro(mode: .freeTrial, duration: offerPeriod.multiplied(by: count), displayPrice: style.format(0))
                case "payAsYouGo"?:
                    intro = PaywallIntro(mode: .payAsYouGo, duration: offerPeriod.multiplied(by: count), displayPrice: style.format(offerPrice))
                case "payUpFront"?:
                    intro = PaywallIntro(mode: .payUpFront, duration: offerPeriod, displayPrice: style.format(offerPrice))
                default:
                    break
                }
            }
            return PaywallPlan(id: id, price: price, displayPrice: style.format(price), period: period, formatStyle: style, intro: intro)
        }
        return PaywallPlan.displayOrder(plans)
    }
}
