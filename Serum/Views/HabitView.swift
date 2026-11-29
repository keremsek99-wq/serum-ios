import SwiftUI
import SwiftData

/// Gunluk su bardagi ve protein isareti. Gunde tek kayit.
struct HabitView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DailyHabit.date) private var habits: [DailyHabit]
    @State private var glasses = 0
    @State private var protein = false
    @State private var saveFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("SU VE PROTEİN")
                .serumLabel()
                .kerning(2)
                .foregroundStyle(Theme.accent)
                .padding(.top, 28)
            Text("Bugün")
                .serumDisplay(40)
                .accessibilityAddTraits(.isHeader)

            Stepper("Su: \(glasses) bardak", value: $glasses, in: 0...20)
                .serumText(16, weight: .semibold)
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityLabel("Su bardak sayısı")
                .accessibilityValue("\(glasses)")

            Toggle("Protein alındı", isOn: $protein)
                .serumText(16, weight: .semibold)
                .tint(Theme.accent)
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))

            Text("Hedef yok. Yalnızca bugün işaretlediğini tutar. Tıbbi tavsiye değildir.")
                .serumText(12)
                .foregroundStyle(Theme.muted)

            Button("Kaydet") { save() }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("saveHabit")
            Button("Kapat") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
            Spacer()
        }
        .padding(.horizontal, 24)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .presentationDragIndicator(.visible)
        .onAppear {
            if let index = HabitDay.sameDayIndex(in: habits.map(\.date), on: .now), habits.indices.contains(index) {
                glasses = habits[index].waterGlasses
                protein = habits[index].proteinMarked
            }
        }
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("İşaret diske yazılamadı. Tekrar dene.")
        }
    }

    private func save() {
        if let index = HabitDay.sameDayIndex(in: habits.map(\.date), on: .now), habits.indices.contains(index) {
            habits[index].waterGlasses = glasses
            habits[index].proteinMarked = protein
            habits[index].date = .now
        } else {
            context.insert(DailyHabit(waterGlasses: glasses, proteinMarked: protein))
        }
        if !context.saveReporting() { saveFailed = true } else { dismiss() }
    }
}
