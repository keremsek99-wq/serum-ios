import StoreKit
import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import CoreTransferable

/// Ilac, bildirim, stok, yedek, Saglik, uyari ve gizlilik.
struct SettingsView: View {
    @Bindable var medication: Medication
    /// Bugun'den sayfa olarak acildiginda ustte Kapat dugmesi gosterilir.
    var showsDismiss = false
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Reminders.hourKey) private var reminderHour = Reminders.defaultHour

    @Environment(\.modelContext) private var context
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @State private var showDrug = false
    @State private var showHealthPrompt = false
    @State private var healthOn = HealthBridge.isEnabled
    @State private var importFile = false
    @State private var exportURL: URL?
    @State private var notice: String?
    @State private var showPaywall = false
    @State private var showManageSubscriptions = false
    @State private var showAddDrug = false
    @State private var plusNote: String?
    @Query private var medications: [Medication]
    @Query private var doses: [DoseLog]
    @AppStorage(ActiveMedication.stampKey) private var activeStamp: Double = 0
    @ObservedObject private var plus = PlusEntitlement.shared
    @AppStorage(Currency.storageKey) private var currencyCode = Currency.TRY.rawValue

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("PROFİL")
                        .serumLabel()
                        .kerning(2)
                        .foregroundStyle(Theme.accent)
                    Spacer()
                    if showsDismiss {
                        Button("Kapat") { dismiss() }
                            .serumText(15, weight: .semibold)
                            .foregroundStyle(Theme.muted)
                            .frame(minHeight: 44)
                            .accessibilityIdentifier("profileClose")
                    }
                }
                .padding(.top, 20)

                // Tedavi karti: ilac, doz ve kayitlardan uc sayi.
                VStack(alignment: .leading, spacing: 12) {
                    Text("TEDAVİN")
                        .serumLabel(11)
                        .kerning(2)
                    Text(verbatim: "\(MedicationPreset.displayName(medication.name)) · \(DoseAmount.display(medication.doseText))")
                        .serumDisplay(34)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityLabel("Seçili ilaç \(medication.name)")
                    HStack(alignment: .top, spacing: 8) {
                        heroStat(value: "\(weeksOnTreatment)", label: String(localized: "hafta"))
                        heroStat(value: "\(ownDoseCount)", label: String(localized: "doz"))
                        heroStat(value: Weight.change(weights).map { Weight.kg($0, signed: true) } ?? "—", label: String(localized: "ilk tartıdan beri"))
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 24))
                .foregroundStyle(Theme.onAccent)

                // Dort grup: Ilac, Serum+, Veri, Hakkinda. Evre Bugun'deki evre satirindan,
                // stok Bugun'deki stok kutusundan acilir; burada tekrar edilmez.
                Text("İLAÇ")
                    .settingsHeader()
                ForEach(medications, id: \.persistentModelID) { item in
                    let isActive = item.persistentModelID == medication.persistentModelID
                    Button {
                        activeStamp = item.createdAt.timeIntervalSince1970
                    } label: {
                        HStack(spacing: 12) {
                            Text(item.name)
                                .serumText(16, weight: .semibold)
                            Spacer(minLength: 8)
                            Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(isActive ? Theme.accent : Theme.muted)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .contentShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("İlaç \(item.name)")
                    .accessibilityAddTraits(isActive ? .isSelected : [])
                }
                Button("İlacı değiştir") { showDrug = true }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityHint("İlaç listesini açar")
                Button("Başka ilaç ekle") { addDrug() }
                    .buttonStyle(SecondaryButtonStyle())

                Text("SERUM+")
                    .settingsHeader()
                Button(plus.isPremium ? String(localized: "Serum+ açık") : String(localized: "Serum+")) { openPlus() }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel("Serum artı")
                if let plusNote {
                    Text(plusNote).serumText(13).foregroundStyle(Theme.muted)
                }
                if plus.purchased {
                    // Abonelik veya omur boyu: iptal ve plan degisikligi App Store'un kendi ekraninda.
                    Button("Aboneliği yönet") { showManageSubscriptions = true }
                        .buttonStyle(SecondaryButtonStyle())
                }
                #if DEBUG
                Toggle("Serum+ deneme", isOn: Binding(
                    get: { UserDefaults.standard.bool(forKey: PlusEntitlement.debugKey) },
                    set: { UserDefaults.standard.set($0, forKey: PlusEntitlement.debugKey) }
                ))
                .serumText(14, weight: .semibold)
                .tint(Theme.accent)
                #endif

                Text("HATIRLATMA")
                    .settingsHeader()
                HStack {
                    Text("Doz günü bildirimi")
                        .serumText(16, weight: .semibold)
                    Spacer(minLength: 8)
                    Picker("Doz günü bildirimi", selection: $reminderHour) {
                        ForEach(Reminders.hourChoices, id: \.self) { hour in
                            Text(verbatim: Reminders.hourLabel(hour)).tag(hour)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.accent)
                    .accessibilityIdentifier("reminderHourPicker")
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityElement(children: .contain)

                Text("VERİ")
                    .settingsHeader()
                HStack {
                    Text("Para birimi")
                        .serumText(16, weight: .semibold)
                    Spacer(minLength: 8)
                    Picker("Para birimi", selection: $currencyCode) {
                        ForEach(Currency.allCases) { currency in
                            Text(currency.title()).tag(currency.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.accent)
                    .accessibilityIdentifier("currencyPicker")
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityElement(children: .contain)
                Text("Para birimi yalnızca gösterilen simgeyi değiştirir. Kur çevrimi yapılmaz: daha önce girdiğin tutarlar aynı sayıyla kalır (ör. TL olarak girilen 1.200 tutarı 1.200 olarak görünür).")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("currencyNote")

                Toggle("Apple Sağlık", isOn: $healthOn)
                    .serumText(16, weight: .semibold)
                    .tint(Theme.accent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityHint("Kilo okuma ve yazma. Kapalıyken Serum tek başına çalışır.")
                Text("Yalnızca kilo. Tahmini seviye Sağlık’a yazılmaz. Veri iCloud’a gitmez. İzin verilmezse uygulama normal çalışır.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)

                Button("Yedeği dışa aktar") { exportURL = writeExport() }
                    .buttonStyle(SecondaryButtonStyle())
                if let exportURL {
                    ShareLink(item: JSONFile(url: exportURL), preview: SharePreview("Serum yedeği")) {
                        Text("JSON paylaş")
                            .serumText(16, weight: .semibold)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(Theme.onAccent)
                    }
                }
                Button("Yedeği geri yükle") { importFile = true }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel("Yedeği geri yükle")

                Text("HAKKINDA")
                    .settingsHeader()
                Text(MedicalDisclaimer.banner)
                    .serumText(15)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(16)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityLabel("Tıbbi uyarı")

                Text("Gizlilik: hesap yok, izleme yok. Kayıtlar bu telefonda durur.")
                    .serumText(13)
                    .foregroundStyle(Theme.muted)
                Link("Serum’u puanla", destination: ReviewLinks.writeReview)
                    .serumText(15, weight: .semibold)
                    .foregroundStyle(Theme.accent)
                    .frame(minHeight: 44)
                Link("Gizlilik politikası", destination: LegalLinks.privacy())
                    .serumText(13, weight: .semibold)
                    .foregroundStyle(Theme.accent)
                Text("Serum \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                if let notice {
                    Text(notice)
                        .serumText(13)
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .onChange(of: reminderHour) {
            Reminders.sync(context: context)
        }
        .onChange(of: healthOn) {
            if healthOn {
                showHealthPrompt = true
            } else {
                HealthBridge.setEnabled(false)
            }
        }
        .sheet(isPresented: $showDrug) { MedicationChangeView(medication: medication) }
        .sheet(isPresented: $showPaywall) { PlusPaywallView(plus: plus) }
        .manageSubscriptionsSheet(isPresented: $showManageSubscriptions)
        .sheet(isPresented: $showAddDrug) {
            AddDrugView { created in
                activeStamp = created.timeIntervalSince1970
            }
        }
        .sheet(isPresented: $showHealthPrompt) {
            HealthPermissionView(enabled: $healthOn) {
                Task { await pullHealth() }
            }
        }
        .fileImporter(isPresented: $importFile, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            switch result {
            case .success(let url):
                let allowed = url.startAccessingSecurityScopedResource()
                defer { if allowed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url), BackupStore.restore(data, context: context) {
                    notice = String(localized: "Yedek geri yüklendi.")
                } else {
                    notice = String(localized: "Yedek okunamadı.")
                }
            case .failure:
                notice = String(localized: "Dosya seçilemedi.")
            }
        }
    }

    private var ownDoseCount: Int {
        doses.filter { $0.medicationName == medication.name }.count
    }

    /// Ilk doz kaydindan bugune gecen hafta sayisi (en az 1; kayit yoksa 0).
    private var weeksOnTreatment: Int {
        guard let first = doses.filter({ $0.medicationName == medication.name }).map(\.date).min() else { return 0 }
        let days = Calendar.current.dateComponents([.day], from: first, to: .now).day ?? 0
        return max(1, days / 7 + 1)
    }

    private func heroStat(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .serumDisplay(26)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(verbatim: label)
                .serumText(12, weight: .semibold)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func openPlus() {
        switch PlusGate.offer(hasLoggedDose: !doses.isEmpty, isPremium: plus.isPremium) {
        case .unlocked:
            plusNote = String(localized: "Serum+ açık.")
        case .waitForFirstDose:
            plusNote = String(localized: "Serum+ ilk doz kaydından sonra açılır.")
        case .paywall:
            showPaywall = true
        }
    }

    private func addDrug() {
        switch PlusGate.offer(hasLoggedDose: !doses.isEmpty, isPremium: plus.isPremium) {
        case .waitForFirstDose:
            plusNote = String(localized: "İkinci ilaç için önce bir doz kaydet.")
        case .paywall where !PlusGate.canAddDrug(existingCount: medications.count, isPremium: false):
            showPaywall = true
        default:
            if PlusGate.canAddDrug(existingCount: medications.count, isPremium: plus.isPremium) {
                showAddDrug = true
            } else {
                showPaywall = true
            }
        }
    }

    private func writeExport() -> URL? {
        guard let data = BackupCodec.json(from: BackupStore.make(context: context)) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("serum-yedek.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            notice = String(localized: "Yedek yazılamadı.")
            return nil
        }
    }

    private func pullHealth() async {
        let imported = await HealthBridge.importWeights(since: .distantPast)
        let fresh = HealthSync.newWeights(imported: imported, localDates: weights.map(\.date))
        for sample in fresh {
            context.insert(WeightEntry(date: sample.date, kg: sample.kg))
        }
        if !fresh.isEmpty {
            _ = context.saveReporting()
        }
    }
}

private extension View {
    /// Ayarlar grup basligi.
    func settingsHeader() -> some View {
        self
            .serumLabel(11)
            .kerning(2)
            .foregroundStyle(Theme.muted)
            .padding(.top, 14)
            .accessibilityAddTraits(.isHeader)
    }
}

struct HealthPermissionView: View {
    @Binding var enabled: Bool
    var onGranted: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("APPLE SAĞLIK")
                .serumLabel()
                .kerning(2)
                .foregroundStyle(Theme.accent)
                .padding(.top, 28)
            Text("Yalnızca kilo")
                .serumDisplay(40)
                .accessibilityAddTraits(.isHeader)
            Text("Serum, kilo kayıtlarını Apple Sağlık’tan okuyup grafiğe ekleyebilir ve senin Serum’a girdiğin kiloyu Sağlık’a yazabilir. Tahmini seviye yazılmaz. Veri reklam veya analiz için kullanılmaz ve iCloud’a gönderilmez. İzin vermezsen uygulama eksiksiz çalışır.")
                .serumText(15)
                .fixedSize(horizontal: false, vertical: true)
            if failed {
                Text("İzin verilmedi. Serum kayıtlara kendi içinde devam eder.")
                    .serumText(14)
                    .foregroundStyle(Theme.muted)
            }
            Button("İzin iste") {
                Task {
                    let ok = await HealthBridge.requestAccess()
                    HealthBridge.setEnabled(ok)
                    enabled = ok
                    failed = !ok
                    if ok {
                        onGranted()
                        dismiss()
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityLabel("Sağlık izni iste")
            Button("Vazgeç") {
                enabled = false
                HealthBridge.setEnabled(false)
                dismiss()
            }
            .buttonStyle(SecondaryButtonStyle())
            Spacer()
        }
        .padding(.horizontal, 24)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
    }
}

struct AddDrugView: View {
    var onCreate: (Date) -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var preset: MedicationPreset?
    @State private var customName = ""
    @State private var doseText = ""
    @State private var interval = 7
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("BAŞKA İLAÇ")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 28)
                MedicationPresetList(query: $query, preset: $preset)
                if preset?.isCustom == true {
                    TextField("Adı", text: $customName)
                        .textFieldStyle(SerumFieldStyle())
                    Stepper("Aralık \(interval) gün", value: $interval, in: 1...90)
                }
                TextField("Doz (örnek: 5 mg)", text: $doseText)
                    .textFieldStyle(SerumFieldStyle())
                Button("Kaydet") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Vazgeç") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .alert("Kaydedilemedi", isPresented: $failed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("İlaç diske yazılamadı.")
        }
    }

    private func save() {
        guard let preset else { return }
        guard let profile = MedicationEdit.profile(
            preset: preset,
            customName: customName,
            daily: false,
            intervalDays: preset.isCustom ? interval : nil
        ) else { return }
        let dose = doseText.trimmingCharacters(in: .whitespaces)
        guard !dose.isEmpty else { return }
        let medication = Medication(name: profile.name, doseText: dose, intervalDays: profile.intervalDays, halfLifeDays: profile.halfLifeDays)
        context.insert(medication)
        guard context.saveReporting() else {
            failed = true
            return
        }
        onCreate(medication.createdAt)
        dismiss()
    }
}

struct JSONFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            SentTransferredFile(file.url)
        }
    }
}
