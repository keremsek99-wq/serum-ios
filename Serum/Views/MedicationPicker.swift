import SwiftUI
import SwiftData

struct SerumFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .font(.system(size: 16))
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}

/// Molekule gore gruplu, aranabilir ilac listesi.
struct MedicationPresetList: View {
    @Binding var query: String
    @Binding var preset: MedicationPreset?

    private var groups: [MedicationGroup] { MedicationPreset.grouped(matching: query) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("İlaç veya molekül ara", text: $query)
                .textFieldStyle(SerumFieldStyle())
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityLabel("İlaç ara")
                .accessibilityIdentifier("medicationSearch")

            if groups.isEmpty {
                Text("Eşleşen ilaç yok.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
            }

            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text(group.molecule.uppercased(with: Locale(identifier: "tr_TR")))
                        .font(Theme.label(11))
                        .kerning(1)
                        .foregroundStyle(Theme.muted)
                    ForEach(group.presets) { item in
                        presetButton(item)
                    }
                }
            }
        }
    }

    private func presetButton(_ item: MedicationPreset) -> some View {
        let isOn = preset == item
        let label = item.title.uppercased(with: Locale(identifier: "tr_TR"))
        return Button {
            preset = item
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(Theme.display(22))
                Text(item.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(isOn ? Theme.ground.opacity(0.75) : Theme.muted)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(isOn ? Theme.accent : Theme.surface, in: RoundedRectangle(cornerRadius: 16))
            .foregroundStyle(isOn ? Theme.ground : Color.white)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct StrengthChips: View {
    let strengths: [String]
    let selected: String
    let onSelect: (String) -> Void

    var body: some View {
        if !strengths.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(strengths, id: \.self) { strength in
                        let isOn = selected == strength
                        Button(strength) { onSelect(strength) }
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(isOn ? Theme.accent : Theme.surface, in: Capsule())
                            .overlay(Capsule().stroke(isOn ? Theme.accent : Theme.line, lineWidth: 1))
                            .foregroundStyle(isOn ? Theme.ground : Color.white)
                            .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
            }
        }
    }
}

/// Evre ekranindan ilac degistirme. Eski doz kayitlari durur.
struct MedicationChangeView: View {
    @Bindable var medication: Medication

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var preset: MedicationPreset?
    @State private var customName = ""
    @State private var customDaily = false
    @State private var saveFailed = false

    private var draftProfile: StoredMedicationProfile? {
        guard let preset else { return nil }
        return MedicationEdit.profile(preset: preset, customName: customName, daily: customDaily)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("İLAÇ")
                    .font(Theme.label())
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 28)
                Text("Şu an: \(medication.name)")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)

                MedicationPresetList(query: $query, preset: $preset)

                if let preset, preset.isCustom {
                    TextField("Adı", text: $customName)
                        .textFieldStyle(SerumFieldStyle())
                    Toggle("Her gün", isOn: $customDaily)
                        .font(.system(size: 14, weight: .semibold))
                        .tint(Theme.accent)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                }

                if let preset, !preset.scheduleHint.isEmpty {
                    Text(preset.scheduleHint)
                        .serumText(12)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let preset, let plan = TitrationPlan.upcoming(
                    presetID: preset.id,
                    currentDose: medication.doseText,
                    startedAt: medication.doseTextChangedAt ?? medication.createdAt
                ) {
                    Text(plan.waiting
                         ? "Tipik sonraki basamak \(plan.nextStrength), en erken \(plan.minimumDays) gün. Öneri değildir."
                         : "Tipik bekleme dolmuş olabilir: \(plan.nextStrength). Öneri değildir.")
                        .serumText(12)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let preset, !preset.strengths.isEmpty {
                    Text("Tipik dozlar. Dokunursan bugünkü doz metni güncellenir. Serum doz önermez.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                    StrengthChips(strengths: preset.strengths, selected: medication.doseText) { strength in
                        medication.adoptDose(strength)
                        if !context.saveReporting() { saveFailed = true }
                    }
                }

                Text("Seviye tahmini, tıbbi ölçüm değildir. Geçmiş doz kayıtlarının adı değişmez.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)

                Button("Bu ilacı kullan") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(draftProfile == nil)
                    .opacity(draftProfile == nil ? 0.4 : 1)

                Button("Vazgeç") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(.white)
        .presentationDragIndicator(.visible)
        .onAppear {
            let draft = MedicationEdit.resolved(storedName: medication.name, intervalDays: medication.intervalDays)
            preset = draft.preset
            customName = draft.customName
            customDaily = draft.daily
        }
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("İlaç diske yazılamadı. Tekrar dene.")
        }
    }

    private func save() {
        guard let profile = draftProfile else { return }
        medication.adoptMedication(name: profile.name, halfLifeDays: profile.halfLifeDays, intervalDays: profile.intervalDays)
        guard context.saveReporting() else {
            saveFailed = true
            return
        }
        Reminders.sync(context: context)
        dismiss()
    }
}
