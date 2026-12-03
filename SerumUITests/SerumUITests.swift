import XCTest

final class SerumUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Doz gununde cekirdege basili tutmak dozu kaydeder, ardindan gunluk soru cevaplanabilir.
    func testHoldToLogDoseThenAnswerQuestion() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "doseDay"]
        app.launch()

        let core = app.buttons["Dozu kaydet"]
        XCTAssertTrue(core.waitForExistence(timeout: 30), "Cekirdek doz gununde buton olarak gorunmeli")
        XCTAssertTrue(app.staticTexts["Doz günü."].exists, "Baslik doz gununu soylemeli")

        core.press(forDuration: 1.8)

        XCTAssertTrue(app.staticTexts["7 gün kaldı."].waitForExistence(timeout: 10), "Kayittan sonra sonraki doz 7 gun olmali")
        XCTAssertFalse(app.buttons["Dozu kaydet"].exists, "Kayittan sonra cekirdek buton olmamali")

        // Gunun sorusu ana ekranda, sayfa acmadan cevaplanir.
        let answer = app.buttons["YOK"]
        XCTAssertTrue(answer.waitForExistence(timeout: 10), "Doz gunu bulanti sorusu sorulmali")
        answer.tap()

        XCTAssertTrue(app.staticTexts["Kaydedildi. Bugünlük bu kadar."].waitForExistence(timeout: 5))
    }

    /// Kisa dokunus dozu kaydetmemeli.
    func testShortTapDoesNotLog() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "doseDay"]
        app.launch()

        let core = app.buttons["Dozu kaydet"]
        XCTAssertTrue(core.waitForExistence(timeout: 30))
        core.press(forDuration: 0.2)
        sleep(2)
        XCTAssertTrue(app.buttons["Dozu kaydet"].exists, "Kisa dokunus kayit yapmamali")
        XCTAssertTrue(app.staticTexts["Doz günü."].exists)
    }

    /// Stok kutusu maliyet ekranini acar; ornek kutunun tutari ve kalan flakon gorunur.
    func testStockTileOpensCostSheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek"]
        app.launch()

        let stock = app.buttons["Stok"]
        XCTAssertTrue(stock.waitForExistence(timeout: 30))
        stock.tap()

        XCTAssertTrue(app.staticTexts["16.031,91 TL"].firstMatch.waitForExistence(timeout: 10), "Toplam harcama gorunmeli")
        XCTAssertTrue(app.staticTexts["Son kalem. Yeni kutuyu bu hafta al."].exists, "4 kalemden 3 doz dusuldu, 1 kalem kalmali")
    }

    /// Doktor dosyasi iki doz basamagini ve toplam kilo degisimini dogru hesaplar.
    func testDossierShowsDoseStepsAndTotals() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "dossier", "-openSheet", "dossier"]
        app.launch()

        XCTAssertTrue(app.staticTexts["TEDAVİ ÖZETİ"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["2,5 mg"].exists, "Ilk doz basamagi gorunmeli")
        XCTAssertTrue(app.staticTexts["4 doz"].exists)
        XCTAssertTrue(app.staticTexts["7 doz"].exists)
        XCTAssertTrue(app.staticTexts["\u{2212}2,9 kg"].exists, "2,5 mg basamaginda 97,7 -> 94,8")
        XCTAssertTrue(app.staticTexts["\u{2212}4,5 kg"].exists, "5 mg basamaginda 94,8 -> 90,3")
        XCTAssertTrue(app.staticTexts["\u{2212}7,4 kg"].exists, "Toplam 97,7 -> 90,3")
    }

    /// Gercek kalici depo: kurulum, doz kaydi ve kutu girisi uygulama kapatilip acilinca korunur.
    func testDataPersistsAcrossRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-resetStore", "YES", "-uiTesting", "YES"]
        app.launch()

        let begin = app.buttons["İlacını seç"]
        XCTAssertTrue(begin.waitForExistence(timeout: 30), "Bos depoda karsilama ekrani acilmali")
        begin.tap()
        let preset = app.buttons["MOUNJARO"]
        XCTAssertTrue(preset.waitForExistence(timeout: 10), "En cok kullanilan ilaclar tek dokunusla secilmeli")
        preset.tap()
        app.buttons["Devam"].tap()

        let doseField = app.textFields["doseField"]
        XCTAssertTrue(doseField.waitForExistence(timeout: 10))
        doseField.tap()
        doseField.typeText("5 mg\n")
        app.buttons["Devam"].tap()
        app.buttons["Çekirdeği başlat"].tap()

        let core = app.buttons["Dozu kaydet"]
        XCTAssertTrue(core.waitForExistence(timeout: 15), "Kurulumdan sonra ilk gun doz gunu olmali")
        core.press(forDuration: 1.8)
        XCTAssertTrue(app.staticTexts["7 gün kaldı."].waitForExistence(timeout: 10))

        app.buttons["Stok"].tap()
        let priceField = app.textFields["priceField"]
        XCTAssertTrue(priceField.waitForExistence(timeout: 10))
        priceField.tap()
        priceField.typeText("16031,91")
        app.buttons["Kutuyu kaydet"].tap()
        XCTAssertTrue(app.staticTexts["16.031,91 TL"].firstMatch.waitForExistence(timeout: 10), "Girilen tutar Turkce bicimde gorunmeli")

        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-uiTesting", "YES"]
        app.launch()

        XCTAssertTrue(app.staticTexts["7 gün kaldı."].waitForExistence(timeout: 30), "Doz kaydi yeniden acilista korunmali")
        XCTAssertFalse(app.buttons["İlacını seç"].exists, "Kurulum ekrani tekrar gelmemeli")
        XCTAssertEqual(app.buttons["Stok"].value as? String, "3 doz", "Bir kalemde 4 doz, ayni gun kaydedilen doz dusmeli")
        app.buttons["Stok"].tap()
        XCTAssertTrue(app.staticTexts["16.031,91 TL"].firstMatch.waitForExistence(timeout: 10), "Kutu kaydi yeniden acilista korunmali")
    }

    /// Sabit kilo Plato evresini tetikler; kullanici Denge evresini acinca ana ekran Denge'ye gecer.
    func testPlateauPhaseAndMaintenanceToggle() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "plateau"]
        app.launch()

        let phaseButton = app.buttons["Evre"]
        XCTAssertTrue(phaseButton.waitForExistence(timeout: 30))
        XCTAssertTrue((phaseButton.value as? String ?? "").contains("PLATO"), "8 doz ve sabit kilo Plato olmali")
        phaseButton.tap()

        let toggle = app.switches["Denge evresi"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        app.buttons["Kapat"].tap()

        let updated = NSPredicate(format: "value CONTAINS %@", "DENGE")
        expectation(for: updated, evaluatedWith: phaseButton)
        waitForExpectations(timeout: 10)
    }

    /// Doz degistirilince sonraki kayit yeni dozla tutulur ve doktor dosyasinda ayri basamak olur.
    func testDoseChangeCreatesNewDossierStep() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "doseDay"]
        app.launch()

        let phaseButton = app.buttons["Evre"]
        XCTAssertTrue(phaseButton.waitForExistence(timeout: 30))
        phaseButton.tap()

        let field = app.textFields["newDoseField"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("7,5 mg\n")
        app.buttons["Dozu güncelle"].tap()
        XCTAssertTrue(app.staticTexts["Şu anki doz: 7,5 mg"].waitForExistence(timeout: 5))
        app.buttons["Kapat"].tap()

        let core = app.buttons["Dozu kaydet"]
        XCTAssertTrue(core.waitForExistence(timeout: 10))
        core.press(forDuration: 1.8)
        XCTAssertTrue(app.staticTexts["7 gün kaldı."].waitForExistence(timeout: 10))

        app.buttons["Yolculuk"].tap()
        let dossier = app.buttons["Doktor dosyası"]
        XCTAssertTrue(dossier.waitForExistence(timeout: 10))
        dossier.tap()
        XCTAssertTrue(app.staticTexts["TEDAVİ ÖZETİ"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["5 mg"].exists, "Eski doz basamagi korunmali")
        XCTAssertTrue(app.staticTexts["7,5 mg"].exists, "Yeni doz ayri basamak olmali")
        XCTAssertTrue(app.staticTexts["3 doz"].exists)
        XCTAssertTrue(app.staticTexts["1 doz"].exists)
    }

    /// "Dun yaptim" dozu dunun tarihiyle kaydeder; sonraki doza 6 gun kalir.
    func testBackdatedDoseCountsFromYesterday() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "doseDay"]
        app.launch()

        let yesterday = app.buttons["Dün yaptım"]
        XCTAssertTrue(yesterday.waitForExistence(timeout: 30))
        yesterday.tap()
        let confirm = app.buttons["Dünkü dozu kaydet"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Dunku doz tek dokunusla degil, onayla kaydedilmeli")
        confirm.tap()
        XCTAssertTrue(app.staticTexts["6 gün kaldı."].waitForExistence(timeout: 10), "Dun yapilan dozdan sonra 6 gun kalmali")
    }

    /// Bugun degisen doz, "Dun yaptim" kaydina yazilmaz; dun eski dozla kalir.
    func testYesterdayDoseKeepsPreviousStrength() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "doseDay"]
        app.launch()

        let phaseButton = app.buttons["Evre"]
        XCTAssertTrue(phaseButton.waitForExistence(timeout: 30))
        phaseButton.tap()
        let field = app.textFields["newDoseField"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("7,5 mg\n")
        app.buttons["Dozu güncelle"].tap()
        XCTAssertTrue(app.staticTexts["Şu anki doz: 7,5 mg"].waitForExistence(timeout: 5))
        app.buttons["Kapat"].tap()

        app.buttons["Dün yaptım"].tap()
        let prompt = app.staticTexts["Dünkü doz 5 mg olarak kaydedilsin mi?"]
        XCTAssertTrue(prompt.waitForExistence(timeout: 5), "Onay, bugunku degil dunku dozu soylemeli")
        app.buttons["Dünkü dozu kaydet"].tap()
        XCTAssertTrue(app.staticTexts["6 gün kaldı."].waitForExistence(timeout: 10))

        app.buttons["Yolculuk"].tap()
        XCTAssertTrue(app.buttons["Doktor dosyası"].waitForExistence(timeout: 10))
        app.buttons["Doktor dosyası"].tap()
        XCTAssertTrue(app.staticTexts["TEDAVİ ÖZETİ"].waitForExistence(timeout: 10))
        // Bolum karti guncel dozu ("7,5 mg") arkada gostermeye devam eder. Dosyada
        // ayri bir 7,5 mg basamagi olsaydi "3 doz" ve "1 doz" gorunur, "4 doz" yalnizca toplamda kalirdi.
        let fourDoseRows = app.staticTexts.matching(NSPredicate(format: "label == %@", "4 doz"))
        XCTAssertEqual(fourDoseRows.count, 2, "5 mg basamagi ve toplam, ikisi de 4 doz olmali")
        XCTAssertFalse(app.staticTexts["3 doz"].exists)
        XCTAssertFalse(app.staticTexts["1 doz"].exists)
    }

    /// Yanlislikla kaydedilen doz "Geri al" ile silinir; ekran doz gunune doner.
    func testUndoLastDose() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "doseDay"]
        app.launch()

        let core = app.buttons["Dozu kaydet"]
        XCTAssertTrue(core.waitForExistence(timeout: 30))
        core.press(forDuration: 1.8)
        XCTAssertTrue(app.staticTexts["7 gün kaldı."].waitForExistence(timeout: 10))

        let undo = app.buttons["Geri al"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        undo.tap()
        XCTAssertTrue(app.buttons["Dozu kaydet"].waitForExistence(timeout: 10), "Geri alinca ekran doz gunune donmeli")
        XCTAssertTrue(app.staticTexts["Doz günü."].exists)
    }

    /// Kayitlar ekraninda tek kayit silinir; "Tum veriyi sil" kuruluma dondurur.
    func testDeleteRecordAndEraseAll() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek"]
        app.launch()

        app.buttons["Yolculuk"].tap()
        let records = app.buttons["Kayıtlar"]
        XCTAssertTrue(records.waitForExistence(timeout: 10))
        records.tap()

        XCTAssertTrue(app.staticTexts["DOZLAR · 3"].waitForExistence(timeout: 10))
        app.buttons["delete-dose-0"].tap()
        let confirm = app.buttons["Kaydı sil"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.staticTexts["DOZLAR · 2"].waitForExistence(timeout: 10), "Silinen doz listeden dusmeli")

        app.buttons["Tüm veriyi sil"].tap()
        let eraseConfirm = app.buttons["Her şeyi sil"]
        XCTAssertTrue(eraseConfirm.waitForExistence(timeout: 5))
        eraseConfirm.tap()
        XCTAssertTrue(app.buttons["İlacını seç"].waitForExistence(timeout: 15), "Tum veri silinince kurulum ekrani gelmeli")
    }

    /// Uc yer, tek arti: Bugun, ortada Ekle, Yolculuk. Ayarlar Bugun'deki profil sayfasinda.
    func testThreePlacesAndAddSheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek"]
        app.launch()

        let add = app.buttons["addMenu"]
        XCTAssertTrue(add.waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["Yolculuk"].exists)
        XCTAssertFalse(app.tabBars.firstMatch.exists, "Eski dort sekmeli cubuk kalkmali")

        add.tap()
        XCTAssertTrue(app.buttons["Kilo ekle"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Yan etki"].exists)
        XCTAssertTrue(app.buttons["Geçmiş doz"].exists)
        XCTAssertTrue(app.buttons["Yeni kutu"].exists)
        app.buttons["Geçmiş doz"].tap()
        XCTAssertTrue(app.buttons["savePastDose"].waitForExistence(timeout: 10), "Secilen kayit sayfasi Ekle kapaninca acilmali")
        app.buttons["Vazgeç"].tap()

        let journey = app.buttons["Yolculuk"]
        XCTAssertTrue(journey.waitForExistence(timeout: 10))
        journey.tap()
        let card = app.buttons["Kartı paylaş"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(app.staticTexts["3 DOZ KAYDEDİLDİ"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["shareChapter"].exists || app.links["shareChapter"].exists, "Kart paylasilabilmeli")
        app.buttons["Kapat"].tap()

        let today = app.buttons["Bugün"]
        XCTAssertTrue(today.waitForExistence(timeout: 10))
        today.tap()
        let settings = app.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.buttons["İlacı değiştir"].waitForExistence(timeout: 10), "Ilac degistirme profilde")
        XCTAssertTrue(app.buttons["profileClose"].exists)
    }

    /// Hafta arasinda ana ekran seviye egrisini ve tibbi olcum olmadigi notunu gosterir.
    func testRestDayShowsLevelCurve() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek"]
        app.launch()

        XCTAssertTrue(app.staticTexts["4 gün kaldı."].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["levelDisclaimer"].exists, "Egrinin yaninda tahmin notu durmali")
        XCTAssertFalse(app.buttons["Dozu kaydet"].exists, "Hafta arasinda doz kaydi dugmesi olmamali")
    }

    /// App Store 3.1.2: paywall'da yenileme bilgisi, kullanim kosullari ve gizlilik politikasi baglantisi var.
    func testPaywallShowsSubscriptionDisclosureAndLegalLinks() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek", "-openSheet", "paywall"]
        app.launch()

        XCTAssertTrue(app.staticTexts["paywallHeadline"].waitForExistence(timeout: 30))
        let disclosure = app.staticTexts["plusDisclosure"]
        XCTAssertTrue(disclosure.waitForExistence(timeout: 10), "Otomatik yenileme bilgisi gorunmeli")
        XCTAssertTrue(disclosure.label.contains("24 saat"))
        XCTAssertTrue(app.links["Kullanım koşulları"].exists || app.buttons["Kullanım koşulları"].exists)
        XCTAssertTrue(app.links["Gizlilik politikası"].exists || app.buttons["Gizlilik politikası"].exists)
        XCTAssertTrue(app.buttons["Satın almaları geri yükle"].exists)
        XCTAssertTrue(app.buttons["paywallClose"].exists, "Kapat dugmesi her zaman gorunur")
    }

    /// Paywall: yillik plan secili gelir, ana dugme secilen plana gore degisir, kapat calisir.
    func testPaywallPlanSelectionDrivesCTA() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek", "-openSheet", "paywall"]
        app.launch()

        let yearly = app.buttons["plan.serum.plus.yearly"]
        XCTAssertTrue(yearly.waitForExistence(timeout: 30), "Planlar yuklenmeli")
        XCTAssertTrue(yearly.isSelected, "Yillik plan secili gelmeli")
        XCTAssertTrue(app.buttons["plan.serum.plus.monthly"].exists)
        XCTAssertTrue(app.buttons["plan.serum.plus.lifetime"].exists)

        let cta = app.buttons["plusCTA"]
        // StoreKit yillik plan icin deneme teklifi bildirirse (App Store Connect'te 1 hafta deneme var)
        // dugme denemeyi soyler; bildirmezse plan adini.
        XCTAssertTrue(["Yıllık planla devam et", "1 hafta ücretsiz dene"].contains(cta.label), "Yillik CTA: \(cta.label)")
        selectPlan(app.buttons["plan.serum.plus.monthly"], in: app)
        XCTAssertTrue(waitForLabel(cta, "Aylık planla devam et"), "CTA aylik plani gostermeli, \(cta.label)")
        selectPlan(app.buttons["plan.serum.plus.lifetime"], in: app)
        XCTAssertTrue(waitForLabel(cta, "Ömür boyu satın al"), "CTA omur boyu plani gostermeli, \(cta.label)")
        XCTAssertFalse(app.staticTexts["introLine"].exists, "StoreKit teklif bildirmiyorsa deneme yazisi yok")

        app.buttons["paywallClose"].tap()
        XCTAssertFalse(app.staticTexts["paywallHeadline"].waitForExistence(timeout: 3), "Kapat paywall'u kapatir")
    }

    /// Plan karti alttaki sabit dugme cubugunun altinda kalmasin diye once kaydirilir.
    private func selectPlan(_ plan: XCUIElement, in app: XCUIApplication) {
        let cta = app.buttons["plusCTA"]
        for _ in 0..<4 where plan.frame.maxY > cta.frame.minY - 24 {
            app.swipeUp()
        }
        plan.tap()
    }

    private func waitForLabel(_ element: XCUIElement, _ label: String, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "label == %@", label)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout) == .completed
    }

    /// Fiyatlar yuklenemezse "tekrar dene" gosterilir; ham hata metni yok.
    func testPaywallFailedStateOffersRetry() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek", "-openSheet", "paywall", "-paywallState", "failed"]
        app.launch()

        XCTAssertTrue(app.buttons["plansRetry"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["Satın almaları geri yükle"].exists)
    }

    /// Depo acilamazsa uygulama cokmez, kurtarma ekrani gosterir.
    func testRecoveryScreenInsteadOfCrash() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-simulateStoreFailure", "YES"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Veri deposu açılamadı"].waitForExistence(timeout: 30))
        let reset = app.buttons["Depoyu sıfırla"]
        XCTAssertTrue(reset.exists)
        reset.tap()
        let confirm = app.buttons["Sıfırla ve baştan başla"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.buttons["İlacını seç"].waitForExistence(timeout: 15), "Sifirlamadan sonra kurulum ekrani gelmeli")
    }

    /// Ayni gun iki kez kilo girilirse tek tarti tutulur; ikincisi birincinin yerini alir.
    func testSameDayWeightReplacesPrevious() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-seedState", "midweek"]
        app.launch()

        for value in ["90,0", "89,5"] {
            // Kilo, yan etki ve su ana ekranda tek "Ekle" dugmesinin arkasinda.
            let menu = app.buttons["addMenu"]
            XCTAssertTrue(menu.waitForExistence(timeout: 10))
            menu.tap()
            let add = app.buttons["Kilo ekle"]
            XCTAssertTrue(add.waitForExistence(timeout: 10))
            add.tap()
            let field = app.textFields["weightField"]
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.tap()
            field.typeText(value)
            app.buttons["Kaydet"].tap()
            let close = app.buttons["questionClose"]
            XCTAssertTrue(close.waitForExistence(timeout: 10), "Kilo kaydedilmeli")
            close.tap()
        }

        app.buttons["Yolculuk"].tap()
        let records = app.buttons["Kayıtlar"]
        XCTAssertTrue(records.waitForExistence(timeout: 10))
        records.tap()
        XCTAssertTrue(app.staticTexts["TARTILAR · 4"].waitForExistence(timeout: 10), "3 ornek tarti + bugun icin tek tarti olmali")
        XCTAssertTrue(app.staticTexts["89,5 kg"].exists, "Bugunun tartisi son girilen deger olmali")
        XCTAssertFalse(app.staticTexts["90,0 kg"].exists, "Ilk girilen deger yerini birakmali")
    }

    /// En buyuk erisilebilirlik yazi boyutunda (AX5, EN) ana ekran, kayitlar ve maliyet:
    /// Xcode erisilebilirlik denetimi. Kirpilan metin ve eksik etiket testi bozar; digerleri kayda gecer.
    func testLargestTextSizeAccessibilityAudit() throws {
        var report: [String] = []
        // GECICI TANI: hangi bolum gizlenince "Text clipped" kayboluyor?
        for probe in ["-", "h", "l", "e", "c", "w", "q", "s", "t", "hlecwqs"] {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-seedState", "midweek", "-homeProbe", probe,
                                   "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
            app.launch()
            sleep(2)
            var clipped = 0
            try app.performAccessibilityAudit(for: [.textClipped]) { issue in
                clipped += 1
                return true
            }
            print("PROBE \(probe) clipped=\(clipped)")
            app.terminate()
        }
        for (seed, sheet) in [("midweek", ""), ("dossier", "records"), ("midweek", "cost")] {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-seedState", seed,
                                   "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
            if !sheet.isEmpty { app.launchArguments += ["-openSheet", sheet] }
            app.launch()
            sleep(2)
            try app.performAccessibilityAudit(for: [.dynamicType, .textClipped, .contrast, .sufficientElementDescription, .hitRegion]) { issue in
                let where_ = issue.element.map { "\($0.elementType.rawValue) id=\($0.identifier) frame=\($0.frame)" } ?? "-"
                let line = "\(seed)/\(sheet) · \(issue.auditType.rawValue) · \(issue.compactDescription) · \(issue.element?.label ?? "-") · \(issue.detailedDescription) · \(where_)"
                report.append(line)
                print("AUDIT", line)
                // Kirpilan metin ve tanimsiz oge gercek hatadir; testi bozar.
                return !(issue.auditType == .textClipped || issue.auditType == .sufficientElementDescription)
            }
            app.terminate()
        }
        let attachment = XCTAttachment(string: report.joined(separator: "\n"))
        attachment.name = "a11y-audit-AX5"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
