import SwiftUI
import SwiftData

struct QuestionView: View {
    let question: DailyQuestion
    /// false ise cevap gunluk soru hakkini harcamaz (her gun kilo ekleme icin).
    var recordsDailyAnswer = true

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var picked: String?
    @State private var weightText = ""
    @Query private var weights: [WeightEntry]
    @State private var saveFailed = false

    private var isWeightQuestion: Bool { question.id == "tarti" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("BUGÜNÜN SORUSU")
                .serumLabel()
                .kerning(2)
                .foregroundStyle(Theme.accent)
                .padding(.top, 32)
            Text(question.kicker)
                .serumText(13)
                .foregroundStyle(Theme.muted)
                .padding(.top, 6)
            Text(question.text)
                .serumDisplay(60)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 20)
                .fixedSize(horizontal: false, vertical: true)

            if isWeightQuestion {
                VStack(spacing: 10) {
                    let points = WeightTrend.dailyPoints(from: weights)
                    if points.count >= 2 {
                        WeightTrendChart(points: points)
                    }
                    TextField("Kilo (örnek: 90,3)", text: $weightText)
                        .keyboardType(.decimalPad)
                        .serumDisplay(32)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 72)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .accessibilityLabel("Kilo")
                        .accessibilityIdentifier("weightField")
                        .disabled(picked != nil)
                    if picked == nil {
                        Button("Kaydet") {
                            guard let kg = Weight.parse(weightText) else { return }
                            // Gunde tek tarti: ayni gunun kayitlarindan yalnizca sonuncusu kalir.
                            let plan = WeightDay.sameDayIndexes(in: weights.map(\.date), on: .now)
                            if let keep = plan.keep {
                                let keeper = weights[keep]
                                let extras = plan.drop.map { weights[$0] }
                                keeper.kg = kg
                                keeper.date = .now
                                for extra in extras { context.delete(extra) }
                            } else {
                                context.insert(WeightEntry(kg: kg))
                            }
                            if recordsDailyAnswer {
                                context.insert(DailyAnswer(questionID: question.id, answer: "Tartıldım"))
                            }
                            if context.saveReporting() {
                                picked = "Tartıldım"
                                let logged = kg
                                Task { await HealthBridge.writeWeight(kg: logged, date: .now) }
                            } else {
                                saveFailed = true
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(Weight.parse(weightText) == nil)
                        .opacity(Weight.parse(weightText) == nil ? 0.4 : 1)
                    }
                }
                .padding(.top, 36)
            } else {
                VStack(spacing: 10) {
                    ForEach(question.options, id: \.self) { option in
                        let isOn = picked == option
                        Button {
                            guard picked == nil else { return }
                            context.insert(DailyAnswer(questionID: question.id, answer: option))
                            if context.saveReporting() {
                                picked = option
                            } else {
                                saveFailed = true
                            }
                        } label: {
                            Text(verbatim: QuestionPicker.display(option).uppercased(with: .current))
                                .serumDisplay(26)
                                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                                .padding(.horizontal, 20)
                                .background(isOn ? Theme.accentFill : Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(isOn ? Theme.accentFill : Theme.line, lineWidth: 2)
                                )
                                .foregroundStyle(isOn ? Theme.onAccent : Theme.ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                .padding(.top, 36)
            }


            Spacer()

            if picked != nil {
                Text(recordsDailyAnswer ? String(localized: "Kaydedildi. Bugünlük bu kadar.") : String(localized: "Kaydedildi."))
                    .serumDisplay(28)
                Button("Kapat") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("questionClose")
                    .padding(.top, 14)
            } else {
                Text(recordsDailyAnswer ? String(localized: "Günde tek soru. Soru, son dozdan geçen güne göre değişir.") : String(localized: "Günde tek tartı tutulur; bugün tekrar girersen öncekinin yerini alır."))
                    .serumText(13)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .sensoryFeedback(.selection, trigger: picked)
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Cevap diske yazılamadı. Tekrar dene.")
        }
        .presentationDragIndicator(.visible)
    }
}
