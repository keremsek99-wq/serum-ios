import SwiftUI
import StoreKit

/// Satin alma ekrani. Ilk doz kaydedilmeden acilmaz.
struct PlusPaywallView: View {
    @ObservedObject var plus: PlusEntitlement
    @Environment(\.dismiss) private var dismiss
    @State private var showPrivacy = false

    private let planned = [
        ("serum.plus.monthly", String(localized: "Aylık"), "₺89,99"),
        ("serum.plus.yearly", String(localized: "Yıllık"), "₺599,99"),
        ("serum.plus.lifetime", String(localized: "Ömür boyu"), "₺1.299,99")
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
                    ForEach(planned, id: \.0) { item in
                        planRow(title: item.1, price: item.2, action: nil)
                    }
                    Text("App Store ürünleri bu oturumda yüklenemedi. Fiyatlar planlanan liste fiyatıdır.")
                        .serumText(12)
                        .foregroundStyle(Theme.muted)
                } else {
                    ForEach(plus.products, id: \.id) { product in
                        planRow(title: product.displayName, price: product.displayPrice) {
                            Task { await plus.purchase(product) }
                        }
                    }
                }

                Button("Satın almaları geri yükle") { Task { await plus.restore() } }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel("Satın almaları geri yükle")

                HStack(spacing: 16) {
                    Link("Koşullar", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    Button("Gizlilik") { showPrivacy = true }
                        .foregroundStyle(Theme.accent)
                }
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
        .sheet(isPresented: $showPrivacy) {
            ScrollView {
                Text(MedicalDisclaimer.banner + String(localized: "\n\nKayıtlar bu telefonda kalır. Apple Sağlık isteğe bağlıdır ve yalnızca kilo içindir. Ayrıntı PRIVACY.md dosyasındadır."))
                    .serumText(15)
                    .padding(24)
            }
            .background(Theme.ground.ignoresSafeArea())
            .foregroundStyle(Theme.ink)
        }
    }

    private func planRow(title: String, price: String, action: (() -> Void)?) -> some View {
        Button(action: { action?() }) {
            HStack {
                Text(title)
                    .serumText(16, weight: .semibold)
                Spacer()
                Text(price)
                    .serumText(16, weight: .semibold)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .accessibilityLabel("\(title) \(price)")
    }
}
