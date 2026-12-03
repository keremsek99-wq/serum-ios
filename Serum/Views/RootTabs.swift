import SwiftUI
import SwiftData

/// Uc yer: Bugun, ortada tek "Ekle" dugmesi ve Yolculuk. Ayarlar Bugun'deki profil sayfasinda.
struct RootTabs: View {
    let medication: Medication
    /// "-startTab 1|2": ekran goruntusu icin Yolculuk ile acilir. 3 (eski Ayarlar) Bugun'de profil sayfasini acar.
    @State private var tab: Int = {
        let start = UserDefaults.standard.integer(forKey: "startTab")
        return (start == 1 || start == 2) ? 1 : 0
    }()
    @State private var showAdd = false
    @State private var pendingAdd: AddAction?
    @State private var activeAdd: AddAction?

    var body: some View {
        Group {
            if tab == 1 {
                TrackView(medication: medication)
            } else {
                HomeView(medication: medication)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // GECICI TANI: "-homeProbe t" alt cubugu gizler.
            if !(UserDefaults.standard.string(forKey: "homeProbe") ?? "").contains("t") { bar }
        }
        .background(Theme.ground.ignoresSafeArea())
        // Secilen kayit sayfasi, "Ekle" sayfasi kapandiktan sonra acilir.
        .sheet(isPresented: $showAdd, onDismiss: {
            activeAdd = pendingAdd
            pendingAdd = nil
        }) {
            AddSheet { action in
                pendingAdd = action
                showAdd = false
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $activeAdd) { action in
            switch action {
            case .weight:
                QuestionView(question: QuestionPicker.weight, recordsDailyAnswer: false)
            case .symptom:
                SymptomView()
            case .pastDose:
                PastDoseView(medication: medication)
            case .box:
                CostView(medication: medication)
            }
        }
    }

    private var bar: some View {
        HStack(alignment: .center) {
            tabButton(String(localized: "Bugün"), symbol: "circle.circle", index: 0)
            Spacer(minLength: 8)
            Button {
                showAdd = true
            } label: {
                Image(systemName: "plus")
                    .serumText(24, weight: .bold)
                    .foregroundStyle(Theme.onAccent)
                    .padding(12)
                    .frame(minWidth: 56, minHeight: 56)
                    .background(Theme.accentFill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ekle")
            .accessibilityIdentifier("addMenu")
            Spacer(minLength: 8)
            tabButton(String(localized: "Yolculuk"), symbol: "chart.xyaxis.line", index: 1)
        }
        .padding(.horizontal, 36)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(Theme.ground.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Theme.line.frame(height: 1) }
    }

    private func tabButton(_ title: String, symbol: String, index: Int) -> some View {
        let isOn = tab == index
        return Button {
            tab = index
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .serumText(20, weight: .semibold)
                Text(verbatim: title)
                    .serumText(12, weight: .semibold)
                    .lineLimit(1)
                    .fixedSize()
            }
            .foregroundStyle(isOn ? Theme.ink : Theme.muted)
            .frame(minWidth: 76, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// "Ekle" sayfasindan acilabilen kayitlar.
enum AddAction: String, Identifiable {
    case weight, symptom, pastDose, box

    var id: String { rawValue }
}

/// Tek soru: ne ekleyeceksin? Dort buyuk kutu.
struct AddSheet: View {
    let onPick: (AddAction) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Ne ekleyeceksin?")
                    .serumDisplay(36)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 28)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    tile(.weight, symbol: "scalemass", title: String(localized: "Kilo"), detail: String(localized: "Bugünkü tartın"), label: String(localized: "Kilo ekle"))
                    tile(.symptom, symbol: "exclamationmark.triangle", title: String(localized: "Yan etki"), detail: String(localized: "Bulantı, yorgunluk, diğer"), label: String(localized: "Yan etki"))
                    tile(.pastDose, symbol: "clock.arrow.circlepath", title: String(localized: "Geçmiş doz"), detail: String(localized: "Kaydetmeyi unuttuğun doz"), label: String(localized: "Geçmiş doz"))
                    tile(.box, symbol: "shippingbox", title: String(localized: "Yeni kutu"), detail: String(localized: "Aldığın kutu ve fiyatı"), label: String(localized: "Yeni kutu"))
                }
                Button("Vazgeç") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .presentationDragIndicator(.visible)
    }

    private func tile(_ action: AddAction, symbol: String, title: String, detail: String, label: String) -> some View {
        Button {
            onPick(action)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                Text(verbatim: title)
                    .serumDisplay(24)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(verbatim: detail)
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 116, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }
}

/// Kaydetmeyi unuttugun doz: tarihini sec, o gunun dozuyla kaydedilir.
struct PastDoseView: View {
    let medication: Medication

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DoseLog.date, order: .reverse) private var doses: [DoseLog]
    @State private var date = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
    @State private var saveFailed = false

    private var alreadyLogged: Bool {
        doses.contains { $0.medicationName == medication.name && Calendar.current.isDate($0.date, inSameDayAs: date) }
    }

    private var doseText: String { medication.doseText(on: date) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("GEÇMİŞ DOZ")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 28)
                Text("Hangi gün yaptın?")
                    .serumDisplay(36)
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                DatePicker("Doz tarihi", selection: $date, in: ...Date.now, displayedComponents: .date)
                    .serumText(16, weight: .semibold)
                    .tint(Theme.accent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityIdentifier("pastDoseDate")
                Text(verbatim: "\(MedicationPreset.displayName(medication.name)) · \(DoseAmount.display(doseText))")
                    .serumText(15, weight: .semibold)
                Text(alreadyLogged ? String(localized: "Bu güne zaten bir doz kaydı var.") : String(localized: "Serum doz önermez. O gün geçerli olan doz metniyle kaydedilir."))
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Dozu kaydet") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(alreadyLogged)
                    .opacity(alreadyLogged ? 0.4 : 1)
                    .accessibilityIdentifier("savePastDose")
                Button("Vazgeç") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .presentationDragIndicator(.visible)
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Kayıt diske yazılamadı. Tekrar dene.")
        }
    }

    private func save() {
        guard !alreadyLogged else { return }
        context.insert(DoseLog(date: date, medicationName: medication.name, doseText: doseText))
        guard context.saveReporting() else {
            saveFailed = true
            return
        }
        Reminders.sync(context: context)
        SnapshotSync.republish(
            context: context,
            activeStamp: UserDefaults.standard.double(forKey: ActiveMedication.stampKey),
            canLogFromWidget: PlusEntitlement.shared.isPremium
        )
        dismiss()
    }
}
