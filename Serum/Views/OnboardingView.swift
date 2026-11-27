import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @State private var preset: MedicationPreset?
    @State private var customName = ""
    @State private var doseText = ""
    @State private var saveFailed = false

    private var name: String {
        guard let preset else { return "" }
        return preset.halfLifeDays == nil ? customName.trimmingCharacters(in: .whitespaces) : preset.title
    }

    private var isReady: Bool {
        !name.isEmpty && !doseText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SERUM")
                .font(Theme.display(26))
                .kerning(3)

            Text("Ne kullanıyorsun?")
                .font(Theme.display(52))
                .padding(.top, 40)

            VStack(spacing: 10) {
                ForEach(MedicationPreset.all) { item in
                    let isOn = preset == item
                    Button {
                        preset = item
                    } label: {
                        Text(item.title.uppercased(with: Locale(identifier: "tr_TR")))
                            .font(Theme.display(26))
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                            .padding(.horizontal, 20)
                            .background(isOn ? Theme.accent : Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(isOn ? Theme.ground : Color.white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.top, 24)

            if let preset {
                VStack(spacing: 10) {
                    if preset.halfLifeDays == nil {
                        TextField("Adı", text: $customName)
                            .textFieldStyle(SerumFieldStyle())
                    }
                    TextField("Doz (örnek: 5 mg)", text: $doseText)
                        .textFieldStyle(SerumFieldStyle())
                        .accessibilityIdentifier("doseField")
                }
                .padding(.top, 16)
            }

            Spacer()

            Text("Hesap yok. Veri bu telefonda kalır. Serum doz önermez, yalnızca girdiğini kaydeder.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)

            Button("Çekirdeği başlat") {
                guard let preset, isReady else { return }
                context.insert(
                    Medication(
                        name: name,
                        doseText: doseText.trimmingCharacters(in: .whitespaces),
                        intervalDays: preset.intervalDays,
                        halfLifeDays: preset.halfLifeDays
                    )
                )
                if !context.saveReporting() { saveFailed = true }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!isReady)
            .opacity(isReady ? 1 : 0.4)
            .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(.white)
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Kurulum diske yazılamadı. Tekrar dene.")
        }
    }
}

private struct SerumFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .font(.system(size: 16))
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}
