import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @State private var query = ""
    @State private var preset: MedicationPreset?
    @State private var customName = ""
    @State private var customDaily = false
    @State private var customInterval = 7
    @State private var halfLifeText = ""
    @State private var doseText = ""
    @State private var saveFailed = false

    private var profile: StoredMedicationProfile? {
        guard let preset else { return nil }
        let halfLife = Money.parse(halfLifeText)
        return MedicationEdit.profile(
            preset: preset,
            customName: customName,
            daily: customDaily,
            intervalDays: preset.isCustom ? customInterval : nil,
            halfLifeDays: preset.isCustom ? halfLife : nil
        )
    }

    private var trimmedDose: String { doseText.trimmingCharacters(in: .whitespaces) }
    private var isReady: Bool { profile != nil && !trimmedDose.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SERUM")
                .font(Theme.display(26))
                .kerning(3)

            Text("Ne kullanıyorsun?")
                .font(Theme.display(40))
                .padding(.top, 16)

            ScrollView {
                MedicationPresetList(query: $query, preset: $preset)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
            }

            if let preset {
                VStack(alignment: .leading, spacing: 10) {
                    if preset.isCustom {
                        TextField("Adı", text: $customName)
                            .textFieldStyle(SerumFieldStyle())
                        Stepper("Aralık \(customInterval) gün", value: $customInterval, in: 1...90)
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        TextField("Yarılanma ömrü, gün (isteğe bağlı)", text: $halfLifeText)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(SerumFieldStyle())
                            .accessibilityLabel("Yarılanma ömrü")
                    }
                    StrengthChips(strengths: preset.strengths, selected: trimmedDose) { doseText = $0 }
                    TextField("Doz (örnek: 5 mg)", text: $doseText)
                        .textFieldStyle(SerumFieldStyle())
                        .accessibilityIdentifier("doseField")
                }
                .padding(.top, 10)
            }

            Text(MedicalDisclaimer.banner)
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .padding(.top, 10)

            Button("Çekirdeği başlat") { start() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!isReady)
                .opacity(isReady ? 1 : 0.4)
                .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(.white)
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Kurulum diske yazılamadı. Tekrar dene.")
        }
    }

    private func start() {
        guard let profile, isReady else { return }
        context.insert(
            Medication(
                name: profile.name,
                doseText: trimmedDose,
                intervalDays: profile.intervalDays,
                halfLifeDays: profile.halfLifeDays
            )
        )
        if !context.saveReporting() { saveFailed = true }
    }
}
