import Foundation
import StoreKit

/// StoreKit 2. Debug anahtari yalnizca DEBUG derlemesinde veya -plusOverride YES ile acilir.
@MainActor
final class PlusEntitlement: ObservableObject {
    static let shared = PlusEntitlement()

    static let productIDs = ["serum.plus.monthly", "serum.plus.yearly", "serum.plus.lifetime"]
    static let debugKey = "serum.plus.debug"

    @Published private(set) var purchased = false
    @Published private(set) var products: [Product] = []
    @Published var lastMessage: String?

    var isPremium: Bool {
        if UserDefaults.standard.bool(forKey: "plusOverride") { return true }
        #if DEBUG
        if UserDefaults.standard.bool(forKey: Self.debugKey) { return true }
        #endif
        return purchased
    }

    func refresh() async {
        products = (try? await Product.products(for: Self.productIDs)) ?? []
        purchased = await hasEntitlement()
    }

    func purchase(_ product: Product) async {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    purchased = true
                    lastMessage = String(localized: "Serum+ açıldı.")
                    await transaction.finish()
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
            purchased = await hasEntitlement()
            lastMessage = purchased ? String(localized: "Satın almalar geri yüklendi.") : String(localized: "Geri yüklenecek satın alma yok.")
        } catch {
            lastMessage = String(localized: "Geri yükleme başarısız.")
        }
    }

    private func hasEntitlement() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, Self.productIDs.contains(transaction.productID) {
                return true
            }
        }
        return false
    }
}
