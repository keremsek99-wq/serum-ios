import XCTest

final class SerumUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Doz gununde cekirdege basili tutmak dozu kaydeder, ardindan gunluk soru cevaplanabilir.
    func testHoldToLogDoseThenAnswerQuestion() {
        let app = XCUIApplication()
        app.launchArguments = ["-seedState", "doseDay"]
        app.launch()

        let core = app.buttons["Dozu kaydet"]
        XCTAssertTrue(core.waitForExistence(timeout: 30), "Cekirdek doz gununde buton olarak gorunmeli")
        XCTAssertTrue(app.staticTexts["Bugün"].exists, "Sonraki doz 'Bugün' olmali")

        core.press(forDuration: 1.8)

        XCTAssertTrue(app.staticTexts["7 gün"].waitForExistence(timeout: 10), "Kayittan sonra sonraki doz 7 gun olmali")
        XCTAssertFalse(app.buttons["Dozu kaydet"].exists, "Kayittan sonra cekirdek buton olmamali")

        let questionButton = app.buttons["Bugünün sorusu"]
        XCTAssertTrue(questionButton.waitForExistence(timeout: 5))
        questionButton.tap()

        let answer = app.buttons["YOK"]
        XCTAssertTrue(answer.waitForExistence(timeout: 10), "Doz gunu bulanti sorusu sorulmali")
        answer.tap()

        XCTAssertTrue(app.staticTexts["Kaydedildi. Bugünlük bu kadar."].waitForExistence(timeout: 5))
    }

    /// Kisa dokunus dozu kaydetmemeli.
    func testShortTapDoesNotLog() {
        let app = XCUIApplication()
        app.launchArguments = ["-seedState", "doseDay"]
        app.launch()

        let core = app.buttons["Dozu kaydet"]
        XCTAssertTrue(core.waitForExistence(timeout: 30))
        core.press(forDuration: 0.2)
        sleep(2)
        XCTAssertTrue(app.buttons["Dozu kaydet"].exists, "Kisa dokunus kayit yapmamali")
        XCTAssertTrue(app.staticTexts["Bugün"].exists)
    }

    /// Stok kutusu maliyet ekranini acar; ornek kutunun tutari ve kalan flakon gorunur.
    func testStockTileOpensCostSheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-seedState", "midweek"]
        app.launch()

        let stock = app.buttons["Stok"]
        XCTAssertTrue(stock.waitForExistence(timeout: 30))
        stock.tap()

        XCTAssertTrue(app.staticTexts["16.031,91 TL"].firstMatch.waitForExistence(timeout: 10), "Toplam harcama gorunmeli")
        XCTAssertTrue(app.staticTexts["Son flakon. Yeni kutuyu bu hafta al."].exists, "4 flakondan 3'u kullanildi, 1 kalmali")
    }
}
