import Foundation
import StoreKit

/// StoreKit 2. Debug anahtari yalnizca DEBUG derlemesinde veya -plusOverride YES ile acilir.
///
/// Hak durumu uygulama acilirken yuklenir ve `Transaction.updates` dinlenir: yenileme,
/// iade, aile onayi (Ask to Buy) veya baska cihazdaki satin alma uygulama acikken de islenir.
@MainActor
final class PlusEntitlement: ObservableObject {
    static let shared = PlusEntitlement()

    static let productIDs = ["serum.plus.monthly", "serum.plus.yearly", "serum.plus.lifetime"]
    static let debugKey = "serum.plus.debug"

    @Published private(set) var purchased = false
    @Published private(set) var products: [Product] = []
    @Published private(set) var isPurchasing = false
    /// Urun listesi en az bir kez istendi mi.
    @Published private(set) var didLoadProducts = false
    /// Paywall'da gosterilen planlar; fiyatlar StoreKit'ten gelir.
    @Published private(set) var plans: [PaywallPlan] = []
    /// Paywall plan alaninin durumu: yukleniyor, hazir veya yuklenemedi (tekrar dene).
    @Published private(set) var planLoad: PlanLoad = .idle

    enum PlanLoad: Equatable {
        case idle, loading, loaded, failed
    }
    @Published var lastMessage: String?

    private var updates: Task<Void, Never>?

    var isPremium: Bool {
        if UserDefaults.standard.bool(forKey: "plusOverride") { return true }
        #if DEBUG
        if UserDefaults.standard.bool(forKey: Self.debugKey) { return true }
        #endif
        return purchased
    }

    /// Uygulama acilisinda bir kez cagrilir. Tekrar cagrilirsa yalnizca hak durumunu tazeler.
    func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await result in Transaction.updates {
                    guard let self else { return }
                    if case .verified(let transaction) = result {
                        await transaction.finish()
                    }
                    await self.refreshEntitlement()
                }
            }
        }
        await refreshEntitlement()
    }

    func refresh() async {
        #if DEBUG
        // Yalnizca ekran goruntusu ve test: "-paywallState loading|failed" bu durumlari sabitler.
        switch UserDefaults.standard.string(forKey: "paywallState") {
        case "loading":
            planLoad = .loading
            return
        case "failed":
            planLoad = .failed
            return
        default:
            break
        }
        #endif
        if plans.isEmpty { planLoad = .loading }
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = Self.ordered(loaded, by: \.id)
            var built: [PaywallPlan] = []
            for product in products {
                built.append(await PaywallPlan(product: product))
            }
            if !built.isEmpty { plans = built }
        } catch {
            // Eldeki planlar kalir; hic yoksa "tekrar dene" gosterilir.
        }
        #if DEBUG
        if plans.isEmpty, Self.usesBundledCatalog {
            plans = PaywallCatalog.bundled()
        }
        #endif
        planLoad = plans.isEmpty ? .failed : .loaded
        didLoadProducts = true
        await refreshEntitlement()
    }

    #if DEBUG
    /// `simctl` ile acilan ekran goruntusu ve UI testlerinde StoreKit yapilandirmasi devrede degildir;
    /// fiyatlar Products.storekit dosyasindan okunur.
    private static var usesBundledCatalog: Bool {
        let defaults = UserDefaults.standard
        return defaults.string(forKey: "seedState") != nil || defaults.bool(forKey: "uiTesting") || defaults.bool(forKey: "paywallPreview")
    }
    #endif

    /// Paywall'daki secili plan. StoreKit urunu yoksa (yalnizca DEBUG onizleme) satin alma yapilmaz.
    func purchase(_ plan: PaywallPlan) async {
        if let product = products.first(where: { $0.id == plan.id }) {
            await purchase(product)
        } else {
            lastMessage = String(localized: "Satın alma şu an yapılamıyor. Biraz sonra tekrar dene.")
        }
    }

    func refreshEntitlement() async {
        purchased = await hasEntitlement()
    }

    func purchase(_ product: Product) async {
        guard !isPurchasing else { return }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlement()
                    lastMessage = purchased ? String(localized: "Serum+ açıldı.") : String(localized: "Satın alma doğrulanamadı.")
                } else {
                    lastMessage = String(localized: "Satın alma doğrulanamadı.")
                }
            case .userCancelled:
                lastMessage = nil
            case .pending:
                lastMessage = String(localized: "Satın alma beklemede.")
            @unknown default:
                lastMessage = nil
            }
        } catch {
            lastMessage = String(localized: "Satın alma tamamlanamadı.")
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            lastMessage = purchased ? String(localized: "Satın almalar geri yüklendi.") : String(localized: "Geri yüklenecek satın alma yok.")
        } catch {
            lastMessage = String(localized: "Geri yükleme başarısız.")
        }
    }

    private func hasEntitlement() async -> Bool {
        let now = Date.now
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               Self.grants(
                   productID: transaction.productID,
                   revocationDate: transaction.revocationDate,
                   expirationDate: transaction.expirationDate,
                   now: now
               ) {
                return true
            }
        }
        return false
    }

    /// Serum+ acan islem: bizim urunumuz, iade edilmemis, suresi dolmamis.
    nonisolated static func grants(productID: String, revocationDate: Date?, expirationDate: Date?, now: Date) -> Bool {
        guard productIDs.contains(productID), revocationDate == nil else { return false }
        if let expirationDate { return expirationDate > now }
        return true
    }

    /// App Store urunleri rastgele sirada doner; ekranda aylik, yillik, omur boyu sirasi korunur.
    nonisolated static func ordered<T>(_ items: [T], by id: KeyPath<T, String>) -> [T] {
        items.sorted {
            (productIDs.firstIndex(of: $0[keyPath: id]) ?? .max) < (productIDs.firstIndex(of: $1[keyPath: id]) ?? .max)
        }
    }
}

/// Paywall'da fiyatin yaninda gosterilen sure ("/ ay", "/ yıl", "tek seferlik").
enum PlusPeriod: Equatable {
    case month(Int)
    case year(Int)
    case week(Int)
    case day(Int)
    case oneTime

    init(_ product: Product) {
        guard let period = product.subscription?.subscriptionPeriod else {
            self = .oneTime
            return
        }
        switch period.unit {
        case .day: self = .day(period.value)
        case .week: self = .week(period.value)
        case .month: self = .month(period.value)
        case .year: self = .year(period.value)
        @unknown default: self = .oneTime
        }
    }

    var suffix: String {
        switch self {
        case .month(1): return String(localized: "/ ay")
        case .year(1): return String(localized: "/ yıl")
        case .week(1): return String(localized: "/ hafta")
        case .day(1): return String(localized: "/ gün")
        case .month(let n): return String(localized: "/ \(n) ay")
        case .year(let n): return String(localized: "/ \(n) yıl")
        case .week(let n): return String(localized: "/ \(n) hafta")
        case .day(let n): return String(localized: "/ \(n) gün")
        case .oneTime: return String(localized: "tek seferlik")
        }
    }

    var isSubscription: Bool { self != .oneTime }
}

/// Gizlilik politikasi ve kosullar: telefonun diline gore Turkce veya Ingilizce sayfa.
enum LegalLinks {
    static let site = "https://serum-app-murex.vercel.app"
    /// Apple'in standart kullanim sozlesmesi (EULA).
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    static func privacy(languageCode: String? = Locale.current.language.languageCode?.identifier) -> URL {
        let path = languageCode == "tr" ? "/privacy.html" : "/en/privacy.html"
        return URL(string: site + path)!
    }
}
