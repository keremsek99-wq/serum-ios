import SwiftUI
import StoreKit

/// Serum+ satin alma ekrani. Ilk doz kaydedilmeden acilmaz.
///
/// Yapi: urun simgesi ve fayda basligi, gercek Serum+ ozellikleri, yillik secili plan secici,
/// secime gore degisen tek ana dugme ve guven/yasal alt bilgi. Sahte aciliyet, geri sayim veya
/// gizli kapatma yoktur; tibbi veya doz iddiasi yoktur (1.4.2).
///
/// App Store 3.1.2: her planin faturalanan fiyati ve suresi en belirgin fiyattir; aya dusen karsilik
/// yalnizca ek bilgidir. Otomatik yenileme bilgisi, satin almalari geri yukleme, kullanim kosullari
/// ve gizlilik politikasi bu ekranda durur.
struct PlusPaywallView: View {
    @ObservedObject var plus: PlusEntitlement
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selectedID = PaywallPlan.defaultSelectionID

    private var plans: [PaywallPlan] { PaywallPlan.displayOrder(plus.plans) }
    private var selected: PaywallPlan? { plans.first(where: { $0.id == selectedID }) ?? plans.first }
    private var savings: Int? { PaywallPlan.yearlySavingsPercent(in: plus.plans) }
    /// Buyuk erisilebilirlik yazi boyutlarinda ana dugme sabit alt cubuk yerine sayfanin icinde durur.
    private var inlineCTA: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                hero
                benefits
                planSection
                if inlineCTA { ctaBlock }
                footer
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .top, spacing: 0) { closeBar }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !inlineCTA {
                ctaBlock
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background(Theme.ground.ignoresSafeArea())
                    .overlay(alignment: .top) { Theme.line.frame(height: 1) }
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .task { await plus.refresh() }
        .onChange(of: plus.purchased) {
            // Satin alma veya geri yukleme Serum+'i actiysa ekran kendiliginden kapanir.
            if plus.purchased { dismiss() }
        }
    }

    // MARK: - Kapat

    private var closeBar: some View {
        HStack {
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 34, height: 34)
                    .background(Theme.surface, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.line, lineWidth: 1))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Kapat"))
            .accessibilityIdentifier("paywallClose")
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .background(Theme.ground)
    }

    // MARK: - Baslik

    private var hero: some View {
        VStack(spacing: 12) {
            Image("BrandMark")
                .resizable()
                .scaledToFit()
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
                .accessibilityHidden(true)
            Text("SERUM+")
                .serumLabel(13)
                .kerning(2)
                .foregroundStyle(Theme.accent)
            Text("Kayıtlarından daha fazlasını al")
                .serumDisplay(36)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("paywallHeadline")
            Text("Doz kaydı, hatırlatma ve yedek her zaman ücretsiz kalır.")
                .serumText(15)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Faydalar (yalnizca gercekten var olan Serum+ ozellikleri)

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 16) {
            benefitRow(
                icon: "doc.text.fill",
                title: String(localized: "Sınırsız doktor PDF’i"),
                detail: String(localized: "Ücretsiz planda ayda bir; Serum+ ile istediğin kadar.")
            )
            benefitRow(
                icon: "apps.iphone",
                title: String(localized: "Widget’tan doz kaydı"),
                detail: String(localized: "Uygulamayı açmadan ana ekrandan kaydet.")
            )
            benefitRow(
                icon: "pills.fill",
                title: String(localized: "Birden fazla ilaç"),
                detail: String(localized: "Her ilacı ayrı takip et, aralarında geçiş yap.")
            )
            benefitRow(
                icon: "chart.line.uptrend.xyaxis",
                title: String(localized: "İçgörüler"),
                detail: String(localized: "Haftalık ortalama, düzen ve belirtiler, kendi kayıtlarından.")
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func benefitRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 36, height: 36)
                .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .serumText(16, weight: .semibold)
                Text(detail)
                    .serumText(14)
                    .foregroundStyle(Theme.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Planlar

    @ViewBuilder
    private var planSection: some View {
        switch plus.planLoad {
        case .failed:
            failedCard
        case .idle, .loading:
            if plans.isEmpty { loadingCards } else { planList }
        case .loaded:
            if plans.isEmpty { failedCard } else { planList }
        }
    }

    private var planList: some View {
        VStack(spacing: 12) {
            ForEach(plans) { plan in
                planCard(plan)
            }
        }
        .padding(.top, 6)
    }

    private func planCard(_ plan: PaywallPlan) -> some View {
        let isSelected = plan.id == selected?.id
        let badge = plan.kind == .yearly && savings != nil
        let layout = inlineCTA
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return Button {
            selectedID = plan.id
        } label: {
            layout {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(isSelected ? Theme.accent : Theme.muted)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(plan.title)
                            .serumText(17, weight: .semibold)
                        if let note = PaywallCopy.note(for: plan) {
                            Text(note)
                                .serumText(13)
                                .foregroundStyle(Theme.muted)
                        }
                        if plan.kind == .yearly, let savings {
                            Text(PaywallCopy.savingsBadge(savings))
                                .serumText(13, weight: .semibold)
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                if !inlineCTA { Spacer(minLength: 4) }
                VStack(alignment: inlineCTA ? .leading : .trailing, spacing: 2) {
                    Text(plan.displayPrice)
                        .serumText(18, weight: .bold)
                    Text(plan.period.suffix)
                        .serumText(12)
                        .foregroundStyle(Theme.muted)
                }
                .padding(.leading, inlineCTA ? 34 : 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .padding(.top, badge ? 6 : 0)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? Theme.accent : Theme.line, lineWidth: isSelected ? 2.5 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if badge {
                    Text("EN AVANTAJLI")
                        .serumLabel(11)
                        .kerning(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Theme.accentFill, in: Capsule())
                        .foregroundStyle(Theme.onAccent)
                        .offset(x: -16, y: -11)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(plus.isPurchasing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityLabel(for: plan, badge: badge)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
        .accessibilityIdentifier("plan.\(plan.id)")
    }

    private func accessibilityLabel(for plan: PaywallPlan, badge: Bool) -> String {
        var parts = [plan.title, plan.displayPrice, plan.period.suffix]
        if let note = PaywallCopy.note(for: plan) { parts.append(note) }
        if plan.kind == .yearly, let savings { parts.append(PaywallCopy.savingsBadge(savings)) }
        if badge { parts.append(String(localized: "En avantajlı")) }
        return parts.joined(separator: ", ")
    }

    private var loadingCards: some View {
        VStack(spacing: 12) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.surface)
                    .frame(height: 76)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Theme.line, lineWidth: 1)
                    )
            }
        }
        .overlay { ProgressView() }
        .padding(.top, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Planlar yükleniyor"))
        .accessibilityIdentifier("plansLoading")
    }

    private var failedCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .accessibilityHidden(true)
            Text("Planlar şu an gösterilemiyor")
                .serumText(16, weight: .semibold)
                .multilineTextAlignment(.center)
            Text("İnternet bağlantını kontrol edip tekrar dene.")
                .serumText(14)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button("Tekrar dene") { Task { await plus.refresh() } }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("plansRetry")
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Ana dugme

    private var ctaBlock: some View {
        VStack(spacing: 8) {
            if let line = PaywallCopy.introLine(for: selected) {
                Text(line)
                    .serumText(14, weight: .semibold)
                    .foregroundStyle(Theme.accent)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("introLine")
            }
            Button {
                guard let plan = selected else { return }
                Task { await plus.purchase(plan) }
            } label: {
                ZStack {
                    Text(PaywallCopy.cta(for: selected))
                        .opacity(plus.isPurchasing ? 0 : 1)
                    if plus.isPurchasing {
                        ProgressView().tint(Theme.onAccent)
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(selected == nil || plus.isPurchasing)
            .opacity(selected == nil ? 0.5 : 1)
            .accessibilityIdentifier("plusCTA")
            if let message = plus.lastMessage {
                Text(message)
                    .serumText(13)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            } else {
                Label(PaywallCopy.reassurance(for: selected), systemImage: "checkmark.shield")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: - Guven ve yasal

    private var footer: some View {
        VStack(spacing: 14) {
            Button("Satın almaları geri yükle") { Task { await plus.restore() } }
                .serumText(15, weight: .semibold)
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
                .disabled(plus.isPurchasing)

            HStack(spacing: 10) {
                Link("Kullanım koşulları", destination: LegalLinks.terms)
                Text(verbatim: "·")
                    .foregroundStyle(Theme.muted)
                    .accessibilityHidden(true)
                Link("Gizlilik politikası", destination: LegalLinks.privacy())
            }
            .serumText(13, weight: .semibold)
            .foregroundStyle(Theme.accent)
            .multilineTextAlignment(.center)

            Text("Aylık ve yıllık Serum+ otomatik yenilenen aboneliktir. Ödeme, satın almayı onayladığında Apple Kimliği hesabından alınır. Abonelik, dönem bitmeden en az 24 saat önce iptal edilmezse aynı süre ve fiyatla yenilenir. Aboneliği App Store hesap ayarlarından yönetebilir veya iptal edebilirsin. Ömür boyu tek seferlik satın almadır, yenilenmez.")
                .serumText(11)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("plusDisclosure")
        }
        .frame(maxWidth: .infinity)
    }
}
