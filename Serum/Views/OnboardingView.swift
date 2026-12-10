import SwiftUI
import SwiftData

/// Uc kisa ekran: ilac, doz ve baslangic, hatirlatma ve Saglik. Her adim atlanabilir.
struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @State private var page = 0
    /// Ilk ekran cekirdegi anlatir; "Ilacini sec" ile kuruluma gecilir.
    @State private var started = false
    @State private var showAllDrugs = false
    /// Son doz kac gun once yapildi. nil: henuz baslamadi, kayit acilmaz.
    @State private var lastDoseDaysAgo: Int?
    @AppStorage(Reminders.hourKey) private var reminderHour = Reminders.defaultHour
    /// Kullanici secmediyse ilacin ve bolgenin varsayilani (Turkiye'de Mounjaro flakon).
    @State private var unitChoice: String?

    private var stockUnit: String { unitChoice ?? StockUnit.defaultUnit(preset: preset) }
    @State private var query = ""
    @State private var preset: MedicationPreset?
    @State private var customName = ""
    @State private var customDaily = false
    @State private var customInterval = 7
    @State private var halfLifeText = ""
    @State private var doseText = ""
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
        if started {
            setup
        } else {
            intro
        }
    }

    /// Cekirdegin ne anlattigini uc satirda soyler.
    private var intro: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            Text("SERUM")
                .serumDisplay(26)
                .accessibilityAddTraits(.isHeader)
                .kerning(3)
            CoreView(level: 0.85, ringProgress: 0.6, canLog: false, size: 200, label: "", hint: "", onLog: {})
                .frame(maxWidth: .infinity)
                .padding(.top, 16)
                .accessibilityHidden(true)
            Text("Tek bir çekirdek. Hepsi bu.")
                .serumDisplay(40)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 18)
            VStack(alignment: .leading, spacing: 14) {
                introRow("1", title: String(localized: "Parlaklık"), detail: String(localized: "Vücuttaki tahmini ilaç seviyesi. Doz gününe yaklaştıkça söner."))
                introRow("2", title: String(localized: "Halka"), detail: String(localized: "Sonraki doza kalan süre."))
                introRow("3", title: String(localized: "Basılı tut"), detail: String(localized: "Doz günü çekirdeğe 1 saniye bas. Kayıt bu kadar."))
            }
            .padding(.top, 16)
            Button("İlacını seç") { started = true }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 20)
            Text(MedicalDisclaimer.banner)
                .serumText(12)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
    }

    private func introRow(_ number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(verbatim: number)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 30, height: 30)
                .background(Theme.accentFill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .serumText(16, weight: .semibold)
                Text(verbatim: detail)
                    .serumText(13)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var setup: some View {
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

    /// En cok kullanilan alti ilac tek dokunusla; gerisi arama listesinde.
    private static let popularIDs = ["mounjaro", "ozempic", "wegovy", "zepbound", "saxenda", "trulicity"]

    private var popular: [MedicationPreset] {
        OnboardingView.popularIDs.compactMap { id in MedicationPreset.all.first { $0.id == id } }
    }

    private var drugPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Ne kullanıyorsun?")
                .serumDisplay(40)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 12)
            ScrollView {
                if showAllDrugs {
                    MedicationPresetList(query: $query, preset: $preset)
                        .padding(.top, 12)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(popular) { item in
                            popularButton(item)
                        }
                    }
                    .padding(.top, 12)
                    Button("Başka ilaç ara") { showAllDrugs = true }
                        .buttonStyle(SecondaryButtonStyle())
                        .padding(.top, 8)
                        .accessibilityIdentifier("allDrugs")
                }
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

    private func popularButton(_ item: MedicationPreset) -> some View {
        let isOn = preset == item
        let label = MedicationPreset.displayName(item.title).uppercased(with: .current)
        return Button {
            preset = item
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: label)
                    .serumDisplay(22)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(verbatim: item.detail)
                    .serumText(12)
                    .foregroundStyle(isOn ? Theme.onAccent.opacity(0.75) : Theme.muted)
                    .lineLimit(2)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .background(isOn ? Theme.accentFill : Theme.surface, in: RoundedRectangle(cornerRadius: 16))
            .foregroundStyle(isOn ? Theme.onAccent : Theme.ink)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var dosePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Hangi doz?")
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
                    if !preset.strengths.isEmpty {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            ForEach(preset.strengths, id: \.self) { strength in
                                choiceChip(DoseAmount.display(strength), isOn: doseText == strength) { doseText = strength }
                            }
                        }
                    }
                }
                TextField("Doz (örnek: 5 mg)", text: $doseText)
                    .textFieldStyle(SerumFieldStyle())
                    .accessibilityIdentifier("doseField")
                Text("Serum doz önermez. Doktorunun verdiği dozu seç.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)

                if preset?.route != .oral {
                    Text("Kalem mi, flakon mu?")
                        .serumDisplay(28)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                    HStack(spacing: 8) {
                        choiceChip(String(localized: "Kalem"), isOn: stockUnit == StockUnit.pen) { unitChoice = StockUnit.pen }
                        choiceChip(String(localized: "Flakon"), isOn: stockUnit == StockUnit.vial) { unitChoice = StockUnit.vial }
                    }
                    Text("Stok ve hatırlatmalar buna göre sayılır. Sonra Stok ekranından değiştirebilirsin.")
                        .serumText(12)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("Son dozu ne zaman yaptın?")
                    .serumDisplay(28)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    choiceChip(String(localized: "Bugün"), isOn: lastDoseDaysAgo == 0) { lastDoseDaysAgo = 0 }
                    choiceChip(String(localized: "Dün"), isOn: lastDoseDaysAgo == 1) { lastDoseDaysAgo = 1 }
                    choiceChip(String(localized: "2 gün önce"), isOn: lastDoseDaysAgo == 2) { lastDoseDaysAgo = 2 }
                    choiceChip(String(localized: "Henüz başlamadım"), isOn: lastDoseDaysAgo == nil) { lastDoseDaysAgo = nil }
                }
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
                .padding(.top, 8)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func choiceChip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .serumText(15, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(isOn ? Theme.accentFill : Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                .foregroundStyle(isOn ? Theme.onAccent : Theme.ink)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var reminderPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Doz günü haber verelim mi?")
                .serumDisplay(40)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            // Bildirimin ornek gorunumu.
            HStack(spacing: 12) {
                Circle()
                    .fill(Theme.accentFill)
                    .frame(width: 22, height: 22)
                    .frame(width: 40, height: 40)
                    .background(Theme.ground, in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Doz günü")
                        .serumText(14, weight: .semibold)
                    Text("Hazırsın. Çekirdeğe basılı tutup kaydet.")
                        .serumText(13)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
            .accessibilityElement(children: .combine)

            Text("SAAT")
                .serumLabel(11)
                .kerning(2)
                .foregroundStyle(Theme.muted)
                .padding(.top, 6)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach([8, 9, 12, 20], id: \.self) { hour in
                    choiceChip(Reminders.hourLabel(hour), isOn: reminderHour == hour) { reminderHour = hour }
                }
            }
            Text("Saati ve Apple Sağlık bağlantısını sonra Profil’den değiştirebilirsin.")
                .serumText(13)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Çekirdeği başlat") { finish(askNotifications: true) }
                .buttonStyle(PrimaryButtonStyle())
            Button("Atla") { finish(askNotifications: false) }
                .buttonStyle(SecondaryButtonStyle())
        }
    }

    private func skipDrug() {
        if preset == nil {
            preset = .diger
            customName = "İlaç"
        }
        page = 1
    }

    private func finish(askNotifications: Bool) {
        guard let profile else { return }
        let medication = Medication(
            name: profile.name,
            doseText: trimmedDose,
            intervalDays: profile.intervalDays,
            halfLifeDays: profile.halfLifeDays
        )
        context.insert(medication)
        if preset?.route != .oral {
            StockUnit.set(stockUnit, for: profile.name)
        }
        if let daysAgo = lastDoseDaysAgo {
            let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
            context.insert(DoseLog(date: date, medicationName: profile.name, doseText: trimmedDose))
        }
        guard context.saveReporting() else {
            saveFailed = true
            return
        }
        UserDefaults.standard.set(medication.createdAt.timeIntervalSince1970, forKey: ActiveMedication.stampKey)
        // Bildirim izni burada sorulur; "Atla" secilirse ilk doz kaydinda sorulur.
        if askNotifications {
            Reminders.sync(context: context)
        }
    }
}
