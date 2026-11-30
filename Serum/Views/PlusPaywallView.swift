import SwiftUI
import StoreKit

/// Satin alma ekrani. Ilk doz kaydedilmeden acilmaz.
///
/// App Store 3.1.2: abonelik suresi, donem fiyati, otomatik yenileme bilgisi ve calisan
/// kullanim kosullari ile gizlilik politikasi baglantilari bu ekranda durur.
struct PlusPaywallView: View {
    @ObservedObject var plus: PlusEntitlement
    @Environment(\.dismiss) private var dismiss

    private let planned: [(id: String, title: String, price: String, period: PlusPeriod)] = [
        ("serum.plus.monthly", String(localized: "Aylık"), "₺89,99", .month(1)),
        ("serum.plus.yearly", String(localized: "Yıllık"), "₺599,99", .year(1)),
        ("serum.plus.lifetime", String(localized: "Ömür boyu"), "₺1.299,99", .oneTime)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("SERUM+")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 28)
                Text("Kayıt ücretsiz kalır.")
                    .serumDisplay(36)
                    .accessibilityAddTraits(.isHeader)
                Text("Doz, seviye tahmini, hatırlatma, kilo, uyarılar ve yedek ücretsiz. Serum+ doktor PDF’inde sınır kaldırır, widget’tan doz kaydeder, içgörü açar ve birden fazla ilaç tutar.")
                    .serumText(15)
                    .foregroundStyle(Theme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)

                if plus.products.isEmpty {
                    ForEach(planned, id: \.id) { item in
                        planRow(title: item.title, price: item.price, period: item.period, action: nil)
                    }
                    if plus.didLoadProducts {
                        Text("App Store ürünleri bu oturumda yüklenemedi. Fiyatlar planlanan liste fiyatıdır.")
                            .serumText(12)
                            .foregroundStyle(Theme.muted)
                    } else {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    ForEach(plus.products, id: \.id) { product in
                        planRow(title: product.displayName, price: product.displayPrice, period: PlusPeriod(product)) {
                            Task { await plus.purchase(product) }
                        }
                    }
                }

                Text("Aylık ve yıllık Serum+ otomatik yenilenen aboneliktir. Ödeme, satın almayı onayladığında Apple Kimliği hesabından alınır. Abonelik, dönem bitmeden en az 24 saat önce iptal edilmezse aynı süre ve fiyatla yenilenir. Aboneliği App Store hesap ayarlarından yönetebilir veya iptal edebilirsin. Ömür boyu tek seferlik satın almadır, yenilenmez.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("plusDisclosure")

                Button("Satın almaları geri yükle") { Task { await plus.restore() } }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel("Satın almaları geri yükle")
                    .disabled(plus.isPurchasing)

                HStack(spacing: 16) {
                    Link("Kullanım koşulları", destination: LegalLinks.terms)
                    Link("Gizlilik politikası", destination: LegalLinks.privacy())
                }
                .foregroundStyle(Theme.accent)
                .serumText(14, weight: .semibold)

                if let lastMessage = plus.lastMessage {
                    Text(lastMessage)
                        .serumText(13)
                        .foregroundStyle(Theme.muted)
                }

                Button("Kapat") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .task { await plus.refresh() }
        .onChange(of: plus.purchased) {
            // Satin alma veya geri yukleme Serum+'i actiysa ekran kendiliginden kapanir.
            if plus.purchased { dismiss() }
        }
    }

    private func planRow(title: String, price: String, period: PlusPeriod, action: (() -> Void)?) -> some View {
        Button(action: { action?() }) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .serumText(16, weight: .semibold)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(price)
                        .serumText(16, weight: .semibold)
                    Text(period.suffix)
                        .serumText(12)
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 56)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(action == nil || plus.isPurchasing)
        .accessibilityLabel("\(title) \(price) \(period.suffix)")
    }
}
