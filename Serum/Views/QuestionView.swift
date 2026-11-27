import SwiftUI
import SwiftData

struct QuestionView: View {
    let question: DailyQuestion

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var picked: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("BUGÜNÜN SORUSU")
                .font(Theme.label())
                .kerning(2)
                .foregroundStyle(Theme.accent)
                .padding(.top, 32)
            Text(question.kicker)
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .padding(.top, 6)
            Text(question.text)
                .font(Theme.display(60))
                .padding(.top, 20)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                ForEach(question.options, id: \.self) { option in
                    let isOn = picked == option
                    Button {
                        guard picked == nil else { return }
                        picked = option
                        context.insert(DailyAnswer(questionID: question.id, answer: option))
                    } label: {
                        Text(option.uppercased(with: Locale(identifier: "tr_TR")))
                            .font(Theme.display(26))
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                            .padding(.horizontal, 20)
                            .background(isOn ? Theme.accent : Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(isOn ? Theme.accent : Theme.line, lineWidth: 2)
                            )
                            .foregroundStyle(isOn ? Theme.ground : Color.white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.top, 36)
            .sensoryFeedback(.selection, trigger: picked)

            Spacer()

            if picked != nil {
                Text("Kaydedildi. Bugünlük bu kadar.")
                    .font(Theme.display(28))
                Button("Kapat") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 14)
            } else {
                Text("Günde tek soru. Soru, son dozdan geçen güne göre değişir.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(.white)
        .presentationDragIndicator(.visible)
    }
}
