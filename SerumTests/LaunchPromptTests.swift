import XCTest
@testable import Serum

final class LaunchPromptTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }()

    private func day(_ d: Int, month: Int = 1, year: Int = 2027, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: d, hour: hour))!
    }

    private let releases = [
        WhatsNewRelease(major: 1, items: [WhatsNewItem(id: "a", symbol: "star", title: "A", detail: "a")]),
        WhatsNewRelease(major: 2, items: [WhatsNewItem(id: "b", symbol: "star", title: "B", detail: "b")])
    ]

    private func decide(_ state: inout LaunchPromptState, version: String = "1.0", hasMedication: Bool = true,
                        doses: Int = 0, earliest: Date? = nil, at now: Date) -> LaunchPrompt {
        LaunchPromptPolicy.decide(state: &state, version: version, hasMedication: hasMedication,
                                  doseCount: doses, earliestActivity: earliest, now: now,
                                  calendar: calendar, releases: releases)
    }

    // MARK: Yenilikler

    func testMajorParsing() {
        XCTAssertEqual(LaunchPromptPolicy.major(of: "1.0"), 1)
        XCTAssertEqual(LaunchPromptPolicy.major(of: "2.3.1"), 2)
        XCTAssertEqual(LaunchPromptPolicy.major(of: "0.1.0"), 0)
        XCTAssertEqual(LaunchPromptPolicy.major(of: ""), 0)
    }

    func testFirstInstallSkipsWhatsNewAndRemembersVersion() {
        var state = LaunchPromptState()
        XCTAssertEqual(decide(&state, hasMedication: false, at: day(1)), .none)
        XCTAssertEqual(state.lastSeenMajor, 1)
        // Kurulum bitti, ertesi gun ayni surum: Yenilikler gelmez.
        XCTAssertEqual(decide(&state, doses: 1, earliest: day(1), at: day(2)), .none)
    }

    func testWhatsNewOncePerMajorOnly() {
        var state = LaunchPromptState(lastSeenMajor: 1)
        XCTAssertEqual(decide(&state, version: "1.4", at: day(3)), .none, "Ara surumde Yenilikler yok")
        XCTAssertEqual(decide(&state, version: "2.0", at: day(4)), .whatsNew(releases[1]))
        XCTAssertEqual(state.lastSeenMajor, 2)
        XCTAssertEqual(decide(&state, version: "2.0", at: day(5)), .none, "Ayni ana surumde ikinci kez yok")
        XCTAssertEqual(decide(&state, version: "2.1", at: day(6)), .none)
    }

    func testUserFromBuildBeforeThisFeatureSeesWhatsNew() {
        // 0.x TestFlight yapisindan gelen kullanicinin kaydi var ama surum bilgisi yok.
        var state = LaunchPromptState()
        XCTAssertEqual(decide(&state, doses: 5, earliest: day(1, month: 12, year: 2026), at: day(2)), .whatsNew(releases[0]))
    }

    func testMajorWithoutCatalogEntryIsSilent() {
        var state = LaunchPromptState(lastSeenMajor: 2)
        XCTAssertEqual(decide(&state, version: "3.0", at: day(3)), .none)
        XCTAssertEqual(state.lastSeenMajor, 3)
    }

    func testShippedCatalogHasOneZeroHighlights() {
        let release = WhatsNewCatalog.release(forMajor: 1)
        XCTAssertEqual(release?.items.map(\.id), ["plus", "reminders", "backup", "widget"])
        XCTAssertTrue(release?.items.allSatisfy { !$0.title.isEmpty && !$0.detail.isEmpty } ?? false)
    }

    // MARK: Degerlendirme

    func testReviewNeedsThreeDosesAndTwoOpenDays() {
        var state = LaunchPromptState(lastSeenMajor: 1)
        XCTAssertEqual(decide(&state, doses: 5, earliest: day(1), at: day(1)), .none, "Ilk gun hic gelmez")
        XCTAssertEqual(decide(&state, doses: 2, earliest: day(1), at: day(2)), .none, "2 doz yetmez")
        XCTAssertEqual(decide(&state, doses: 3, earliest: day(1), at: day(2)), .review)
    }

    func testOpeningTwiceOnTheSameDayCountsOnce() {
        var state = LaunchPromptState(lastSeenMajor: 1)
        _ = decide(&state, doses: 3, earliest: day(1), at: day(10, hour: 8))
        XCTAssertEqual(decide(&state, doses: 3, earliest: day(1), at: day(10, hour: 21)), .none)
        XCTAssertEqual(state.openDays.count, 1)
    }

    func testNeverOnTheFirstDayEvenAfterWhatsNew() {
        let state = LaunchPromptState(lastSeenMajor: 0, openDays: ["2027-01-05"])
        XCTAssertFalse(LaunchPromptPolicy.reviewAllowed(state, earliestActivity: nil, now: day(5), calendar: calendar))
        XCTAssertTrue(LaunchPromptPolicy.reviewAllowed(state, earliestActivity: day(1), now: day(5), calendar: calendar),
                      "Doz kaydi daha eski gunlerdeyse ilk gun degildir")
    }

    func testCooldownIs120Days() {
        var state = LaunchPromptState(lastSeenMajor: 1, openDays: ["2027-01-01"])
        LaunchPromptPolicy.markReviewShown(&state, now: day(2))
        let after119 = calendar.date(byAdding: .day, value: 119, to: day(2))!
        let after120 = calendar.date(byAdding: .day, value: 120, to: day(2))!
        XCTAssertEqual(decide(&state, doses: 9, earliest: day(1), at: after119), .none)
        XCTAssertEqual(decide(&state, doses: 9, earliest: day(1), at: after120), .review)
    }

    func testNeverAgainAfterRating() {
        var state = LaunchPromptState(lastSeenMajor: 1, openDays: ["2027-01-01"])
        LaunchPromptPolicy.markRated(&state)
        XCTAssertEqual(decide(&state, doses: 9, earliest: day(1), at: day(2, year: 2029)), .none)
        XCTAssertFalse(LaunchPromptPolicy.reviewAllowed(state, earliestActivity: day(1), now: day(2, year: 2029), calendar: calendar))
    }

    func testWhatsNewThenReviewRespectsCooldown() {
        var state = LaunchPromptState(lastSeenMajor: 1, openDays: ["2027-01-01"])
        LaunchPromptPolicy.markReviewShown(&state, now: day(1))
        XCTAssertEqual(decide(&state, version: "2.0", doses: 9, earliest: day(1), at: day(20)), .whatsNew(releases[1]))
        XCTAssertFalse(LaunchPromptPolicy.reviewAllowed(state, earliestActivity: day(1), now: day(20), calendar: calendar),
                       "Bekleme suresindeyken Yenilikler'den sonra degerlendirme gelmez")
    }

    func testOpenDaysAreCapped() {
        var state = LaunchPromptState()
        for d in 1...20 { LaunchPromptPolicy.recordOpen(&state, now: day(d), calendar: calendar) }
        XCTAssertEqual(state.openDays.count, LaunchPromptPolicy.keptOpenDays)
        XCTAssertEqual(state.openDays.last, "2027-01-20")
    }

    func testStateRoundTripsThroughDefaults() {
        let defaults = UserDefaults(suiteName: "LaunchPromptTests")!
        defaults.removePersistentDomain(forName: "LaunchPromptTests")
        XCTAssertEqual(LaunchPromptStore.load(defaults), LaunchPromptState())
        LaunchPromptStore.update(defaults) { LaunchPromptPolicy.markRated(&$0); $0.lastSeenMajor = 1 }
        XCTAssertEqual(LaunchPromptStore.load(defaults), LaunchPromptState(lastSeenMajor: 1, reviewRated: true))
    }

    // MARK: Icerik ve baglantilar

    func testNoQuotesShippedMeansSectionHidden() {
        XCTAssertFalse(ReviewQuotes.visible([]))
        XCTAssertTrue(ReviewQuotes.visible([ReviewQuote(id: "1", text: "x", author: "y")]))
    }

    func testWriteReviewDeepLink() {
        XCTAssertEqual(ReviewLinks.writeReview.absoluteString, "https://apps.apple.com/app/id6840014077?action=write-review")
    }

    func testFeedbackUsesMailtoWhenAddressExistsOtherwiseSupportPage() {
        let mail = ReviewLinks.feedback(email: "help@example.com", version: "1.0", languageCode: "tr")
        XCTAssertEqual(mail.scheme, "mailto")
        XCTAssertTrue(mail.absoluteString.hasPrefix("mailto:help@example.com?subject="))
        XCTAssertEqual(ReviewLinks.feedback(email: nil, version: "1.0", languageCode: "tr").absoluteString,
                       "https://serum-app-murex.vercel.app/support.html")
        XCTAssertEqual(ReviewLinks.feedback(email: nil, version: "1.0", languageCode: "en").absoluteString,
                       "https://serum-app-murex.vercel.app/en/support.html")
    }
}
