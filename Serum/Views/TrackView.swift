import SwiftUI
import SwiftData

/// Kilo, doz, seviye ve belirti. Doktor ozeti de burada.
struct TrackView: View {
    let medication: Medication

    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @Query(sort: \DoseLog.date) private var doses: [DoseLog]
    @Query(sort: \SymptomNote.date) private var symptoms: [SymptomNote]
    @State private var showDossier = false
    @State private var showInsights = false

    private var levelPoints: [WeightTrend.Point] {
        guard let halfLife = medication.halfLifeDays else { return [] }
        let reference = medication.doseMg ?? DoseAmount.milligrams(from: medication.doseText) ?? 1
        let calendar = Calendar.current
        let entries = doses.map { dose in
            (date: dose.date, milligrams: dose.doseMg ?? DoseAmount.milligrams(from: dose.doseText) ?? reference)
        }
        return entries.map { entry in
            let value = LevelEstimator.level(
                entries: entries,
                halfLifeDays: halfLife,
                intervalDays: Double(max(1, medication.intervalDays)),
                referenceMilligrams: reference,
                at: entry.date
            )
            return WeightTrend.Point(day: calendar.startOfDay(for: entry.date), kg: value * 100)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("TAKİP")
                    .font(Theme.label())
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 24)
                Text(medication.name)
                    .font(Theme.display(36))
                    .accessibilityLabel("İlaç \(medication.name)")

                Text("KİLO")
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.muted)
                let points = WeightTrend.dailyPoints(from: weights)
                if points.count >= 2 {
                    WeightTrendChart(points: points)
                } else {
                    Text(points.isEmpty ? "Henüz tartı yok. Bugün sekmesinden ekleyebilirsin." : "İkinci tartıdan sonra grafik görünür.")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                }
                Text("SEVİYE")
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.muted)
                if medication.halfLifeDays == nil {
                    Text("Bu ilaç için yayımlanmış yarılanma ömrü yok. Ayarlar’dan istersen gün girebilirsin.")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                } else if let latest = levelPoints.last {
                    Text("~%\(Int(latest.kg.rounded()))")
                        .font(Theme.display(32))
                        .accessibilityLabel("Tahmini seviye yüzde \(Int(latest.kg.rounded()))")
                } else {
                    Text("Doz kaydından sonra tahmin görünür.")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                }
                Text(MedicalDisclaimer.level)
                    .serumText(12)
                    .foregroundStyle(Theme.muted)

                let trend = SymptomTrend.recent(notes: symptoms, withinDays: 28)
                Text("BELİRTİ · 28 GÜN")
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.muted)
                if trend.isEmpty {
                    Text("Henüz belirti notu yok.")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                } else {
                    ForEach(trend, id: \.kind) { row in
                        HStack {
                            Text(row.kind)
                            Spacer()
                            Text("\(row.count) · son \(row.latestSeverity)")
                                .foregroundStyle(Theme.muted)
                        }
                        .serumText(15)
                        .accessibilityElement(children: .combine)
                    }
                }

                Button("Doktor dosyası") { showDossier = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 8)
                Button("İçgörüler") { showInsights = true }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel("İçgörüler")
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(.white)
        .sheet(isPresented: $showDossier) {
            DossierView(medication: medication)
        }
        .sheet(isPresented: $showInsights) {
            InsightsView(medication: medication)
        }
    }
}
