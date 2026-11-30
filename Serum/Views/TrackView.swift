import SwiftUI
import SwiftData

/// Kilo, doz, seviye ve belirti. Doktor ozeti de burada.
struct TrackView: View {
    let medication: Medication

    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @Query(sort: \DoseLog.date) private var doses: [DoseLog]
    @Query(sort: \SymptomNote.date) private var symptoms: [SymptomNote]
    @Query private var medications: [Medication]
    @State private var showDossier = false
    @State private var showInsights = false
    @State private var showChapter = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("TAKİP")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 24)
                Text(medication.name)
                    .serumDisplay(36)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityLabel("İlaç \(medication.name)")

                Text("KİLO")
                    .serumLabel(11)
                    .foregroundStyle(Theme.muted)
                let points = WeightTrend.dailyPoints(from: weights)
                if points.count >= 2 {
                    WeightTrendChart(points: points)
                } else {
                    Label(points.isEmpty ? String(localized: "Henüz tartı yok. Bugün sekmesinden ekleyebilirsin.") : String(localized: "İkinci tartıdan sonra grafik görünür."), systemImage: "scalemass")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                }
                Text("SEVİYE")
                    .serumLabel(11)
                    .foregroundStyle(Theme.muted)
                if medications.isEmpty {
                    Label("Henüz ilaç yok", systemImage: "cross.case")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                }
                ForEach(medications, id: \.persistentModelID) { item in
                    levelRow(item)
                }
                Text(MedicalDisclaimer.level)
                    .serumText(12)
                    .foregroundStyle(Theme.muted)

                let trend = SymptomTrend.recent(notes: symptoms, withinDays: 28)
                Text("BELİRTİ · 28 GÜN")
                    .serumLabel(11)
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
                AdaptiveStack(spacing: 10) {
                    Button("İçgörüler") { showInsights = true }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityLabel("İçgörüler")
                    Button("Bölüm kartı") { showChapter = true }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .sheet(isPresented: $showDossier) {
            DossierView(medication: medication)
        }
        .sheet(isPresented: $showInsights) {
            InsightsView(medication: medication)
        }
        .sheet(isPresented: $showChapter) {
            ChapterCardView(medication: medication)
        }
    }

    private func levelRow(_ item: Medication) -> some View {
        let own = doses.filter { $0.medicationName == item.name }
        let reference = item.doseMg ?? DoseAmount.milligrams(from: item.doseText) ?? 1
        let level: Double? = item.halfLifeDays.flatMap { half in
            LevelEstimator.level(
                entries: own.map { (date: $0.date, milligrams: $0.doseMg ?? DoseAmount.milligrams(from: $0.doseText) ?? reference) },
                halfLifeDays: half,
                intervalDays: Double(max(1, item.intervalDays)),
                referenceMilligrams: reference,
                at: .now
            )
        }
        let text = level.map { Percent.text($0, approximate: true) } ?? String(localized: "Yok")
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.name).serumText(15, weight: .semibold)
                Spacer()
                Text(text).serumDisplay(22)
            }
            GeometryReader { geo in
                Capsule()
                    .fill(Theme.line)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Theme.accent)
                            .frame(width: geo.size.width * CGFloat(level ?? 0))
                    }
            }
            .frame(height: 8)
            .accessibilityLabel("\(item.name) tahmini seviye \(text)")
        }
    }
}
