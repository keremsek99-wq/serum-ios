import SwiftUI
import SwiftData

struct PhaseView: View {
    @Bindable var medication: Medication
    let phase: Phase

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var newDose = ""
    @State private var showMedication = false
    @State private var saveFailed = false

    private var trimmedDose: String { newDose.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [phase.colors.highlight, phase.colors.main, phase.colors.shade],
                            center: UnitPoint(x: 0.36, y: 0.30),
                            startRadius: 0,
                            endRadius: 110
                        )
                    )
                    .frame(width: 108, height: 108)
                    .shadow(color: phase.colors.main.opacity(0.4), radius: 40)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                    .accessibilityHidden(true)

                Text(phase.kicker)
                    .font(Theme.label())
                    .kerning(2)
                    .foregroundStyle(phase.label)
                    .padding(.top, 28)
                Text(phase.title)
                    .font(Theme.display(56))
                    .padding(.top, 4)
                Text(phase.summary)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink.opacity(0.85))
                    .padding(.top, 10)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    ForEach(Phase.allCases) { item in
                        VStack(alignment: .leading, spacing: 14) {
                            Circle()
                                .fill(item.colors.main)
                                .frame(width: 14, height: 14)
                            Text(item.shortTitle)
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(item == phase ? item.colors.main : Theme.line, lineWidth: 2)
                        )
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(item == phase ? .isSelected : [])
                    }
                }
                .padding(.top, 22)

                Toggle("Denge evresi", isOn: $medication.isMaintenance)
                    .font(.system(size: 14, weight: .semibold))
                    .tint(Phase.balance.colors.main)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.top, 18)
                Text("Hedef kiloya ulaştıysan veya doktorun idame dedi ise aç. Diğer evreler kayıtlarından kendiliğinden belirlenir.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)

                Text("DOZ")
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 24)
                Text("Şu anki doz: \(DoseAmount.display(medication.doseText))")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.top, 6)
                TextField("Yeni doz (örnek: 7,5 mg)", text: $newDose)
                    .font(.system(size: 16))
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityIdentifier("newDoseField")
                    .padding(.top, 10)
                Button("Dozu güncelle") {
                    guard !trimmedDose.isEmpty else { return }
                    medication.adoptDose(trimmedDose)
                    if context.saveReporting() {
                        newDose = ""
                    } else {
                        saveFailed = true
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(trimmedDose.isEmpty)
                .opacity(trimmedDose.isEmpty ? 0.4 : 1)
                .padding(.top, 10)
                Text("Serum doz önermez. Doktorunun söylediği dozu yaz. Bugünden sonraki kayıtlar bu dozla tutulur. Dün yaptım, değişiklikten önceki dozu kullanır.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)

                Button("İlacı değiştir") { showMedication = true }
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, 14)

                Button("Kapat") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, 18)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showMedication) {
            MedicationChangeView(medication: medication)
        }
        .onChange(of: medication.isMaintenance) {
            if context.hasChanges, !context.saveReporting() {
                saveFailed = true
            }
        }
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Değişiklik diske yazılamadı. Tekrar dene.")
        }
    }
}
