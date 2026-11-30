import XCTest
@testable import Serum

final class PaywallTests: XCTestCase {
    private let tr = Decimal.FormatStyle.Currency(code: "TRY", locale: Locale(identifier: "tr_TR"))

    private func plan(_ id: String, _ price: Decimal, _ period: PlusPeriod, intro: PaywallIntro? = nil) -> PaywallPlan {
        PaywallPlan(id: id, price: price, displayPrice: tr.format(price), period: period, formatStyle: tr, intro: intro)
    }

    private var catalog: [PaywallPlan] {
        [
            plan(PaywallPlan.lifetimeID, Decimal(string: "1299.99")!, .oneTime),
            plan(PaywallPlan.monthlyID, Decimal(string: "89.99")!, .month(1)),
            plan(PaywallPlan.yearlyID, Decimal(string: "599.99")!, .year(1))
        ]
    }

    func testSavingsComputedFromPricesAndRoundedDown() {
        // 12 x 89,99 = 1079,88; 599,99 bunun %44,4'u kadar ucuz. Abartmamak icin asagi yuvarlanir.
        XCTAssertEqual(PaywallPlan.yearlySavingsPercent(in: catalog), 44)
        XCTAssertEqual(PaywallPlan.savingsPercent(monthly: 10, yearly: 60), 50)
    }

    func testNoSavingsWhenYearlyIsNotCheaperOrMonthlyMissing() {
        XCTAssertNil(PaywallPlan.savingsPercent(monthly: 10, yearly: 120))
        XCTAssertNil(PaywallPlan.savingsPercent(monthly: 10, yearly: 130))
        XCTAssertNil(PaywallPlan.savingsPercent(monthly: 0, yearly: 10))
        XCTAssertNil(PaywallPlan.yearlySavingsPercent(in: catalog.filter { $0.kind != .monthly }))
    }

    func testMonthlyEquivalentOnlyForYearly() {
        let plans = catalog
        let yearly = plans.first { $0.kind == .yearly }!
        XCTAssertEqual(yearly.monthlyEquivalentPrice, tr.format(Decimal(string: "599.99")! / 12))
        XCTAssertTrue(yearly.monthlyEquivalentPrice?.contains("50") ?? false)
        XCTAssertNil(plans.first { $0.kind == .monthly }!.monthlyEquivalentPrice)
        XCTAssertNil(plans.first { $0.kind == .lifetime }!.monthlyEquivalentPrice)
    }

    func testDisplayOrderPutsYearlyFirst() {
        XCTAssertEqual(PaywallPlan.displayOrder(catalog).map(\.id), [PaywallPlan.yearlyID, PaywallPlan.monthlyID, PaywallPlan.lifetimeID])
        XCTAssertEqual(PaywallPlan.defaultSelectionID, PaywallPlan.yearlyID)
    }

    func testCTAFollowsSelectedPlan() {
        let plans = catalog
        let titles = Set(plans.map { PaywallCopy.cta(for: $0) })
        XCTAssertEqual(titles.count, 3, "Her plan kendi dugme metnini gosterir")
        XCTAssertNotEqual(PaywallCopy.cta(for: nil), "")
    }

    func testIntroLineOnlyWhenStoreKitReportsOffer() {
        for item in catalog {
            XCTAssertNil(PaywallCopy.introLine(for: item), "Teklif yokken deneme yazisi uydurulmaz")
        }
        let trial = PaywallIntro(mode: .freeTrial, duration: .week(1), displayPrice: tr.format(0))
        let yearly = plan(PaywallPlan.yearlyID, Decimal(string: "599.99")!, .year(1), intro: trial)
        let line = PaywallCopy.introLine(for: yearly)
        XCTAssertNotNil(line)
        XCTAssertTrue(line!.contains(yearly.displayPrice))
        XCTAssertNotEqual(PaywallCopy.cta(for: yearly), PaywallCopy.cta(for: plan(PaywallPlan.yearlyID, 1, .year(1))))
    }

    func testISOPeriods() {
        XCTAssertEqual(PlusPeriod(iso8601: "P1M"), .month(1))
        XCTAssertEqual(PlusPeriod(iso8601: "P1Y"), .year(1))
        XCTAssertEqual(PlusPeriod(iso8601: "P1W"), .week(1))
        XCTAssertEqual(PlusPeriod(iso8601: "P3D"), .day(3))
        XCTAssertNil(PlusPeriod(iso8601: "1M"))
        XCTAssertNil(PlusPeriod(iso8601: "PXM"))
        XCTAssertEqual(PlusPeriod.week(1).multiplied(by: 2), .week(2))
        XCTAssertFalse(PlusPeriod.week(1).localizedDuration(locale: Locale(identifier: "en_US")).isEmpty)
    }

    /// Ekran goruntuleri fiyatlari paket icindeki Products.storekit'ten okur; ucu de gelmeli.
    func testBundledStoreKitCatalog() {
        let plans = PaywallCatalog.bundled(languageCode: "tr")
        XCTAssertEqual(plans.map(\.id), [PaywallPlan.yearlyID, PaywallPlan.monthlyID, PaywallPlan.lifetimeID])
        XCTAssertEqual(plans.first { $0.kind == .yearly }?.period, .year(1))
        XCTAssertEqual(plans.first { $0.kind == .lifetime }?.period, .oneTime)
        XCTAssertTrue(plans.allSatisfy { $0.price > 0 && $0.intro == nil })
        XCTAssertNotNil(PaywallPlan.yearlySavingsPercent(in: plans))
    }

    func testStoreKitJSONIntroOfferParsed() throws {
        let json = """
        {"settings":{"_storefront":"USA"},"products":[],
         "subscriptionGroups":[{"subscriptions":[
           {"productID":"serum.plus.yearly","displayPrice":"39.99","recurringSubscriptionPeriod":"P1Y",
            "introductoryOffer":{"paymentMode":"free","subscriptionPeriod":"P1W"}},
           {"productID":"other.app.product","displayPrice":"1.00","recurringSubscriptionPeriod":"P1M"}
         ]}]}
        """
        let plans = PaywallCatalog.plans(storeKitJSON: Data(json.utf8), languageCode: "en")
        XCTAssertEqual(plans.map(\.id), [PaywallPlan.yearlyID])
        XCTAssertEqual(plans.first?.intro?.mode, .freeTrial)
        XCTAssertEqual(plans.first?.intro?.duration, .week(1))
        XCTAssertTrue(plans.first?.displayPrice.contains("39.99") ?? false)
    }
}
