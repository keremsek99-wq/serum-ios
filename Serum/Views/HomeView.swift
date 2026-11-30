import SwiftUI
import SwiftData
import UIKit

struct HomeView: View {
    let medication: Medication

    @Environment(\.modelContext) private var context
    @Query(sort: \DoseLog.date, order: .reverse) private var doses: [DoseLog]
    @Query(sort: \DailyAnswer.date, order: .reverse) private var answers: [DailyAnswer]

    @Query(sort: \SupplyBox.date) private var boxes: [SupplyBox]
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @Query(sort: \DoseSite.date, order: .reverse) private var sites: [DoseSite]

    @State private var showQuestion = false
    @State private var showCost = false
    @State private var showDossier = false
    @State private var showPhase = false
    @State private var showRecords = false
    @State private var showLevelInfo = false
    @State private var showSites = false
    @State private var siteChoice = ""
    @State private var confirmYesterday = false
    @State private var saveFailed = false
    /// Bu oturumda son kaydedilen doz; "Geri al" icin tutulur.
    @State private var lastLogged: DoseLog?
    /// Ekranin "simdi" bildigi an. Gun degisince ve uygulama one gelince yenilenir.
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase

    private var ownDoses: [DoseLog] { doses.filter { $0.medicationName == medication.name } }

    private var phase: Phase {
        Phase.current(doseCount: ownDoses.count, weights: weights, isMaintenance: medication.isMaintenance, now: now)
    }
    @State private var showChapter = false
    @State private var showWeight = false
    @State private var showSymptom = false
    @State private var showHabits = false
    /// Yalnizca "-openSheet paywall" ile: Serum+ satin alma inceleme ekran goruntusu.
    @State private var showPaywall = false
    @EnvironmentObject private var plus: PlusEntitlement

    private var calendar: Calendar { .current }
    private var lastDose: Date? { ownDoses.first?.date }

    private var nextDose: Date? {
        LateDose.effectiveNext(lastDose: lastDose, intervalDays: medication.intervalDays, name: medication.name, calendar: calendar)
    }

    private var isDoseDay: Bool {
        guard let nextDose else { return true }
        return now >= nextDose
    }

    private var daysLeft: Int {
        guard let nextDose else { return 0 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: nextDose).day ?? 0
        return max(0, days)
    }

    private var daysSinceDose: Int? {
        guard let lastDose else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: lastDose), to: calendar.startOfDay(for: now)).day
    }

    private var level: Double? {
        guard let halfLife = medication.halfLifeDays else { return nil }
        let reference = medication.doseMg ?? DoseAmount.milligrams(from: medication.doseText) ?? 1
        let entries = ownDoses.map { dose in
            (date: dose.date, milligrams: dose.doseMg ?? DoseAmount.milligrams(from: dose.doseText) ?? reference)
        }
        return LevelEstimator.level(
            entries: entries,
            halfLifeDays: halfLife,
            intervalDays: Double(medication.intervalDays),
            referenceMilligrams: reference,
            at: now
        )
    }

    private var ringProgress: Double {
        guard medication.intervalDays > 0 else { return 0 }
        return Double(daysLeft) / Double(medication.intervalDays)
    }

    private var answeredToday: Bool {
        guard let last = answers.first else { return false }
        return calendar.isDate(last.date, inSameDayAs: now)
    }

    private var phaseLine: String {
        "\(phase.kicker) · \(MedicationPreset.displayName(medication.name)) · \(DoseAmount.display(medication.doseText))"
    }

    private var showsSiteControl: Bool {
        isDoseDay && MedicationPreset.matching(name: medication.name)?.route != .oral
    }

    private var ownBoxes: [SupplyBox] {
        boxes.filter { $0.medicationName.isEmpty || $0.medicationName == medication.name }
    }

    private var stockSlots: Int? {
        Stock.remaining(boxes: ownBoxes, doses: ownDoses, medicationName: medication.name)
    }

    private var stockLabel: String {
        Stock.label(remaining: stockSlots, boxes: ownBoxes)
    }

    private var showLateBanner: Bool { daysLate >= 1 }

    private var daysLate: Int {
        guard let due = nextDose else { return 0 }
        let days = calendar.dateComponents([.day], from: due, to: calendar.startOfDay(for: now)).day ?? 0
        return max(0, days)
    }

    private var headline: String {
        if isDoseDay { return String(localized: "Doz günü. Hazırsın.") }
        if medication.intervalDays <= 1 { return String(localized: "Yarın doz günü.") }
        if daysLeft <= 2 { return String(localized: "Seviye düşüyor. \(daysLeft)\u{00A0}gün\u{00A0}kaldı.") }
        return String(localized: "Yoldasın. \(daysLeft)\u{00A0}gün\u{00A0}kaldı.")
    }

    private var yesterdayDoseText: String {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        return medication.doseText(on: yesterday, calendar: calendar)
    }

    var body: some View {
        // Ekrana sigan en buyuk cekirdek secilir; hicbiri sigmazsa (buyuk yazi, gec doz seridi) kaydirilir.
        ViewThatFits(in: .vertical) {
            padded(coreSize: 300)
            padded(coreSize: 260)
            padded(coreSize: 220)
            ScrollView { padded(coreSize: 220) }
                .scrollBounceBehavior(.basedOnSize)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .sheet(isPresented: $showPaywall) { PlusPaywallView(plus: plus) }
        .sheet(isPresented: $showQuestion) {
            QuestionView(question: QuestionPicker.question(daysSinceDose: daysSinceDose))
        }
        .sheet(isPresented: $showChapter) {
            ChapterCardView(medication: medication)
        }
        .sheet(isPresented: $showWeight) {
            QuestionView(question: QuestionPicker.weight, recordsDailyAnswer: false)
        }
        .sheet(isPresented: $showSymptom) {
            SymptomView()
        }
        .sheet(isPresented: $showHabits) {
            HabitView()
        }
        .modifier(HomeSheets(
            medication: medication,
            phase: phase,
            showCost: $showCost,
            showDossier: $showDossier,
            showRecords: $showRecords,
            showPhase: $showPhase
        ))
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Kayıt diske yazılamadı. Tekrar dene.")
        }
        .alert("Tahmini seviye", isPresented: $showLevelInfo) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Bu yüzde, ilacın yarılanma ömrüne göre yapılan kaba bir tahmindir. Emilim süresini hesaba katmaz. Tıbbi ölçüm değildir; doz kararı için kullanma.")
        }
        .confirmationDialog("Dünkü doz \(yesterdayDoseText) olarak kaydedilsin mi?", isPresented: $confirmYesterday, titleVisibility: .visible) {
            Button("Dünkü dozu kaydet") { logDose(daysAgo: 1) }
            Button("Vazgeç", role: .cancel) {}
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                now = .now
                publishSnapshot()
            }
            if scenePhase == .background { lastLogged = nil }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = .now
        }
        .onAppear {
            publishSnapshot()
            // "-openSheet <ad>" baslatma argumani: ekran goruntusu icin.
            switch UserDefaults.standard.string(forKey: "openSheet") {
            case "question": showQuestion = true
            case "chapter": showChapter = true
            case "cost": showCost = true
            case "dossier": showDossier = true
            case "phase": showPhase = true
            case "records": showRecords = true
            case "paywall": showPaywall = true
            default: break
            }
        }
    }

    private func padded(coreSize: CGFloat) -> some View {
        layout(coreSize: coreSize)
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
    }

    private func layout(coreSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Ilac degistirme Ayarlar'da, bolum karti Takip'te; baslikta yalnizca ad kalir.
            Text("SERUM")
                .serumDisplay(26)
                .lineLimit(1)
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
                .kerning(3)
                .frame(minHeight: 44)

            Button {
                showPhase = true
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(phase.kicker)
                        .serumLabel()
                        .kerning(2)
                        .foregroundStyle(phase.label)
                    Text("\(MedicationPreset.displayName(medication.name)) · \(DoseAmount.display(medication.doseText))")
                        .serumText(13)
                        .foregroundStyle(Theme.muted)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minHeight: 50, alignment: .bottomLeading)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Evre")
            .accessibilityValue(phaseLine)

            Text(headline)
                .serumDisplay(48)
                .padding(.top, 6)
                .fixedSize(horizontal: false, vertical: true)

            if showLateBanner {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Planlanan gün geçti.")
                        .serumText(15, weight: .semibold)
                    Text(MissedDose.note(presetID: MedicationPreset.matching(name: medication.name)?.id, daysLate: daysLate))
                        .serumText(12)
                        .foregroundStyle(Theme.muted)
                    AdaptiveStack(spacing: 8) {
                        Button("Kaydet (geç)") { logDose(daysAgo: 0) }
                            .buttonStyle(PrimaryButtonStyle())
                            .accessibilityLabel("Geç dozu kaydet")
                        Button("Atla") { skipLateDose() }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }
                .padding(14)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                .padding(.top, 10)
            }
            Spacer(minLength: 12)

            CoreView(
                level: level,
                ringProgress: ringProgress,
                canLog: isDoseDay,
                colors: phase.colors,
                size: coreSize,
                label: isDoseDay ? String(localized: "DOZ GÜNÜ") : String(localized: "\(daysLeft) GÜN"),
                hint: isDoseDay ? String(localized: "Basılı tut") : String(localized: "Sonraki doza"),
                onLog: logDose
            )
            .frame(maxWidth: .infinity)

            if lastLogged != nil {
                Button("Kaydedildi · Geri al") { undoLastDose() }
                    .serumText(14, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                    .underline()
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityLabel("Geri al")
            } else {
                Spacer(minLength: 12)
            }

            AdaptiveStack(spacing: 10) {
                Button {
                    showLevelInfo = true
                } label: {
                    StatTile(title: String(localized: "TAHMİNİ"), value: level.map { Percent.text($0, approximate: true) } ?? String(localized: "Yok"))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tahmini seviye")
                .accessibilityHint("tahmini, tıbbi ölçüm değildir")
                StatTile(title: String(localized: "SONRAKİ DOZ"), value: isDoseDay ? String(localized: "Bugün") : String(localized: "\(daysLeft) gün"))
                Button {
                    showCost = true
                } label: {
                    // Stok azaldiginda ayri serit yerine kutunun kendisi uyarir.
                    StatTile(title: String(localized: "STOK"), value: stockLabel, alert: Stock.isLow(stockSlots))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stok")
                .accessibilityValue(stockLabel)
                .accessibilityHint(Stock.isLow(stockSlots) ? String(localized: "Kalem bitiyor") : "")
            }
            HStack(spacing: 8) {
                Text("tahmini, tıbbi ölçüm değildir")
                    .serumText(11)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("levelDisclaimer")
                Spacer(minLength: 4)
                if showsSiteControl {
                    Button(siteChoice.isEmpty ? String(localized: "Bölge") : siteChoice) { showSites = true }
                        .serumText(13, weight: .semibold)
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel("Enjeksiyon bölgesi")
                        .confirmationDialog("Enjeksiyon bölgesi", isPresented: $showSites, titleVisibility: .visible) {
                            ForEach(InjectionSite.allCases) { site in
                                Button(site.rawValue) { siteChoice = site.rawValue }
                            }
                            Button("Seçme", role: .cancel) { siteChoice = "" }
                        } message: {
                            Text(InjectionSite.hint(after: sites.first?.site))
                        }
                }
            }
            .padding(.top, 6)

            AdaptiveStack(spacing: 10) {
                if isDoseDay {
                    Button("Dün yaptım") { confirmYesterday = true }
                        .buttonStyle(SecondaryButtonStyle())
                } else if !answeredToday {
                    Button("Bugünün sorusu") { showQuestion = true }
                        .buttonStyle(PrimaryButtonStyle())
                }
                // Kilo, yan etki ve su tek dugmenin arkasinda: ana ekranda tek satir eylem kalir.
                Menu {
                    Button("Kilo ekle") { showWeight = true }
                    Button("Yan etki") { showSymptom = true }
                    Button("Su ve protein") { showHabits = true }
                } label: {
                    Label("Ekle", systemImage: "plus")
                        .serumText(16, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .foregroundStyle(Theme.ink)
                }
                .accessibilityLabel("Ekle")
                .accessibilityIdentifier("addMenu")
            }
            .padding(.top, 14)
        }
    }

    /// Yanlislikla yapilan kaydi siler. Yalnizca bu oturumda kaydedilen son doz icin.
    private func undoLastDose() {
        guard let log = lastLogged else { return }
        let loggedAt = log.date
        context.delete(log)
        for site in sites where site.date == loggedAt {
            context.delete(site)
        }
        guard context.saveReporting() else {
            saveFailed = true
            return
        }
        lastLogged = nil
        now = .now
        Reminders.sync(context: context)
    }

    private func publishSnapshot(extra: [DoseLog] = []) {
        let all = (try? context.fetch(FetchDescriptor<Medication>())) ?? [medication]
        let ordered = [medication] + all.filter { $0.persistentModelID != medication.persistentModelID }
        SnapshotSync.sync(
            context: context,
            medications: ordered,
            doses: doses + extra,
            canLogFromWidget: PlusEntitlement.shared.isPremium
        )
    }

    private func skipLateDose() {
        guard let nextDose else { return }
        LateDose.skip(name: medication.name, due: nextDose, calendar: calendar)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        Reminders.sync(context: context)
        now = .now
    }

    private func logDose() {
        logDose(daysAgo: 0)
    }

    /// daysAgo > 0: kullanici dozu gecmis bir gunde yapmis ama kaydetmemis.
    private func logDose(daysAgo: Int) {
        let date = calendar.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
        let strength = daysAgo == 0 ? medication.doseText : medication.doseText(on: date, calendar: calendar)
        let log = DoseLog(date: date, medicationName: medication.name, doseText: strength)
        context.insert(log)
        if showsSiteControl, !siteChoice.isEmpty {
            context.insert(DoseSite(date: date, site: siteChoice))
        }
        // Otomatik kaydi beklemeden diske yaz: kayittan hemen sonra uygulama kapatilirsa veri kaybolmasin.
        guard context.saveReporting() else {
            saveFailed = true
            return
        }
        lastLogged = log
        now = .now
        Reminders.sync(context: context)
        publishSnapshot(extra: [log])
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct StatTile: View {
    let title: String
    let value: String
    /// Dikkat isteyen deger (ornegin biten stok) uyari rengiyle yazilir.
    var alert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .serumLabel(11)
                .foregroundStyle(Theme.muted)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(value)
                .serumDisplay(28)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(alert ? Theme.danger : Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

/// Yan yana duran kutu ve dugmeler, erisilebilirlik yazi boyutlarinda alt alta dizilir.
struct AdaptiveStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var spacing: CGFloat
    @ViewBuilder var content: Content

    init(spacing: CGFloat = 10, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))
        layout { content }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .serumText(16, weight: .semibold)
            .lineLimit(3)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 16))
            .foregroundStyle(Theme.onAccent)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .serumText(16, weight: .semibold)
            .lineLimit(3)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
            .foregroundStyle(isEnabled ? Theme.ink : Theme.muted)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Ana ekranin ikincil sayfalari. Govdeyi kisa tutmak icin ayri.
private struct HomeSheets: ViewModifier {
    let medication: Medication
    let phase: Phase
    @Binding var showCost: Bool
    @Binding var showDossier: Bool
    @Binding var showRecords: Bool
    @Binding var showPhase: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showCost) {
                CostView(medication: medication)
            }
            .sheet(isPresented: $showDossier) {
                DossierView(medication: medication)
            }
            .sheet(isPresented: $showRecords) {
                RecordsView()
            }
            .sheet(isPresented: $showPhase) {
                PhaseView(medication: medication, phase: phase)
            }
    }
}
