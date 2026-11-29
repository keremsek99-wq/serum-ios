import SwiftUI
import SwiftData

/// Son dozla baslayan haftanin ozeti. Ilk surumde yalnizca doz ve gunluk cevaplari gosterir;
/// kilo ve harcama modulleri eklendiginde kart genisler.
struct ChapterCardView: View {
    let medication: Medication

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DoseLog.date, order: .reverse) private var doses: [DoseLog]
    @Query(sort: \DailyAnswer.date, order: .reverse) private var answers: [DailyAnswer]
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @State private var hideName = true
    @State private var showDossier = false
    @State private var showWeight = false
    @State private var showSymptom = false
    @State private var showHabits = false
    @State private var showRecords = false

    private var weightLabel: String {
        guard let change = Weight.change(weights) else { return "Yok" }
        return hideName ? "Gizli" : Weight.kg(change, signed: true)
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
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("SERUM")
                        .font(Theme.label())
                        .kerning(2)
                    Text("BÖLÜM \(doses.count)")
                        .font(Theme.display(68))
                    Text("SÜRÜYOR.")
                        .font(Theme.display(28))
                }

                HStack(spacing: 10) {
                    CardTile(title: String(localized: "DOZ"), value: DoseAmount.display(medication.doseText), note: hideName ? String(localized: "İlaç adı gizli") : MedicationPreset.displayName(medication.name))
                    CardTile(title: String(localized: "BULANTI"), value: String(localized: "\(nauseaDays) gün"), note: String(localized: "\(weekAnswers.count) cevap"))
                }
                CardTile(title: String(localized: "KİLO"), value: weightLabel, note: String(localized: "İlk kayıttan beri · \(weights.count) tartı"))

                Text("\(doses.count) DOZ KAYDEDİLDİ")
                    .font(Theme.display(22))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 14)
                    .overlay(alignment: .top) {
                        Rectangle().fill(Theme.onAccent).frame(height: 2)
                    }
            }
            .padding(24)
            .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 28))
            .foregroundStyle(Theme.onAccent)

            Spacer()

            Toggle("Kilo ve ilaç adını gizle", isOn: $hideName)
                .font(.system(size: 14, weight: .semibold))
                .tint(Theme.accent)
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))

            HStack(spacing: 10) {
                Button("Kilo ekle") { showWeight = true }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Yan etki") { showSymptom = true }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Doktor dosyası") { showDossier = true }
                    .buttonStyle(PrimaryButtonStyle())
            }

            HStack(spacing: 10) {
                Button("Kayıtlar") { showRecords = true }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Su") { showHabits = true }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel("Su ve protein")
                Button("Kapat") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 24)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .sheet(isPresented: $showDossier) {
            DossierView(medication: medication)
        }
        .sheet(isPresented: $showRecords) {
            RecordsView()
        }
        .sheet(isPresented: $showWeight) {
            QuestionView(question: QuestionPicker.weight, recordsDailyAnswer: false)
        }
        .sheet(isPresented: $showSymptom) {
            SymptomView()
        }
        .sheet(isPresented: $showHabits) {
            HabitView()
        }
    }
}

private struct CardTile: View {
    let title: String
    let value: String
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.label(11))
                .foregroundStyle(Theme.muted)
            Text(value)
                .font(Theme.display(28))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(note)
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 16))
        .foregroundStyle(Theme.ink)
    }
}
