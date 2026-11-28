# Serum — App Store hazırlığı / App Store prep

## Türkçe

### Açıklama

Serum, GLP-1 tedavisini telefonda tutan bir kayıt aracıdır. Doz gününü, kilonu, belirtini ve kalem stokunu sen girersin. Serum doz önermez, birim hesaplamaz, teşhis veya tedavi sağlamaz. Hesap yoktur. Kayıtlar bu telefonda kalır.

Ücretsiz: doz kaydı, tahmini seviye, hatırlatma, kilo, uyarılar, CSV ve JSON yedek.
Serum+: sınırsız doktor PDF’i (ücretsizde ayda 1), widget’tan doz kaydı, içgörüler, birden fazla ilaç.

### Anahtar kelimeler

glp-1, doz, kilo, enjeksiyon, hatırlatma, mounjaro, ozempic, wegovy, kalem, sağlık

Marka adları ilgili sahiplerine aittir. Serum bu ürünlerle bağlantılı değildir.

### Ekran görüntüsü planı

1. Bugün: doz günü, basılı tutarak kayıt, tıbbi uyarı satırı.
2. Takip: kilo grafiği ve tahmini seviye.
3. Geçmiş: doz ve tartı listesi.
4. Ayarlar: ilaç, stok, yedek, Apple Sağlık anahtarı.
5. Doktor dosyası: doz basamakları ve kilo değişimi.
6. Serum+: ücretsiz kalanlar ve ücretli ekler, geri yükle düğmesi görünür.

### App Privacy (HealthKit)

- Veri toplama: uygulama bir sunucuya sağlık verisi göndermez.
- HealthKit: kullanıcı isterse vücut ağırlığı okunur ve Serum’a girilen kilo yazılır. Başka tür yazılmaz.
- İzleme: yok. Reklam: yok. Üçüncü taraf analiz: yok.
- iCloud: sağlık verisi ve Serum kayıtları iCloud’a yazılmaz.

### İnceleme notu

Serum bir ilaç kayıt defteridir. Doz hesaplayıcısı yoktur; çekilecek birim veya tık hesabı yoktur. Onaysız ilaç için hazır doz basamağı yoktur. Seviye yüzdesi kaba bir tahmindir ve ekranda “tıbbi ölçüm değildir” diye belirtilir. Apple Sağlık isteğe bağlıdır; izin verilmezse uygulama çalışır. Satın alma ilk doz kaydedilmeden gösterilmez. Test için StoreKit dosyası: Serum/Products.storekit. Ürün kimlikleri: serum.plus.monthly, serum.plus.yearly, serum.plus.lifetime.

## English

### Description

Serum is an on-device log for GLP-1 treatment. You enter the dose day, weight, symptoms, and pen stock. Serum does not recommend a dose, does not calculate injection units, and does not diagnose or treat. There is no account. Records stay on the phone.

Free: dose log, estimated level, reminders, weight, safety warnings, CSV and JSON backup.
Serum+: unlimited doctor PDFs (free tier is one per month), logging a dose from the widget, insights, and more than one medicine.

### Keywords

glp-1, dose, weight, injection, reminder, pen, health

Brand names belong to their owners. Serum is not affiliated with those products.

### Screenshot plan

1. Today: dose day, press-and-hold logging, the medical disclaimer line.
2. Track: weight chart and estimated level.
3. History: doses and weights.
4. Settings: medicine, stock, backup, Apple Health toggle.
5. Doctor summary: dose steps and weight change.
6. Serum+: what stays free, what is paid, and a visible restore button.

### App Privacy (HealthKit)

- Collection: the app does not upload health data to a server.
- HealthKit: if the user opts in, body mass is read, and weight entered in Serum is written. No other type is written.
- Tracking: none. Advertising: none. Third-party analytics: none.
- iCloud: health data and Serum records are not written to iCloud.

### Review notes

Serum is a medication log. There is no dose calculator and no “units to draw” or click-to-dose math. There is no preset schedule for an unapproved drug. The level percentage is a rough estimate and the interface says it is not a medical measurement. Apple Health is optional; the app works if permission is denied. The paywall is not shown before the first dose is logged. StoreKit file for testing: Serum/Products.storekit. Product ids: serum.plus.monthly, serum.plus.yearly, serum.plus.lifetime.
