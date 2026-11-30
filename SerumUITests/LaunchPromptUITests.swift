import XCTest

/// Yenilikler ve degerlendirme ekrani. "-promptPreview" kalici duruma dokunmadan ekrani acar.
final class LaunchPromptUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek"] + extra
        app.launch()
        return app
    }

    /// Yenilikler'den sonra degerlendirme gelir; "Puan ver"den sonra dugme "Yorum yaz" olur.
    func testWhatsNewThenReviewThenWriteReview() {
        let app = launch(["-promptPreview", "whatsNew"])

        XCTAssertTrue(app.staticTexts["YENİLİKLER"].waitForExistence(timeout: 30))
        let plusRow = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Serum+ geldi")).firstMatch
        XCTAssertTrue(plusRow.exists, "1.0 notlari Serum+ ile baslar")
        XCTAssertTrue(app.buttons["promptClose"].exists, "Kapat her zaman gorunur")
        app.buttons["whatsNewContinue"].tap()

        let primary = app.buttons["reviewPrimary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 10), "Yenilikler'den sonra degerlendirme ekrani gelmeli")
        XCTAssertEqual(primary.label, "Puan ver")
        XCTAssertTrue(app.buttons["reviewFeedback"].exists, "Geri bildirim secenegi puanla ayni anda gorunur")
        XCTAssertTrue(app.buttons["promptClose"].exists)
        XCTAssertFalse(app.staticTexts["KULLANICILAR NE DİYOR"].exists, "Gercek yorum yokken yorum bolumu gizli")

        primary.tap()
        let rated = NSPredicate(format: "label == %@", "Yorum yaz")
        expectation(for: rated, evaluatedWith: app.buttons["reviewPrimary"])
        waitForExpectations(timeout: 10)
    }

    /// Kapat dugmesi degerlendirme ekranini kapatir ve ana ekrana doner.
    func testReviewCloses() {
        let app = launch(["-promptPreview", "review"])
        let close = app.buttons["promptClose"]
        XCTAssertTrue(close.waitForExistence(timeout: 30))
        XCTAssertEqual(close.label, "Kapat")
        close.tap()
        XCTAssertFalse(app.buttons["reviewPrimary"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.tabBars.buttons["Bugün"].exists)
    }

    /// Onizleme istenmeden ekran goruntusu/test modunda hicbir ekran kendiliginden acilmaz.
    func testNoPromptWithoutPreview() {
        let app = launch([])
        XCTAssertTrue(app.tabBars.buttons["Bugün"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["reviewPrimary"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["whatsNewContinue"].exists)
    }
}
