import SwiftUI
import SwiftData
import UIKit

/// Son dozla baslayan haftanin ozeti. Ilk surumde yalnizca doz ve gunluk cevaplari gosterir;
/// kilo ve harcama modulleri eklendiginde kart genisler.
struct ChapterCardView: View {
    let medication: Medication

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DoseLog.date, order: .reverse) private var doses: [DoseLog]
    @Query(sort: \DailyAnswer.date, order: .reverse) private var answers: [DailyAnswer]
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @State private var hideName = true

    private var weightLabel: String {
        guard let change = Weight.change(weights) else { return String(localized: "Yok") }
        return hideName ? String(localized: "Gizli") : Weight.kg(change, signed: true)
    }

    private var weekAnswers: [DailyAnswer] {
        guard let start = doses.first?.date else { return [] }
        return answers.filter { $0.date >= start }
    }

    private var nauseaDays: Int {
        weekAnswers.filter { $0.questionID == "bulanti" && $0.answer != "Yok" }.count
    }

    var body: some View {
        VStack(spacing: 16) {
            card

            Spacer()

            Toggle("Kilo ve ilaç adını gizle", isOn: $hideName)
                .serumText(14, weight: .semibold)
                .tint(Theme.accent)
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))

            // Kart paylasilacak bir sey: altinda yalnizca Paylas ve Kapat durur.
            // Kilo, yan etki, kayitlar ve doktor dosyasi kendi sekmelerinde.
            if let image = shareImage {
                ShareLink(item: image, preview: SharePreview(Text(verbatim: "Serum"), image: image)) {
                    Text("Paylaş")
                        .serumText(16, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 16))
                        .foregroundStyle(Theme.onAccent)
                }
                .accessibilityIdentifier("shareChapter")
            }
            Button("Kapat") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 24)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
    }

    /// Paylasilan gorsel: kartin kendisi, sabit genislikte. Gizleme anahtari gorsele de yansir.
    private var shareImage: Image? {
        let renderer = ImageRenderer(content: card.frame(width: 360).padding(20).background(Theme.accentFill))
        renderer.scale = 3
        guard let rendered = renderer.uiImage else { return nil }
        return Image(uiImage: rendered)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("SERUM")
                    .serumLabel()
                    .kerning(2)
                Text("BÖLÜM \(doses.count)")
                    .serumDisplay(68)
                Text("SÜRÜYOR.")
                    .serumDisplay(28)
            }

            HStack(spacing: 10) {
                CardTile(title: String(localized: "DOZ"), value: DoseAmount.display(medication.doseText), note: hideName ? String(localized: "İlaç adı gizli") : MedicationPreset.displayName(medication.name))
                CardTile(title: String(localized: "BULANTI"), value: String(localized: "\(nauseaDays) gün"), note: String(localized: "\(weekAnswers.count) cevap"))
            }
            CardTile(title: String(localized: "KİLO"), value: weightLabel, note: String(localized: "İlk kayıttan beri · \(weights.count) tartı"))

            Text("\(doses.count) DOZ KAYDEDİLDİ")
                .serumDisplay(22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 14)
                .overlay(alignment: .top) {
                    Rectangle().fill(Theme.onAccent).frame(height: 2)
                }
        }
        .padding(24)
        .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 28))
        .foregroundStyle(Theme.onAccent)
    }
}

private struct CardTile: View {
    let title: String
    let value: String
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .serumLabel(11)
                .foregroundStyle(Theme.muted)
            Text(value)
                .serumDisplay(28)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(note)
                .serumText(12)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 16))
        .foregroundStyle(Theme.ink)
    }
}
