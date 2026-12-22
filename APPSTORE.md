# Serum — App Store metadata

Draft for the version page and the in-app purchases. **Nothing in the version-page part has been entered in App Store Connect yet.** The in-app purchase names and descriptions below are the values that are live in App Store Connect (set through the API on 2026-11-29, status READY_TO_SUBMIT, not submitted).

The marketing, privacy, support, and terms pages are live on the Vercel production site (project `serum-app`, static HTML from `/docs`). The repository is public and GitHub Pages is also on; use the Vercel URLs in App Store Connect.

| Use | URL |
| --- | --- |
| Marketing | https://serum-app-murex.vercel.app/ |
| Marketing, English | https://serum-app-murex.vercel.app/en/ |
| Privacy Policy (Turkish) | https://serum-app-murex.vercel.app/privacy.html |
| Privacy Policy (English, use this in App Store Connect) | https://serum-app-murex.vercel.app/en/privacy.html |
| Support (Turkish) | https://serum-app-murex.vercel.app/support.html |
| Support (English, use this in App Store Connect) | https://serum-app-murex.vercel.app/en/support.html |
| Terms | https://serum-app-murex.vercel.app/terms.html |
| Terms, English | https://serum-app-murex.vercel.app/en/terms.html |
| Apple standard EULA | https://www.apple.com/legal/internet-services/itunes/dev/stdeula/ |

Support URL and Privacy Policy URL are required. Marketing URL is optional. Contact on the site is the GitHub issues link only. No email address is published.

Prices are not written in the store description. Apple shows the price on the product page, and a fixed number goes stale.

## Checking

`python3 .github/scripts/appstore_metadata.py APPSTORE.md` checks every field between `@@key` and `@@` (the `appstore-metadata` workflow runs it on every pull request that touches this file):

- Length limits, counted in Unicode characters like App Store Connect: name 30, subtitle 30, promotional text 170, description 4000, keywords 100 (also checked as at most 100 UTF-8 bytes, to be safe with Turkish letters), What’s New 4000, review notes 4000, subscription group name 30, in-app purchase display name 30, in-app purchase description 55.
- Keywords: comma separated without spaces, no repeats, no word that is already in the name or subtitle (Apple indexes those already), no other company’s brand names (guideline 2.3.7), no Retatrutid.
- The description mentions auto-renewal, the 24-hour cancel window, the privacy policy and the Terms of Use (guideline 3.1.2).
- Nothing claims to recommend, calculate or adjust a dose (guideline 1.4.2). Only negations like “doz önermez” / “does not recommend” are allowed.

## Version page (version 1.2)

The store name (since version 1.1.1) is **Serum: GLP-1 Doz Takibi** (tr) and **Serum: GLP-1 Shot Tracker** (en-US). Kerem approved this App Store name change on 7 December 2026. The home-screen name stays **Serum**. This name is a category label for a personal log, not a medical claim: the app does not recommend, calculate or change doses.

Version 1.2 keeps the name and changes the subtitle, keywords and promotional text so the search result says the category in plain words (weight-loss injection, vial, pen). Brand names stay out of every field (guideline 2.3.7).


@@name-tr
Serum: GLP-1 Doz Takibi
@@
@@name-en
Serum: GLP-1 Shot Tracker
@@
@@subtitle-tr
Zayıflama iğnesi & kilo takibi
@@
@@subtitle-en
Weight loss injection diary
@@
@@promo-tr
Zayıflama iğneni tek yerde takip et: doz günü, tahmini seviye, kilo ve kalem ya da flakon stoku. Hesap yok, kayıtlar telefonda. Serum doz önermez.
@@
@@promo-en
Track your weight loss shot in one place: dose day, estimated level, weight and pen or vial stock. No account; records stay on your phone. Serum does not recommend doses.
@@
@@keywords-tr
semaglutid,tirzepatid,liraglutid,dulaglutid,enjeksiyon,iğne,flakon,kalem,hatırlatma,belirti
@@
@@keywords-en
semaglutide,tirzepatide,liraglutide,dulaglutide,reminder,symptom,vial,pen,dose,log,weekly,jab
@@
@@whatsnew-tr
Flakon desteği: ilacın flakonla geliyorsa stok artık flakon sayar. Kurulumda ya da Stok ekranında kalem veya flakon seçebilirsin. Telefon İngilizceyken soru seçenekleri ve enjeksiyon bölgeleri de İngilizce görünür. Serum doz önermez; doktorunun verdiği tedaviyi kaydeder.
@@
@@whatsnew-en
Vial support: if your medicine comes in vials, stock now counts vials. Pick pen or vial during setup or on the stock screen. Answer options and injection sites now follow your phone’s language. Serum does not recommend doses; it logs the treatment your doctor set.
@@
@@description-tr
Serum, GLP-1 tedavisini telefonda tutan bir kayıt defteridir. Doz gününü, kilonu, belirtilerini ve kalem ya da flakon stokunu sen girersin. Serum doz önermez, birim veya tık hesaplamaz, teşhis koymaz ve tedavi sağlamaz. Doktorunun belirlediği tedaviyi kaydetmene yardım eder.

HESAP YOK, SUNUCU YOK
Kayıtlar bu telefonda kalır. Hesap açmazsın, reklam ve izleme yoktur.

ÜCRETSİZ
• Doz kaydı: basılı tut, kaydet; yanlışsa geri al.
• Sonraki doz günü ve geciken doz için hatırlatma.
• Tahmini seviye: ilacın yarılanma ömrüne göre kaba bir eğri. Tıbbi ölçüm değildir.
• Kilo grafiği; istersen Apple Sağlık ile kilo paylaşımı.
• Belirti, su ve protein notları.
• Kalem ya da flakon stoku, maliyet takibi; TRY, USD, EUR, GBP veya GEL ile.
• JSON ve CSV yedek, ayda bir doktor özeti PDF’i.
• Türkçe ve İngilizce, büyük yazı ve VoiceOver desteği.

SERUM+
• Sınırsız doktor özeti PDF’i.
• Ana ekran widget’ından doz kaydı.
• İçgörüler ekranı.
• Birden fazla ilaç.

Serum+ Aylık ve Yıllık otomatik yenilenen aboneliklerdir. Serum+ Ömür Boyu bir kez alınır ve yenilenmez. Ödeme, satın almayı onayladığında Apple Kimliği hesabından alınır. Abonelik, dönem bitmeden en az 24 saat önce iptal edilmezse aynı süre ve fiyatla yenilenir; yenileme ücreti dönem bitmeden önceki 24 saat içinde alınır. Aboneliği App Store hesap ayarlarından yönetebilir veya iptal edebilirsin. Yıllık planda uygun hesaplar için 1 haftalık ücretsiz deneme vardır; deneme bitmeden en az 24 saat önce iptal edilmezse yıllık ücret alınır.

Serum tıbbi bir cihaz değildir. İlacın, dozun veya planın hakkındaki kararlar için doktoruna danış.

Gizlilik politikası: https://serum-app-murex.vercel.app/privacy.html
Kullanım koşulları (Apple standart EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
@@
@@description-en
Serum is an on-device log for GLP-1 treatment. You enter the dose day, your weight, symptoms and pen or vial stock. Serum does not recommend doses, calculate units or clicks, diagnose, or treat. It helps you keep a record of the treatment your doctor set.

NO ACCOUNT, NO SERVER
Records stay on this phone. There is no sign-up, no advertising and no tracking.

FREE
• Dose log: press and hold to log, undo if it was a mistake.
• Reminders for the next dose day and for a late dose.
• Estimated level: a rough curve from the medicine’s half-life. It is not a medical measurement.
• Weight chart, with optional Apple Health weight sharing.
• Notes for symptoms, water and protein.
• Pen or vial stock with cost tracking, in TRY, USD, EUR, GBP or GEL.
• JSON and CSV backup, and one doctor summary PDF a month.
• Turkish and English, with large text and VoiceOver support.

SERUM+
• Unlimited doctor summary PDFs.
• Log a dose from the home screen widget.
• The Insights screen.
• More than one medicine.

Serum+ Monthly and Yearly are auto-renewable subscriptions. Serum+ Lifetime is bought once and does not renew. Payment is charged to your Apple Account when you confirm the purchase. A subscription renews for the same period and price unless it is canceled at least 24 hours before the end of the current period; the renewal is charged within the 24 hours before the period ends. You can manage or cancel it in your App Store account settings. The yearly plan includes a 1-week free trial for eligible accounts; unless canceled at least 24 hours before the trial ends, the yearly price is charged.

Serum is not a medical device. Ask your doctor about any decision on your medicine, dose or plan.

Privacy Policy: https://serum-app-murex.vercel.app/en/privacy.html
Terms of Use (Apple standard EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
@@

## Other English storefronts (version 1.2)

Each storefront searches its own localization, so the UK, Australia and Canada get their own name, subtitle and keywords. In the UK and Australia people say "jab", in the US and Canada "shot". Description, promotional text and What’s New are the US English text. Each locale also needs the English screenshots; without them App Store Connect falls back to the primary language.

**Primary language:** switch App Information › Primary Language from Turkish to English (U.S.). A storefront with no matching localization (Germany, France, Spain, Brazil, the Gulf) shows the primary language, so today those visitors see the Turkish page.

@@name-en-gb
Serum: GLP-1 Jab Tracker
@@
@@subtitle-en-gb
Weight loss jab diary
@@
@@keywords-en-gb
semaglutide,tirzepatide,liraglutide,dulaglutide,injection,shot,symptom,vial,pen,dose,log,reminder
@@
@@name-en-au
Serum: GLP-1 Jab Tracker
@@
@@subtitle-en-au
Weight loss jab diary
@@
@@keywords-en-au
semaglutide,tirzepatide,liraglutide,dulaglutide,injection,reminder,symptom,vial,pen,dose,shot,log
@@
@@name-en-ca
Serum: GLP-1 Shot Tracker
@@
@@subtitle-en-ca
Weight loss injection diary
@@
@@keywords-en-ca
semaglutide,tirzepatide,liraglutide,dulaglutide,reminder,symptom,vial,pen,dose,log,weekly,jab
@@

## In-app purchases (live in App Store Connect)

One subscription group, reference name and display name `Serum+` (App Store Connect accepted the “+”). A person can hold one plan in the group at a time. Lifetime is a non-consumable outside the group.

@@group-tr
Serum+
@@
@@group-en
Serum+
@@
@@iap-monthly-name-tr
Serum+ Aylık
@@
@@iap-monthly-desc-tr
Aylık plan: sınırsız PDF, widget kaydı ve içgörüler.
@@
@@iap-monthly-name-en
Serum+ Monthly
@@
@@iap-monthly-desc-en
Monthly plan: unlimited PDFs, widget logging, insights.
@@
@@iap-yearly-name-tr
Serum+ Yıllık
@@
@@iap-yearly-desc-tr
Yıllık: tüm Serum+ özellikleri, aylıktan daha uygun.
@@
@@iap-yearly-name-en
Serum+ Yearly
@@
@@iap-yearly-desc-en
Yearly: all of Serum+ for less than paying monthly.
@@
@@iap-lifetime-name-tr
Serum+ Ömür Boyu
@@
@@iap-lifetime-desc-tr
Tek ödeme, abonelik yok: Serum+ kalıcı olarak açık.
@@
@@iap-lifetime-name-en
Serum+ Lifetime
@@
@@iap-lifetime-desc-en
One payment, no subscription: Serum+ unlocked for good.
@@

| Product id | App Store Connect id | Kind | Period | Turkey price | US price (from 23.12.2026) |
| --- | --- | --- | --- | --- | --- |
| serum.plus.monthly | 6840552151 | Auto-renewable | 1 month | ₺89.99 | $4.99 (was $1.99) |
| serum.plus.yearly | 6840552165 | Auto-renewable | 1 year | ₺599.99 | $29.99 (was $9.99) |
| serum.plus.lifetime | 6840551955 | Non-consumable | none | ₺1,299.99 | $59.99 (was $19.99) |

Pricing rule: Turkey keeps its own TRY prices. The other 174 territories follow the US price (subscriptions: Apple-equalized; lifetime: set from $59.99 on 23.12.2026 as a manual price, so Apple no longer adjusts it for exchange rates). Existing subscribers keep the price they pay (price preserved). Reference: US GLP-1 trackers sit at $24.99–59.99 a year, leaders at $39.99 (December 2026); revisit $39.99 once Serum has 10+ ratings. All three are available in 175 territories. Introductory offer: 1-week free trial on Serum+ Yearly in 175 territories since 29 November 2026 (none on Monthly or Lifetime). Family Sharing off. Each product has a review screenshot (the English 6.9" paywall) and the review note below.

## App Privacy questionnaire

Answer Data Not Collected. Records, including Health data, stay on the phone. Serum has no server, no advertising, and no analytics SDK.

| Question | Answer |
| --- | --- |
| Do you or your third-party partners collect data from this app? | No |
| Data used to track the user | None |
| Data linked to the user | None |
| Data not linked to the user | None |
| Health & Fitness | Not collected. Optional HealthKit reads and writes body mass on device only. Estimated level and doses are not written to Health. |
| Contact info, location, identifiers, purchases, usage data, diagnostics | Not collected by the developer. Apple processes the purchase. |
| Tracking | No |
| Third-party advertising | No |
| Tracking domains | None |

## Age rating

Not Made for Kids. No unrestricted web. No user-generated public content. No gambling, contests, loot boxes, or horror.

| Topic | Frequency |
| --- | --- |
| Cartoon or fantasy violence | None |
| Realistic violence | None |
| Sexual content or nudity | None |
| Profanity or crude humor | None |
| Alcohol, tobacco, or recreational drug use | None |
| Medical or treatment information | Frequent |
| Mature or suggestive themes | None |
| Gambling | None |
| Unrestricted web access | None |

Expected result is 12+ because the app is about medication. If the live form folds prescription medicines into “drug references,” say Infrequent for that row and keep Medical as Frequent. Do not mark recreational drug use.

## Review notes

The English note is the one saved on the three in-app purchases. Use the same text in App Review Information for the version.

@@review-en
No account or login is needed.

How to reach the Serum+ purchase screen:
1. Finish onboarding (pick any medication; the app never suggests a dose, the user enters what their doctor prescribed).
2. On the Today tab, tap "Log dose" once. Serum+ is offered only after the first dose is logged.
3. Open the Settings tab and tap "Serum+" (it is also on the Insights screen in the Track tab and on the doctor PDF screen).

The paywall lists Serum+ Monthly and Serum+ Yearly (auto-renewable subscriptions, group "Serum+") and Serum+ Lifetime (non-consumable). "Restore purchases", Terms (Apple standard EULA) and Privacy links are on the same screen.

Serum+ unlocks: unlimited doctor PDF reports (free: one per month), logging a dose from the home screen widget, the Insights screen, and tracking more than one medication. Dose logging, the level estimate, reminders, weight, warnings and backup stay free.

Serum is a personal log. It does not recommend, calculate or change medication doses. There is no dose calculator, no units-to-draw math and no preset schedule for an unapproved drug. The level percentage is a rough estimate and the screen says it is not a medical measurement. Apple Health is optional and only used for body weight; the app works if permission is denied.

The App Store name includes “GLP-1” as a category label because the app is a personal log for GLP-1 treatment the user’s doctor already prescribed. It is not a claim that Serum provides, prescribes or adjusts medication.
@@
@@review-tr
Hesap veya giriş gerekmez. Serum+ satın alma ekranı ilk doz kaydedildikten sonra açılır: kurulumu bitir, Bugün sekmesinde "Dozu kaydet"e bir kez bas, sonra Ayarlar sekmesinde "Serum+"a dokun. Ekranda Serum+ Aylık ve Yıllık (otomatik yenilenen abonelik) ile Serum+ Ömür Boyu (tek seferlik) var; "Satın almaları geri yükle", Kullanım koşulları ve Gizlilik bağlantıları aynı ekranda. Serum bir kayıt defteridir; doz önermez, hesaplamaz veya değiştirmez. Seviye yüzdesi kaba bir tahmindir ve tıbbi ölçüm değildir. Apple Sağlık isteğe bağlıdır ve yalnızca kilo için kullanılır.

Mağaza adındaki “GLP-1”, kullanıcının doktorunun zaten verdiği GLP-1 tedavisini kaydetmek içindir; Serum’un ilaç sağladığı, yazdığı veya dozu değiştirdiği anlamına gelmez.
@@

## Screenshots

Same six frames for both required iPhone classes. Captions are burned into the image. They are the same words at both sizes. Leave the status bar in. Keep the medical line visible on the Today frame. Do not show a dose calculator. Do not open the paywall before a dose exists. Use the Turkish UI for the Turkish store and the English UI for the English store.

Accepted portrait sizes:

| Class | Pixels |
| --- | --- |
| 6.9" | 1320×2868, or 1290×2796, or 1260×2736 |
| 6.5" | 1284×2778, or 1242×2688 |

Safe area: keep caption text inside the top 18% of the frame, left aligned, and keep the app UI unobstructed below it. Do not cover the log button or the disclaimer.

| # | Screen | Caption, Turkish | Caption, English |
| --- | --- | --- | --- |
| 1 | Today, dose day, press-and-hold | Doz günü. Basılı tut, kaydet. | Dose day. Press and hold to log. |
| 2 | Track, weight and level | Kilo ve tahmini seviye. | Weight and the estimated level. |
| 3 | History | Geçmiş tek listede. | One list for the history. |
| 4 | Settings: drug, stock, backup, Health | İlaç, stok, yedek, Sağlık. | Medicine, stock, backup, Health. |
| 5 | Doctor summary | Doktora götüreceğin özet. | A summary for your doctor. |
| 6 | Serum+, restore visible, after one dose | Serum+. Kayıt ücretsiz kalır. | Serum+. Logging stays free. |

## App Preview, optional

One portrait video, 20 seconds, for 6.9" and again for 6.5" if you upload both. No music over the disclaimer line. Captions match the table above.

| Seconds | Picture | Words |
| --- | --- | --- |
| 0–4 | Today, dose day | Caption 1 |
| 4–8 | Press and hold, dose saved | Caption 1 stays |
| 8–12 | Track chart and level line | Caption 2 |
| 12–16 | History list | Caption 3 |
| 16–20 | Hold on the disclaimer line, then Settings Health toggle off | No extra claim |

Do not film the paywall, a sandbox price, or a dose number presented as advice.
