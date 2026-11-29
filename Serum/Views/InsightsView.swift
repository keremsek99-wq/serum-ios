import SwiftUI
import SwiftData

/// Doz basamagi, haftalik kilo, belirti ve duzen. Serum+ gerekir; ilk dozdan once satin alma yok.
struct InsightsView: View {
    let medication: Medication
    @Query(sort: \DoseLog.date) private var doses: [DoseLog]
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @Query(sort: \SymptomNote.date) private var symptoms: [SymptomNote]
    @ObservedObject private var plus = PlusEntitlement.shared
    @State private var showPaywall = false

    private var ownDoses: [DoseLog] { doses.filter { $0.medicationName == medication.name } }

    private var offer: PlusOffer {
        PlusGate.offer(hasLoggedDose: !ownDoses.isEmpty, isPremium: plus.isPremium)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("İÇGÖRÜ")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 28)
                Text("Kendi kayıtların")
                    .serumDisplay(36)
                    .accessibilityAddTraits(.isHeader)
                switch offer {
                case .waitForFirstDose:
                    Text("İlk doz kaydından sonra içgörü açılır. Bu bir satın alma ekranı değildir.")
                        .serumText(15)
                case .paywall:
                    Text("İçgörü Serum+ ile açılır. Doz kaydı ve seviye tahmini ücretsiz kalır.")
                        .serumText(15)
                    Button("Serum+") { showPaywall = true }
                        .buttonStyle(PrimaryButtonStyle())
                case .unlocked:
                    unlocked
                }
                Text("Bu sayfa tıbbi değerlendirme değildir.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .sheet(isPresented: $showPaywall) {
            PlusPaywallView(plus: plus)
        }
    }

    private var unlocked: some View {
        let steps = Insights.stepChanges(
            doses: ownDoses.map { (date: $0.date, doseText: $0.doseText) },
            weights: weights.map { (date: $0.date, kg: $0.kg) }
        )
        let weekly = Insights.averageWeeklyLoss(weights: weights.map { (date: $0.date, kg: $0.kg) })
        let split = Insights.symptomSplit(symptoms: symptoms.map(\.date), doses: ownDoses.map(\.date))
        let adherence = Insights.adherence(doseDates: ownDoses.map(\.date), intervalDays: medication.intervalDays, now: .now)
        return VStack(alignment: .leading, spacing: 12) {
            if let weekly {
                row(String(localized: "Haftalık ortalama"), Weight.kg(weekly, signed: true))
            }
            if let adherence {
                row(String(localized: "Düzen"), Percent.text(adherence))
            }
            row(String(localized: "Belirti, dozdan 2 gün içinde"), "\(split.near)")
            row("Belirti, daha sonra", "\(split.far)")
            ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                row(DoseAmount.display(step.doseText), step.weightChange.map { Weight.kg($0, signed: true) } ?? "\(step.doseCount) doz")
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).serumText(15)
            Spacer()
            Text(value).serumText(16, weight: .semibold)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}
