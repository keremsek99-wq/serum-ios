import SwiftUI
import SwiftData

/// Uc kisa ekran: ilac, doz ve baslangic, hatirlatma ve Saglik. Her adim atlanabilir.
struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @State private var page = 0
    @State private var query = ""
    @State private var preset: MedicationPreset?
    @State private var customName = ""
    @State private var customDaily = false
    @State private var customInterval = 7
    @State private var halfLifeText = ""
    @State private var doseText = ""
    @State private var recordLastDose = false
    @State private var lastDoseDate = Date.now
    @State private var wantHealth = false
    @State private var saveFailed = false

    private var profile: StoredMedicationProfile? {
        let chosen = preset ?? .diger
        let halfLife = Money.parse(halfLifeText)
        let name = chosen.isCustom && customName.trimmingCharacters(in: .whitespaces).isEmpty ? "İlaç" : customName
        return MedicationEdit.profile(
            preset: chosen,
            customName: chosen.isCustom ? name : customName,
            daily: customDaily,
            intervalDays: chosen.isCustom ? customInterval : nil,
            halfLifeDays: chosen.isCustom ? halfLife : nil
        )
    }

    private var trimmedDose: String {
        let text = doseText.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? "—" : text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("SERUM")
                    .serumDisplay(26)
                    .accessibilityAddTraits(.isHeader)
                    .kerning(3)
                Spacer()
                Text("\(page + 1)/3")
                    .serumLabel()
                    .foregroundStyle(Theme.muted)
            }
            Group {
                switch page {
                case 0: drugPage
                case 1: dosePage
                default: reminderPage
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Text(MedicalDisclaimer.banner)
                .serumText(13)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .accessibilityLabel(MedicalDisclaimer.banner)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Kurulum diske yazılamadı. Tekrar dene.")
        }
    }

    private var drugPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Ne kullanıyorsun?")
                .serumDisplay(40)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 12)
            ScrollView {
                MedicationPresetList(query: $query, preset: $preset)
                    .padding(.top, 12)
            }
            HStack(spacing: 10) {
                Button("Atla") { skipDrug() }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Devam") { page = 1 }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(preset == nil)
                    .opacity(preset == nil ? 0.4 : 1)
            }
            .padding(.top, 10)
        }
    }

    private var dosePage: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Doz ve başlangıç")
                .serumDisplay(40)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 12)
            if let preset {
                if preset.isCustom {
                    TextField("Adı", text: $customName)
                        .textFieldStyle(SerumFieldStyle())
                    Stepper("Aralık \(customInterval) gün", value: $customInterval, in: 1...90)
                        .serumText(14, weight: .semibold)
                    TextField("Yarılanma ömrü, gün (isteğe bağlı)", text: $halfLifeText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(SerumFieldStyle())
                        .accessibilityLabel("Yarılanma ömrü")
                }
                StrengthChips(strengths: preset.strengths, selected: doseText) { doseText = $0 }
            }
            TextField("Doz (örnek: 5 mg)", text: $doseText)
                .textFieldStyle(SerumFieldStyle())
                .accessibilityIdentifier("doseField")
            Toggle("Son dozu da kaydet", isOn: $recordLastDose)
                .serumText(14, weight: .semibold)
            if recordLastDose {
                DatePicker("Son doz", selection: $lastDoseDate, in: ...Date.now, displayedComponents: .date)
            }
            Spacer()
            HStack(spacing: 10) {
                Button("Atla") {
                    if doseText.trimmingCharacters(in: .whitespaces).isEmpty { doseText = "—" }
                    page = 2
                }
                .buttonStyle(SecondaryButtonStyle())
                Button("Devam") { page = 2 }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(doseText.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(doseText.trimmingCharacters(in: .whitespaces).isEmpty ? 0.4 : 1)
            }
        }
    }

    private var reminderPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hatırlatma")
                .serumDisplay(40)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 12)
            Text("Doz günü sabah 09:00’da haber verilir. İstersen Apple Sağlık’tan kilonu da okuruz. İkisi de sonra Ayarlar’dan kapatılır.")
                .serumText(15)
                .foregroundStyle(Theme.ink.opacity(0.85))
            Toggle("Apple Sağlık’tan kilo", isOn: $wantHealth)
                .serumText(14, weight: .semibold)
                .accessibilityLabel("Apple Sağlık")
            Spacer()
            Button("Atla") { finish(askHealth: false) }
                .buttonStyle(SecondaryButtonStyle())
            Button("Çekirdeği başlat") { finish(askHealth: wantHealth) }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    private func skipDrug() {
        if preset == nil {
            preset = .diger
            customName = "İlaç"
        }
        page = 1
    }

    private func finish(askHealth: Bool) {
        guard let profile else { return }
        let medication = Medication(
            name: profile.name,
            doseText: trimmedDose,
            intervalDays: profile.intervalDays,
            halfLifeDays: profile.halfLifeDays
        )
        context.insert(medication)
        if recordLastDose {
            context.insert(DoseLog(date: lastDoseDate, medicationName: profile.name, doseText: trimmedDose))
        }
        guard context.saveReporting() else {
            saveFailed = true
            return
        }
        UserDefaults.standard.set(medication.createdAt.timeIntervalSince1970, forKey: ActiveMedication.stampKey)
        if askHealth {
            Task { _ = await HealthBridge.requestAccess() }
        }
    }
}
