# Serum — App Store metadata

URLs below work after GitHub Pages is enabled from the `/docs` folder on the default branch. They are not live until that switch is on and the site is public.

| Use | URL |
| --- | --- |
| Marketing | https://keremsek99-wq.github.io/serum-ios/ |
| Marketing, English | https://keremsek99-wq.github.io/serum-ios/en/ |
| Privacy Policy (Turkish) | https://keremsek99-wq.github.io/serum-ios/privacy.html |
| Privacy Policy (English, use this in App Store Connect) | https://keremsek99-wq.github.io/serum-ios/en/privacy.html |
| Support (Turkish) | https://keremsek99-wq.github.io/serum-ios/support.html |
| Support (English, use this in App Store Connect) | https://keremsek99-wq.github.io/serum-ios/en/support.html |
| Terms | https://keremsek99-wq.github.io/serum-ios/terms.html |
| Terms, English | https://keremsek99-wq.github.io/serum-ios/en/terms.html |
| Apple standard EULA | https://www.apple.com/legal/internet-services/itunes/dev/stdeula/ |

Support URL and Privacy Policy URL are required. Marketing URL is optional. Contact on the site is the GitHub issues link only. No email address is published.

Prices are not written in the store description. Apple shows the price on the product page, and a fixed number goes stale. The StoreKit file plans Turkey prices at ₺89.99 monthly, ₺599.99 yearly, and ₺1,299.99 lifetime. Enter those in App Store Connect.

Character limits checked with Python `len` (Unicode code points). App Store Connect counts the same way for this text. Limits used: name 30, subtitle 30, promotional text 170, description 4000, keywords 100, What’s New 4000, subscription group display name 30, subscription display name 30, subscription description 45. Source: App Store Connect Help, In-App Purchase information (display name 2–30, description up to 45).

Fields the checker reads sit between `@@key` and `@@`.

@@name-tr
Serum - GLP-1 Günlüğü
@@
@@name-en
Serum - GLP-1 Log
@@
@@subtitle-tr
Telefonda kayıt defteri
@@
@@subtitle-en
On-device medication log
@@
@@promo-tr
Doz, kilo ve kalem stoku bu telefonda kalır. Serum doz önermez. Serum+ widget, içgörü ve ikinci ilaç ekler.
@@
@@promo-en
Dose, weight, and pen stock stay on this phone. Serum does not recommend a dose. Serum+ adds the widget, insights, and a second medicine.
@@
@@keywords-tr
doz,kilo,enjeksiyon,hatırlatma,kalem,semaglutid,tirzepatid,günlük,stok,belirti
@@
@@keywords-en
dose,weight,injection,reminder,pen,semaglutide,tirzepatide,log,stock,symptom
@@
@@whatsnew-tr
İlk sürüm. Doz, kilo, belirti ve kalem stoku telefonda. Hatırlatma, isteğe bağlı Apple Sağlık ve Serum+.
@@
@@whatsnew-en
First release. Dose, weight, symptoms, and pen stock stay on the phone, with reminders, optional Apple Health, and Serum+.
@@
@@description-tr
Serum, GLP-1 tedavisini telefonda tutan bir kayıt aracıdır. Doz gününü, kilonu, belirtini ve kalem stokunu sen girersin. Serum doz önermez, birim hesaplamaz, teşhis veya tedavi sağlamaz. Hesap yoktur. Kayıtlar bu telefonda kalır ve bir sunucuya gitmez.

Ücretsiz: doz kaydı, tahmini seviye, hatırlatma, kilo, uyarılar, CSV ve JSON yedek, ayda bir doktor özeti.
Serum+: ayda birden fazla doktor özeti, widget’tan doz kaydı, içgörüler ve birden fazla ilaç.

Aylık ve yıllık Serum+ abonelikleri otomatik yenilenir. Ömür boyu ürün bir kez alınır ve yenilenmez. Ödeme, satın almayı onayladığında Apple kimliğine faturalanır. Abonelik, dönem bitmeden en az 24 saat önce iptal etmezsen yenilenir. Yenileme ücreti, dönem bitiminden önceki 24 saat içinde alınır. Aboneliği Ayarlar, Apple Kimliği, Abonelikler üzerinden yönetir veya iptal edersin. Ücretsiz deneme yoktur.

Tahmini seviye tıbbi ölçüm değildir.

Gizlilik: https://keremsek99-wq.github.io/serum-ios/privacy.html
Kullanım koşulları, Apple standart EULA: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
@@
@@description-en
Serum is an on-device log for GLP-1 treatment. You enter the dose day, your weight, symptoms, and pen stock. Serum does not recommend a dose, calculate units, or diagnose or treat. There is no account. Records stay on this phone and are not sent to a server.

Free: dose log, estimated level, reminders, weight, warnings, CSV and JSON backup, and one doctor summary a month.
Serum+: more than one doctor summary a month, dose logging from the widget, insights, and more than one medicine.

Monthly and yearly Serum+ subscriptions renew automatically. Lifetime is bought once and does not renew. Payment is charged to your Apple ID when you confirm the purchase. A subscription renews unless you cancel at least 24 hours before the end of the current period. The renewal is charged within 24 hours before the period ends. Manage or cancel in Settings, Apple ID, Subscriptions. There is no free trial.

The estimated level is not a medical measurement.

Privacy: https://keremsek99-wq.github.io/serum-ios/en/privacy.html
Terms of Use, Apple standard EULA: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
@@

## Subscription group

Reference name (internal, not shown on the store): Serum Plus. Display names avoid “+” because App Store Connect rejects special characters on subscription names. Turkish letters stay. If a name is rejected for a diacritic, the fallback is the same text without ö, ü, ı, ş, ğ, or ç.

One group. A person can hold one plan in the group at a time. Lifetime is a non-consumable outside the group, product id `serum.plus.lifetime`.

@@group-tr
Serum Plus
@@
@@group-en
Serum Plus
@@
@@sub-monthly-name-tr
Serum Plus Aylık
@@
@@sub-monthly-desc-tr
Widget, içgörü, çoklu ilaç
@@
@@sub-monthly-name-en
Serum Plus Monthly
@@
@@sub-monthly-desc-en
Widget, insights, more drugs
@@
@@sub-yearly-name-tr
Serum Plus Yıllık
@@
@@sub-yearly-desc-tr
Bir yıl. Aynı Serum+ ekleri
@@
@@sub-yearly-name-en
Serum Plus Yearly
@@
@@sub-yearly-desc-en
One year. Same Serum+ extras
@@
@@sub-lifetime-name-tr
Serum Plus Ömür Boyu
@@
@@sub-lifetime-desc-tr
Tek sefer. Yenilenmez
@@
@@sub-lifetime-name-en
Serum Plus Lifetime
@@
@@sub-lifetime-desc-en
One time. Does not renew
@@

| Product id | Kind | Period | Planned Turkey price in the StoreKit file |
| --- | --- | --- | --- |
| serum.plus.monthly | Auto-renewable | 1 month | ₺89.99 |
| serum.plus.yearly | Auto-renewable | 1 year | ₺599.99 |
| serum.plus.lifetime | Non-consumable | none | ₺1,299.99 |

No introductory offer. No free trial. Family Sharing off.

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

@@review-tr
Serum bir ilaç kayıt defteridir. Doz hesaplayıcısı yoktur. Çekilecek birim veya tık hesabı yoktur. Onaysız bir ilaç için hazır doz basamağı yoktur. Seviye yüzdesi kaba bir tahmindir ve ekranda tıbbi ölçüm olmadığı yazar. Apple Sağlık isteğe bağlıdır. İzin verilmezse uygulama çalışır. Satın alma ilk doz kaydedilmeden gösterilmez. Gizlilik: https://keremsek99-wq.github.io/serum-ios/en/privacy.html Destek: https://keremsek99-wq.github.io/serum-ios/en/support.html StoreKit dosyası: Serum/Products.storekit. Ürünler: serum.plus.monthly, serum.plus.yearly, serum.plus.lifetime.
@@
@@review-en
Serum is a medication log. There is no dose calculator and no units-to-draw or click math. There is no preset schedule for an unapproved drug. The level percentage is a rough estimate and the screen says it is not a medical measurement. Apple Health is optional. The app works if permission is denied. The paywall is not shown before the first dose is logged. Privacy: https://keremsek99-wq.github.io/serum-ios/en/privacy.html Support: https://keremsek99-wq.github.io/serum-ios/en/support.html StoreKit file: Serum/Products.storekit. Products: serum.plus.monthly, serum.plus.yearly, serum.plus.lifetime.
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
