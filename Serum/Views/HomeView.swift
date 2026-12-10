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
    @Query(sort: \SymptomNote.date, order: .reverse) private var symptoms: [SymptomNote]

    @State private var showQuestion = false
    @State private var showCost = false
    @State private var showDossier = false
    @State private var showPhase = false
    @State private var showRecords = false
    @State private var showProfile = false
    @State private var openedProfileFromArgument = false
    @State private var siteChoice = ""
    @State private var confirmYesterday = false
    @State private var saveFailed = false
    /// Bu oturumda son kaydedilen doz; "Geri al" icin tutulur.
    @State private var lastLogged: DoseLog?
    /// Ekranin "simdi" bildigi an. Gun degisince ve uygulama one gelince yenilenir.
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize

    private var ownDoses: [DoseLog] { doses.filter { $0.medicationName == medication.name } }

    private var phase: Phase {
        Phase.current(doseCount: ownDoses.count, weights: weights, isMaintenance: medication.isMaintenance, now: now)
    }
    @State private var showChapter = false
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
        Stock.label(remaining: stockSlots, boxes: ownBoxes, unit: StockUnit.current(for: medication.name))
    }

    private var showLateBanner: Bool { daysLate >= 1 }

    private var daysLate: Int {
        guard let due = nextDose else { return 0 }
        let days = calendar.dateComponents([.day], from: due, to: calendar.startOfDay(for: now)).day ?? 0
        return max(0, days)
    }

    private var headline: String {
        if isDoseDay { return String(localized: "Doz günü.") }
        if medication.intervalDays <= 1 || daysLeft <= 1 { return String(localized: "Yarın doz günü.") }
        return String(localized: "\(daysLeft) gün kaldı.")
    }

    private var yesterdayDoseText: String {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        return medication.doseText(on: yesterday, calendar: calendar)
    }

    var body: some View {
        // Ekrana sigan duzen secilir; sigmazsa (kucuk ekran, buyuk yazi, gec doz seridi) kaydirilir.
        Group {
            if typeSize.isAccessibilitySize {
                // Buyuk yazida sigdirmaya calisma: icerik sikismasin, her zaman kaydirilsin.
                ScrollView { padded(compact: true) }
            } else {
                ViewThatFits(in: .vertical) {
                    padded(compact: false)
                    padded(compact: true)
                    ScrollView { padded(compact: true) }
                        .scrollBounceBehavior(.basedOnSize)
                }
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .sheet(isPresented: $showPaywall) { PlusPaywallView(plus: plus) }
        .sheet(isPresented: $showQuestion) {
            QuestionView(question: QuestionPicker.question(daysSinceDose: daysSinceDose))
        }
        .sheet(isPresented: $showChapter) {
            ChapterCardView(medication: medication)
        }
        .sheet(isPresented: $showProfile) {
            SettingsView(medication: medication, showsDismiss: true)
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
            now = .now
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
            // "-startTab 3": eski Ayarlar sekmesi artik Bugun'deki profil sayfasi.
            if UserDefaults.standard.integer(forKey: "startTab") == 3, !openedProfileFromArgument {
                openedProfileFromArgument = true
                showProfile = true
            }
        }
    }

    private func padded(compact: Bool) -> some View {
        layout(compact: compact)
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 12)
    }

    private var dateLine: String {
        now.formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased(with: .current)
    }

    private func layout(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(verbatim: dateLine)
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Spacer(minLength: 8)
                Button {
                    showProfile = true
                } label: {
                    // Simge yaziyla birlikte buyur; sabit cerceve yok (buyuk yazida kirpilmasin).
                    Image(systemName: "slider.horizontal.3")
                        .serumText(20, weight: .semibold)
                        .foregroundStyle(Theme.muted)
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ayarlar")
            }
            .frame(minHeight: 44)

            Text(headline)
                .serumDisplay(compact ? 44 : 56)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            // Ilac ve doz satiri evre sayfasini acar (doz guncelleme ve Denge anahtari orada).
            Button {
                showPhase = true
            } label: {
                Text(verbatim: "\(MedicationPreset.displayName(medication.name)) \(DoseAmount.display(medication.doseText)) · \(phase.shortTitle)")
                    .serumText(15)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 32, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Evre")
            .accessibilityValue(phaseLine)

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
                .padding(.top, 8)
            }

            if lastLogged != nil {
                Button("Kaydedildi · Geri al") { undoLastDose() }
                    .serumText(14, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                    .underline()
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .accessibilityLabel("Geri al")
            }

            if isDoseDay {
                doseDayBody(coreSize: compact ? 200 : 264)
            } else {
                restDayBody(compact: compact)
            }
        }
    }

    // MARK: - Doz gunu: cekirdek, bolge, stok

    @ViewBuilder
    private func doseDayBody(coreSize: CGFloat) -> some View {
        Spacer(minLength: 8)
        CoreView(
            level: level,
            ringProgress: ringProgress,
            canLog: true,
            colors: phase.colors,
            size: coreSize,
            label: String(localized: "BASILI TUT"),
            hint: String(localized: "1 saniye, doz kaydedilir"),
            onLog: logDose
        )
        .frame(maxWidth: .infinity)
        Spacer(minLength: 8)

        if showsSiteControl {
            Text("NEREYE YAPACAKSIN?")
                .serumLabel(11)
                .kerning(2)
                .foregroundStyle(Theme.muted)
            HStack(spacing: 8) {
                ForEach(InjectionSite.allCases) { site in
                    let isOn = siteChoice == site.rawValue
                    Button {
                        siteChoice = isOn ? "" : site.rawValue
                    } label: {
                        Text(verbatim: site.title)
                            .serumText(15, weight: .semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(isOn ? Theme.accentFill : Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(isOn ? Theme.onAccent : Theme.ink)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.top, 8)
            Text(InjectionSite.hint(after: sites.first?.site))
                .serumText(12)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
        }

        stockRow
            .padding(.top, 12)
        Button("Dün yaptım") { confirmYesterday = true }
            .serumText(14, weight: .semibold)
            .foregroundStyle(Theme.muted)
            .underline()
            .frame(maxWidth: .infinity, minHeight: 44)
    }

    // MARK: - Hafta arasi: seviye egrisi, hafta seridi, gunun sorusu

    @ViewBuilder
    private func restDayBody(compact: Bool) -> some View {
        if let samples = curveSamples, let level {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .lastTextBaseline) {
                    Text("VÜCUTTAKİ TAHMİNİ SEVİYE")
                        .serumLabel(11)
                        .kerning(1.5)
                        .foregroundStyle(Theme.muted)
                    Spacer(minLength: 8)
                    Text(verbatim: Percent.text(level, approximate: true))
                        .serumDisplay(32)
                        .foregroundStyle(Theme.accent)
                        .fixedSize()
                        .layoutPriority(1)
                }
                LevelCurveView(samples: samples, nowIndex: HomeView.curveHalfSpan, color: phase.colors.main)
                    .frame(height: compact ? 70 : 96)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Tahmini seviye")
                    .accessibilityValue(Percent.text(level, approximate: true))
                HStack {
                    Text("7 gün önce")
                    Spacer()
                    Text("Bugün").foregroundStyle(Theme.ink)
                    Spacer()
                    Text("7 gün sonra")
                }
                .serumText(11, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(Theme.muted)
                Text("tahmini, tıbbi ölçüm değildir")
                    .serumText(11)
                    .foregroundStyle(Theme.muted)
                    .accessibilityIdentifier("levelDisclaimer")
            }
            .padding(16)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24))
            .padding(.top, 10)
        } else {
            // Yarilanma omru bilinmeyen ilacta egri yok; cekirdek kalan gunu gosterir.
            CoreView(
                level: nil,
                ringProgress: ringProgress,
                canLog: false,
                colors: phase.colors,
                size: compact ? 170 : 220,
                label: String(localized: "\(daysLeft) GÜN"),
                hint: String(localized: "Sonraki doza"),
                onLog: {}
            )
            .frame(maxWidth: .infinity)
            .padding(.top, 10)
        }

        weekStrip
            .padding(.top, 12)

        questionCard
            .padding(.top, 12)

        Spacer(minLength: 10)
        stockRow
    }

    private var stockRow: some View {
        Button {
            showCost = true
        } label: {
            HStack(spacing: 10) {
                // Buyuk yazida kirpilmasin: sol metin alt satira iner, sag deger tam genisligini alir.
                Text(Stock.isLow(stockSlots) ? Reminders.stockTitle(unit: StockUnit.current(for: medication.name)) : String(localized: "Stok ve maliyet"))
                    .serumText(15, weight: .semibold)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(verbatim: stockLabel)
                    .serumText(15, weight: .semibold)
                    .foregroundStyle(Stock.isLow(stockSlots) ? Theme.danger : Theme.accent)
                    .fixedSize()
                    .layoutPriority(1)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stok")
        .accessibilityValue(stockLabel)
        .accessibilityAddTraits(.isButton)
    }

    private var weekStrip: some View {
        HStack(spacing: 4) {
            ForEach(-3...3, id: \.self) { offset in
                let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) ?? now
                let dosed = ownDoses.contains { calendar.isDate($0.date, inSameDayAs: day) }
                let upcoming = nextDose.map { calendar.isDate($0, inSameDayAs: day) } ?? false
                let noted = symptoms.contains { calendar.isDate($0.date, inSameDayAs: day) }
                VStack(spacing: 4) {
                    Text(verbatim: calendar.veryShortWeekdaySymbols[(calendar.component(.weekday, from: day) - 1) % 7])
                        // Yazi Dynamic Type ile buyur; daire sabit degil, en az 36 pt.
                        .serumText(14, weight: .semibold)
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundStyle(dosed ? Theme.onAccent : (offset > 0 ? Theme.muted : Theme.ink))
                        .padding(6)
                        .frame(minWidth: 36, minHeight: 36)
                        .background(dosed ? Theme.accentFill : Theme.surface, in: Circle())
                        .overlay(Circle().strokeBorder(offset == 0 ? Theme.ink : (upcoming ? Theme.accent : Color.clear), lineWidth: 2))
                    Circle()
                        .fill(noted ? Phase.plateau.colors.main : Color.clear)
                        .frame(width: 6, height: 6)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bu hafta")
        .accessibilityValue(isDoseDay ? String(localized: "Bugün") : String(localized: "\(daysLeft) gün"))
    }

    @ViewBuilder
    private var questionCard: some View {
        let question = QuestionPicker.question(daysSinceDose: daysSinceDose)
        VStack(alignment: .leading, spacing: 10) {
            Text("BUGÜNÜN SORUSU")
                .serumLabel(11)
                .kerning(2)
                .foregroundStyle(Theme.muted)
            if answeredToday {
                Text("Kaydedildi. Bugünlük bu kadar.")
                    .serumText(16, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
            } else if question.options.isEmpty {
                // Tarti sorusu sayi ister; kendi sayfasinda acilir.
                Button("Bugünün sorusu") { showQuestion = true }
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Text(verbatim: question.text)
                    .serumDisplay(26)
                    .fixedSize(horizontal: false, vertical: true)
                // Tembel izgara degil: yuksekligi dogru olculsun ki ekrana sigan duzen dogru secilsin.
                VStack(spacing: 8) {
                    ForEach(HomeView.pairs(question.options), id: \.self) { row in
                        HStack(spacing: 8) {
                            ForEach(row, id: \.self) { option in
                                Button {
                                    answer(question, with: option)
                                } label: {
                                    Text(verbatim: QuestionPicker.display(option).uppercased(with: .current))
                                        .serumText(15, weight: .semibold)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                        .frame(maxWidth: .infinity, minHeight: 46)
                                        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 14))
                                        .foregroundStyle(Theme.ink)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24))
    }

    /// Secenekleri ikiser ikiser satirlara boler.
    static func pairs(_ options: [String]) -> [[String]] {
        stride(from: 0, to: options.count, by: 2).map { Array(options[$0..<min($0 + 2, options.count)]) }
    }

    /// Gunun sorusu ana ekranda tek dokunusla cevaplanir.
    private func answer(_ question: DailyQuestion, with option: String) {
        context.insert(DailyAnswer(questionID: question.id, answer: option))
        guard context.saveReporting() else {
            saveFailed = true
            return
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// Egrinin bir yanindaki ornek sayisi: 6 saatte bir, 7 gun.
    static let curveHalfSpan = 28

    /// Son 7 gun ve onumuzdeki 7 gun icin tahmini seviye. Gelecek, planli dozlarin ayni dozla
    /// yapilacagi varsayimiyla cizilir; kesik cizgiyle gosterilir.
    private var curveSamples: [Double]? {
        guard let halfLife = medication.halfLifeDays, medication.intervalDays > 0 else { return nil }
        let reference = medication.doseMg ?? DoseAmount.milligrams(from: medication.doseText) ?? 1
        var entries: [(date: Date, milligrams: Double)] = ownDoses.map { dose in
            (date: dose.date, milligrams: dose.doseMg ?? DoseAmount.milligrams(from: dose.doseText) ?? reference)
        }
        let horizon = now.addingTimeInterval(7 * 86_400)
        if var planned = nextDose {
            var guardCount = 0
            while planned <= horizon, guardCount < 16 {
                if planned > now { entries.append((date: planned, milligrams: reference)) }
                planned = calendar.date(byAdding: .day, value: medication.intervalDays, to: planned) ?? horizon.addingTimeInterval(1)
                guardCount += 1
            }
        }
        return (0...(2 * HomeView.curveHalfSpan)).map { index in
            let moment = now.addingTimeInterval(Double(index - HomeView.curveHalfSpan) * 6 * 3_600)
            return LevelEstimator.level(
                entries: entries,
                halfLifeDays: halfLife,
                intervalDays: Double(medication.intervalDays),
                referenceMilligrams: reference,
                at: moment
            )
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
        NotificationCenter.default.post(name: .serumDoseLogged, object: nil)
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
