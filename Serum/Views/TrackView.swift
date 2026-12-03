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
    @State private var showRecords = false

    private var ownDoses: [DoseLog] { doses.filter { $0.medicationName == medication.name } }

    private var summaryLine: String {
        let count = String(localized: "\(ownDoses.count) doz")
        return "\(MedicationPreset.displayName(medication.name)) \(DoseAmount.display(medication.doseText)) · \(count)"
    }

    /// Dozdan sonraki 7 gunde isaretlenen belirti sayisi.
    private func weekNote(for dose: DoseLog) -> String {
        let end = dose.date.addingTimeInterval(7 * 86_400)
        let count = symptoms.filter { $0.date >= dose.date && $0.date < end }.count
        return count == 0 ? String(localized: "Belirti notu yok") : String(localized: "\(count) belirti notu")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("YOLCULUK")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 24)
                // Baslik tek bakista ozet: ilk tartidan beri degisim, yoksa ilac adi.
                Text(verbatim: Weight.change(weights).map { Weight.kg($0, signed: true) } ?? MedicationPreset.displayName(medication.name))
                    .serumDisplay(52)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: summaryLine)
                    .serumText(15)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, -10)

                Text("KİLO")
                    .serumLabel(11)
                    .foregroundStyle(Theme.muted)
                let points = WeightTrend.dailyPoints(from: weights)
                if points.count >= 2 {
                    WeightTrendChart(points: points)
                } else {
                    Label(points.isEmpty ? String(localized: "Henüz tartı yok. Ortadaki artıdan ekleyebilirsin.") : String(localized: "İkinci tartıdan sonra grafik görünür."), systemImage: "scalemass")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                }
                // Kayitlar ust yarida durur: alt cubugun arkasinda kalmaz, tek dokunusla acilir.
                Text("SON DOZLAR")
                    .serumLabel(11)
                    .foregroundStyle(Theme.muted)
                if ownDoses.isEmpty {
                    Text("Henüz doz kaydı yok.")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                }
                ForEach(Array(ownDoses.suffix(4).reversed().enumerated()), id: \.offset) { _, dose in
                    Button {
                        showRecords = true
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: dose.date.formatted(.dateTime.day().month(.wide)))
                                    .serumText(15, weight: .semibold)
                                Text(verbatim: weekNote(for: dose))
                                    .serumText(12)
                                    .foregroundStyle(Theme.muted)
                            }
                            Spacer(minLength: 8)
                            Text(verbatim: DoseAmount.display(dose.doseText))
                                .serumDisplay(22)
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .contentShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Kayıtları açar")
                }
                Button("Kayıtlar") { showRecords = true }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityHint("Tüm kayıtları düzelt veya sil")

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
                    Button("Kartı paylaş") { showChapter = true }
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
        .sheet(isPresented: $showRecords) {
            RecordsView()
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
