import XCTest
import SwiftData
@testable import Serum

@MainActor
final class LogicTests: XCTestCase {
    /// Production code uses Calendar.current, so tests build dates with the same calendar.
    private var calendar: Calendar { .current }

    private func day(_ offset: Int, hour: Int = 12, from now: Date) -> Date {
        let shifted = calendar.date(byAdding: .day, value: offset, to: now)!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: shifted)!
    }

    func testDoseHistoryUsesPriorStrengthOnlyBeforeTheChangeDay() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let yesterday = day(-1, from: now)
        XCTAssertEqual(
            DoseHistory.text(current: "7,5 mg", prior: "5 mg", changedAt: now, on: yesterday, calendar: calendar),
            "5 mg"
        )
        XCTAssertEqual(
            DoseHistory.text(current: "7,5 mg", prior: "5 mg", changedAt: now, on: now, calendar: calendar),
            "7,5 mg"
        )
        XCTAssertEqual(
            DoseHistory.text(current: "5 mg", prior: "", changedAt: nil, on: yesterday, calendar: calendar),
            "5 mg"
        )
    }

    func testAdoptingDoseTwiceOnTheSameDayKeepsTheOriginalPrior() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let first = DoseHistory.adopting(current: "5 mg", prior: "", changedAt: nil, newText: "7,5 mg", now: now, calendar: calendar)
        XCTAssertEqual(first.dose, "7,5 mg")
        XCTAssertEqual(first.prior, "5 mg")
        let second = DoseHistory.adopting(
            current: first.dose,
            prior: first.prior,
            changedAt: first.changedAt,
            newText: "10 mg",
            now: now.addingTimeInterval(60),
            calendar: calendar
        )
        XCTAssertEqual(second.dose, "10 mg")
        XCTAssertEqual(second.prior, "5 mg")
        let yesterday = day(-1, from: now)
        XCTAssertEqual(
            DoseHistory.text(current: second.dose, prior: second.prior, changedAt: second.changedAt, on: yesterday, calendar: calendar),
            "5 mg"
        )
    }

    func testStockCountsDosesFromTheStartOfTheFirstBoxDay() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let box = SupplyBox(date: day(0, hour: 18, from: now), doseText: "5 mg", vialCount: 4, pricePaid: 100)
        let doses = [
            DoseLog(date: day(-1, from: now), medicationName: "Tirzepatid", doseText: "5 mg"),
            DoseLog(date: day(0, hour: 8, from: now), medicationName: "Tirzepatid", doseText: "5 mg"),
            DoseLog(date: day(0, hour: 21, from: now), medicationName: "Tirzepatid", doseText: "5 mg")
        ]
        XCTAssertEqual(Stock.remaining(boxes: [box], doses: doses), 2)
        XCTAssertNil(Stock.remaining(boxes: [], doses: doses))
        let empty = SupplyBox(date: day(0, from: now), doseText: "5 mg", vialCount: 1, pricePaid: 1)
        XCTAssertEqual(Stock.remaining(boxes: [empty], doses: doses), 0)
    }

    func testPhaseRules() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        XCTAssertEqual(Phase.current(doseCount: 1, weights: [], isMaintenance: true, now: now), .balance)
        XCTAssertEqual(Phase.current(doseCount: 3, weights: flatWeights(now: now), isMaintenance: false, now: now), .start)
        XCTAssertEqual(Phase.current(doseCount: 8, weights: flatWeights(now: now), isMaintenance: false, now: now), .plateau)
        let rising = [
            WeightEntry(date: day(-20, from: now), kg: 90),
            WeightEntry(date: day(-10, from: now), kg: 88),
            WeightEntry(date: day(-1, from: now), kg: 86)
        ]
        XCTAssertEqual(Phase.current(doseCount: 8, weights: rising, isMaintenance: false, now: now), .rise)
        let crowded = (0..<3).map { hour in
            WeightEntry(date: day(-2, hour: 8 + hour, from: now), kg: 90)
        }
        XCTAssertEqual(Phase.current(doseCount: 8, weights: crowded, isMaintenance: false, now: now), .rise)
        let shortSpan = [
            WeightEntry(date: day(-10, from: now), kg: 90),
            WeightEntry(date: day(-5, from: now), kg: 90.2),
            WeightEntry(date: day(-1, from: now), kg: 90.1)
        ]
        XCTAssertEqual(Phase.current(doseCount: 8, weights: shortSpan, isMaintenance: false, now: now), .rise)
    }

    func testLevelEstimatorBounds() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        XCTAssertEqual(LevelEstimator.level(doses: [], halfLifeDays: 5, intervalDays: 7, at: now), 0)
        XCTAssertEqual(LevelEstimator.level(doses: [now], halfLifeDays: 0, intervalDays: 7, at: now), 0)
        XCTAssertEqual(LevelEstimator.level(doses: [now], halfLifeDays: 5, intervalDays: 0, at: now), 0)
        let future = now.addingTimeInterval(86_400)
        XCTAssertEqual(LevelEstimator.level(doses: [future], halfLifeDays: 5, intervalDays: 7, at: now), 0)
        let fresh = LevelEstimator.level(doses: [now], halfLifeDays: 5, intervalDays: 7, at: now)
        XCTAssertGreaterThan(fresh, 0.5)
        XCTAssertLessThan(fresh, 1)
        let ancient = now.addingTimeInterval(-86_400 * 1_000)
        XCTAssertLessThan(LevelEstimator.level(doses: [ancient], halfLifeDays: 5, intervalDays: 7, at: now), 0.01)
    }

    func testSameDayWeightKeepsTheLatestAndDropsTheRest() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let dates = [day(-1, from: now), day(0, hour: 8, from: now), day(0, hour: 20, from: now)]
        let plan = WeightDay.sameDayIndexes(in: dates, on: now, calendar: calendar)
        XCTAssertEqual(plan.keep, 2)
        XCTAssertEqual(plan.drop, [1])
        XCTAssertNil(WeightDay.sameDayIndexes(in: [day(-3, from: now)], on: now, calendar: calendar).keep)
    }

    func testMedicationPresetsCoverBrandsAndGroupByMolecule() {
        let ids = Set(MedicationPreset.all.map(\.id))
        XCTAssertTrue(ids.isSuperset(of: [
            "semaglutid", "ozempic", "wegovy", "rybelsus",
            "tirzepatid", "mounjaro", "zepbound",
            "saxenda", "victoza", "trulicity", "diger"
        ]))
        XCTAssertFalse(ids.contains("retatrutid"))
        let groups = MedicationPreset.grouped(matching: "")
        XCTAssertEqual(groups.map(\.molecule), MedicationPreset.moleculeOrder)
        XCTAssertEqual(groups.first?.presets.map(\.id), ["tirzepatid", "mounjaro", "zepbound"])
        XCTAssertEqual(MedicationPreset.grouped(matching: "sax").map(\.molecule), ["Liraglutid"])
        XCTAssertEqual(MedicationPreset.filtered(query: "ozem").map(\.id), ["ozempic"])
        XCTAssertEqual(MedicationPreset.filtered(query: "   ").count, MedicationPreset.all.count)
        XCTAssertTrue(MedicationPreset.filtered(query: "yokboyle").isEmpty)
    }

    func testBrandKineticsStrengthsAndDailyInterval() {
        func preset(_ id: String) -> MedicationPreset {
            MedicationPreset.all.first { $0.id == id }!
        }
        XCTAssertEqual(preset("ozempic").halfLifeDays, 7)
        XCTAssertEqual(preset("ozempic").intervalDays, 7)
        XCTAssertEqual(preset("ozempic").strengths, ["0,25 mg", "0,5 mg", "1 mg", "2 mg"])
        XCTAssertEqual(preset("wegovy").strengths, ["0,25 mg", "0,5 mg", "1 mg", "1,7 mg", "2,4 mg"])
        XCTAssertEqual(preset("rybelsus").intervalDays, 1)
        XCTAssertEqual(preset("rybelsus").route, .oral)
        XCTAssertEqual(preset("rybelsus").stockUnit, "tablet")
        XCTAssertEqual(preset("rybelsus").strengths, ["3 mg", "7 mg", "14 mg"])
        XCTAssertEqual(preset("mounjaro").halfLifeDays, 5)
        XCTAssertEqual(preset("mounjaro").strengths, MedicationPreset.tirzepatideStrengths)
        XCTAssertEqual(preset("zepbound").strengths, MedicationPreset.tirzepatideStrengths)
        XCTAssertEqual(preset("saxenda").intervalDays, 1)
        XCTAssertEqual(preset("victoza").intervalDays, 1)
        XCTAssertEqual(preset("saxenda").halfLifeDays!, 13.0 / 24.0, accuracy: 0.000_001)
        XCTAssertEqual(preset("trulicity").halfLifeDays, 5)
        XCTAssertEqual(preset("trulicity").strengths, ["0,75 mg", "1,5 mg", "3 mg", "4,5 mg"])
        XCTAssertNil(preset("diger").halfLifeDays)
        XCTAssertTrue(preset("ozempic").scheduleHint.contains("önermez"))
        XCTAssertTrue(preset("diger").scheduleHint.isEmpty)
        XCTAssertEqual(preset("ozempic").stockUnit, "kalem")
        XCTAssertEqual(MedicationPreset.matching(name: "  Mounjaro ")?.id, "mounjaro")
        XCTAssertNil(MedicationPreset.matching(name: "Bilinmeyen"))
    }

    func testMedicationEditSwitchesDrugAndKeepsCustomDaily() {
        let resolved = MedicationEdit.resolved(storedName: "Wegovy", intervalDays: 7)
        XCTAssertEqual(resolved.preset.id, "wegovy")
        XCTAssertFalse(resolved.daily)
        let unknown = MedicationEdit.resolved(storedName: "Benim ilacım", intervalDays: 1)
        XCTAssertEqual(unknown.preset.id, "diger")
        XCTAssertEqual(unknown.customName, "Benim ilacım")
        XCTAssertTrue(unknown.daily)

        let mounjaro = MedicationPreset.all.first { $0.id == "mounjaro" }!
        let switched = MedicationEdit.profile(preset: mounjaro, customName: "yok say", daily: true)
        XCTAssertEqual(switched?.name, "Mounjaro")
        XCTAssertEqual(switched?.intervalDays, 7)
        XCTAssertEqual(switched?.halfLifeDays, 5)

        XCTAssertNil(MedicationEdit.profile(preset: .diger, customName: "  ", daily: false))
        let custom = MedicationEdit.profile(preset: .diger, customName: " Kendi ", daily: true)
        XCTAssertEqual(custom?.name, "Kendi")
        XCTAssertEqual(custom?.intervalDays, 1)
        XCTAssertNil(custom?.halfLifeDays)
    }

    func testDailyLiraglutideDecaysAcrossOneHalfLife() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let half = 13.0 / 24.0
        let fresh = LevelEstimator.level(doses: [now], halfLifeDays: half, intervalDays: 1, at: now)
        let later = LevelEstimator.level(doses: [now], halfLifeDays: half, intervalDays: 1, at: now.addingTimeInterval(13 * 3_600))
        XCTAssertEqual(later, fresh / 2, accuracy: 0.001)
        var history: [Date] = []
        for day in 0..<40 {
            history.append(now.addingTimeInterval(Double(-day) * 86_400))
        }
        let steady = LevelEstimator.level(doses: history, halfLifeDays: half, intervalDays: 1, at: now)
        XCTAssertGreaterThan(steady, 0.9)
        XCTAssertLessThanOrEqual(steady, 1)
    }

    func testNextDoseUsesCalendarDaysForDailyAndWeekly() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let last = day(0, hour: 22, from: now)
        let tomorrow = DoseSchedule.nextDate(afterLastDose: last, intervalDays: 1, calendar: calendar)
        let start = calendar.startOfDay(for: last)
        XCTAssertEqual(tomorrow, calendar.date(byAdding: .day, value: 1, to: start))
        XCTAssertEqual(
            DoseSchedule.nextDate(afterLastDose: last, intervalDays: 7, calendar: calendar),
            calendar.date(byAdding: .day, value: 7, to: start)
        )
        XCTAssertNil(DoseSchedule.nextDate(afterLastDose: nil, intervalDays: 7, calendar: calendar))
        XCTAssertNil(DoseSchedule.nextDate(afterLastDose: last, intervalDays: 0, calendar: calendar))
    }

    func testInjectionSiteRotatesAndSkipsUnknown() {
        XCTAssertEqual(InjectionSite.next(after: "Karın"), .thigh)
        XCTAssertEqual(InjectionSite.next(after: "Uyluk"), .arm)
        XCTAssertEqual(InjectionSite.next(after: "Kol"), .abdomen)
        XCTAssertNil(InjectionSite.next(after: nil))
        XCTAssertNil(InjectionSite.next(after: ""))
        XCTAssertTrue(InjectionSite.hint(after: "Karın").contains(InjectionSite.thigh.title))
        XCTAssertFalse(InjectionSite.hint(after: nil).isEmpty)
    }

    func testWeightTrendKeepsTheLatestWeighInEachDay() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let entries = [
            WeightEntry(date: day(-2, hour: 8, from: now), kg: 91),
            WeightEntry(date: day(0, hour: 8, from: now), kg: 90),
            WeightEntry(date: day(0, hour: 20, from: now), kg: 89.5)
        ]
        let points = WeightTrend.dailyPoints(from: entries, calendar: calendar)
        XCTAssertEqual(points.count, 2)
        XCTAssertEqual(points.last?.kg, 89.5)
        XCTAssertEqual(WeightTrend.netChange(points)!, -1.5, accuracy: 0.001)
        XCTAssertNil(WeightTrend.netChange([points[0]]))
    }

    func testCSVQuotesSeparators() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let text = SerumCSV.text(
            medicationName: "Ozempic",
            doseText: "0,5 mg",
            intervalDays: 7,
            rows: [
                SerumCSV.Row(kind: "doz", date: now, detail: "Karın", value: "0,5 mg"),
                SerumCSV.Row(kind: "not", date: now, detail: "a;b", value: "satır\niki")
            ],
            exportedAt: now
        )
        XCTAssertTrue(text.hasPrefix("tür;tarih;ayrıntı;değer\n"))
        XCTAssertTrue(text.contains("ilaç;"))
        XCTAssertTrue(text.contains("Ozempic"))
        XCTAssertTrue(text.contains("doz;"))
        XCTAssertTrue(text.contains("\"a;b\""))
        XCTAssertTrue(text.contains("\"satır\niki\""))
        XCTAssertEqual(SerumCSV.escape("duz"), "duz")
    }

    func testCSVRoundTripKeepsDrugSiteAndBoxCounts() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let text = SerumCSV.text(
            drugs: [
                SerumCSV.Drug(name: "Ozempic", doseText: "0,5 mg", intervalDays: 7),
                SerumCSV.Drug(name: "Mounjaro", doseText: "5 mg", intervalDays: 7)
            ],
            rows: [
                SerumCSV.Row(kind: "doz", date: now, detail: "Mounjaro", value: "5 mg"),
                SerumCSV.Row(kind: "bölge", date: now, detail: "Karın", value: ""),
                SerumCSV.Row(kind: "kutu", date: now, detail: "4 · 5 mg · 4 doz", value: "1.200,50 TL")
            ],
            exportedAt: now
        )
        let backup = BackupCodec.csv(text)
        XCTAssertEqual(backup?.medications.map(\.name), ["Ozempic", "Mounjaro"])
        XCTAssertEqual(backup?.medications.first?.doseText, "0,5 mg")
        XCTAssertEqual(backup?.medications.first?.doseMg, 0.5)
        XCTAssertNotNil(backup?.medications.first?.halfLifeDays, "Hazir ilacin yarilanma omru urun bilgisinden gelmeli")
        XCTAssertEqual(backup?.doses.first?.medicationName, "Mounjaro", "Doz, bolge yuzunden baska ilaca yazilmamali")
        XCTAssertEqual(backup?.sites.first?.site, "Karın")
        XCTAssertEqual(backup?.boxes.first?.vialCount, 4)
        XCTAssertEqual(backup?.boxes.first?.dosesPerPen, 4)
        XCTAssertEqual(backup?.boxes.first?.doseText, "5 mg")
        XCTAssertEqual(backup?.boxes.first?.pricePaid, 1200.5)
    }

    func testCSVLegacySiteInDoseRowAndRetatrutideStayUnestimated() {
        // Eski cikti: doz satirinda ilac yerine bolge.
        let legacy = "tür;tarih;ayrıntı;değer\nilaç;2026-01-01;Ozempic;aralık 7 gün · 0,5 mg\ndoz;2026-01-02;Karın;0,5 mg\nkutu;2026-01-01;3 · 0,5 mg;900,00 TL\n"
        let backup = BackupCodec.csv(legacy)
        XCTAssertEqual(backup?.doses.first?.medicationName, "Ozempic")
        XCTAssertEqual(backup?.sites.first?.site, "Karın")
        XCTAssertEqual(backup?.boxes.first?.vialCount, 3)
        XCTAssertEqual(backup?.boxes.first?.dosesPerPen, 1)
        let reta = BackupCodec.csv("tür;tarih;ayrıntı;değer\nilaç;2026-01-01;Retatrutid;aralık 7 gün · 4 mg\n")
        XCTAssertEqual(reta?.medications.first?.name, "Retatrutid")
        XCTAssertNil(reta?.medications.first?.halfLifeDays, "Retatrutid icin seviye tahmini olmamali")
    }

    func testCSVNeutralizesSpreadsheetFormulas() {
        XCTAssertEqual(SerumCSV.escape("=HYPERLINK(\"x\")"), "\"'=HYPERLINK(\"\"x\"\")\"")
        XCTAssertEqual(SerumCSV.escape("+90"), "'+90")
        XCTAssertEqual(SerumCSV.escape("@ilac"), "'@ilac")
        XCTAssertEqual(SerumCSV.escape("0,5 mg"), "0,5 mg")
        XCTAssertEqual(SerumCSV.escape("a\rb"), "\"a\rb\"")
        XCTAssertEqual(SerumCSV.unescapeFormula("'=1+1"), "=1+1")
        XCTAssertEqual(SerumCSV.unescapeFormula("'normal"), "'normal")
        let text = SerumCSV.text(drugs: [SerumCSV.Drug(name: "=Kendi ilacım", doseText: "1 mg", intervalDays: 7)], rows: [])
        XCTAssertEqual(BackupCodec.csv(text)?.medications.first?.name, "=Kendi ilacım")
    }

    func testStockReminderUsesTheMedicationUnit() {
        XCTAssertEqual(Stock.reminder(remaining: 1, intervalDays: 7), "Son kalem. Yeni kutuyu bu hafta al.")
        XCTAssertEqual(Stock.reminder(remaining: 1, intervalDays: 1, unit: "tablet"), "Son tablet. Yeni kutuyu bu hafta al.")
        XCTAssertEqual(Stock.reminder(remaining: 4, intervalDays: 1, unit: "tablet"), "4 doz yeter, yaklaşık 4 gün.")
    }

    @MainActor
    func testV2StoreMigratesAndKeepsExistingDoses() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("serum-mig-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Serum.store")
        let when = Date(timeIntervalSince1970: 1_700_000_000)

        let legacySchema = Schema(versionedSchema: SerumSchemaV4.self)
        let legacyConfig = ModelConfiguration(schema: legacySchema, url: url)
        do {
            let container = try ModelContainer(for: legacySchema, configurations: legacyConfig)
            let context = container.mainContext
            context.insert(SerumSchemaV4.Medication(name: "Retatrutid", doseText: "4 mg", intervalDays: 7, halfLifeDays: 6, createdAt: when))
            context.insert(SerumSchemaV4.DoseLog(date: when, medicationName: "Retatrutid", doseText: "4 mg"))
            context.insert(SerumSchemaV4.DoseLog(date: when.addingTimeInterval(86_400), medicationName: "Retatrutid", doseText: "2,5 mg"))
            context.insert(WeightEntry(date: when, kg: 90))
            context.insert(SerumSchemaV4.SupplyBox(date: when, doseText: "4 mg", vialCount: 2, pricePaid: 10))
            XCTAssertTrue(context.saveReporting())
        }

        let currentSchema = Schema(versionedSchema: SerumSchemaV5.self)
        let currentConfig = ModelConfiguration(schema: currentSchema, url: url)
        let container = try ModelContainer(for: currentSchema, migrationPlan: SerumMigrationPlan.self, configurations: currentConfig)
        let context = container.mainContext
        DataMigration.repair(context, clearRetatrutide: true)
        let medications = try context.fetch(FetchDescriptor<Medication>())
        XCTAssertEqual(medications.map(\.name), ["Retatrutid"])
        XCTAssertEqual(medications.first?.doseText, "4 mg")
        XCTAssertEqual(medications.first?.doseMg, 4)
        XCTAssertNil(medications.first?.halfLifeDays)
        XCTAssertEqual(medications.first?.intervalDays, 7)
        let doses = try context.fetch(FetchDescriptor<DoseLog>())
        XCTAssertEqual(doses.count, 2)
        XCTAssertEqual(doses.compactMap(\.doseMg).sorted(), [2.5, 4])
        XCTAssertEqual(try context.fetch(FetchDescriptor<SupplyBox>()).first?.dosesPerPen, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SupplyBox>()).first?.medicationName, "Retatrutid")
        XCTAssertEqual(try context.fetch(FetchDescriptor<WeightEntry>()).count, 1)
        context.insert(DoseSite(date: when, site: "Karın"))
        context.insert(SymptomNote(date: when, kind: "Bulantı", severity: "Hafif"))
        context.insert(DailyHabit(date: when, waterGlasses: 3, proteinMarked: true))
        XCTAssertTrue(context.saveReporting())
        XCTAssertEqual(try context.fetch(FetchDescriptor<SymptomNote>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<DoseSite>()).first?.site, "Karın")
        XCTAssertEqual(try context.fetch(FetchDescriptor<DailyHabit>()).first?.waterGlasses, 3)
    }

    func testMissedDoseWindowIsInformational() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let last = day(-10, from: now)
        XCTAssertEqual(MissedDose.daysLate(lastDose: last, intervalDays: 7, now: now, calendar: calendar), 3)
        XCTAssertEqual(MissedDose.daysLate(lastDose: day(-7, from: now), intervalDays: 7, now: now, calendar: calendar), 0)
        XCTAssertEqual(MissedDose.daysLate(lastDose: nil, intervalDays: 7, now: now, calendar: calendar), 0)
        let ozempic = MissedDose.note(presetID: "ozempic", daysLate: 3)
        XCTAssertTrue(ozempic.contains("5 gün"))
        XCTAssertTrue(ozempic.contains("3 gün"))
        XCTAssertTrue(ozempic.contains("tavsiye değildir"))
        XCTAssertTrue(MissedDose.note(presetID: "wegovy", daysLate: 1).contains("2 gün"))
        XCTAssertTrue(MissedDose.note(presetID: "mounjaro", daysLate: 1).contains("4 gün"))
        XCTAssertTrue(MissedDose.note(presetID: "rybelsus", daysLate: 1).contains("atla"))
        XCTAssertTrue(MissedDose.note(presetID: "retatrutid", daysLate: 2).contains("tavsiye değildir"))
        XCTAssertTrue(MissedDose.note(presetID: nil, daysLate: 1).contains("tavsiye değildir"))
    }

    func testTitrationNextStepUsesTheLabelWait() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let started = day(-10, from: now)
        let waiting = TitrationPlan.upcoming(presetID: "ozempic", currentDose: "0,25 mg", startedAt: started, now: now, calendar: calendar)
        XCTAssertEqual(waiting?.nextStrength, "0,5 mg")
        XCTAssertEqual(waiting?.minimumDays, 28)
        XCTAssertEqual(waiting?.waiting, true)
        XCTAssertEqual(
            TitrationPlan.reminderDate(presetID: "ozempic", currentDose: "0,25 mg", startedAt: started, now: now, calendar: calendar),
            calendar.date(byAdding: .day, value: 28, to: calendar.startOfDay(for: started))
        )
        let due = TitrationPlan.upcoming(presetID: "mounjaro", currentDose: "5 mg", startedAt: day(-40, from: now), now: now, calendar: calendar)
        XCTAssertEqual(due?.nextStrength, "7,5 mg")
        XCTAssertEqual(due?.waiting, false)
        XCTAssertNil(TitrationPlan.reminderDate(presetID: "mounjaro", currentDose: "5 mg", startedAt: day(-40, from: now), now: now, calendar: calendar))
        XCTAssertNil(TitrationPlan.upcoming(presetID: "ozempic", currentDose: "2 mg", startedAt: started, now: now, calendar: calendar))
        XCTAssertNil(TitrationPlan.upcoming(presetID: "retatrutid", currentDose: "4 mg", startedAt: started, now: now, calendar: calendar))
        XCTAssertEqual(TitrationPlan.normalize("0.25 MG"), "0,25mg")
        let saxenda = TitrationPlan.upcoming(presetID: "saxenda", currentDose: "0,6 mg", startedAt: started, now: now, calendar: calendar)
        XCTAssertEqual(saxenda?.nextStrength, "1,2 mg")
        XCTAssertEqual(saxenda?.minimumDays, 7)
    }

    func testDoseAmountParsesTurkishMilligrams() {
        XCTAssertEqual(DoseAmount.milligrams(from: "5 mg"), 5)
        XCTAssertEqual(DoseAmount.milligrams(from: "2,5 mg"), 2.5)
        XCTAssertEqual(DoseAmount.milligrams(from: "0.25"), 0.25)
        XCTAssertNil(DoseAmount.milligrams(from: "yok"))
        XCTAssertNil(DoseAmount.milligrams(from: ""))
    }

    func testNumbersFollowLocale() {
        let tr = Locale(identifier: "tr_TR"), en = Locale(identifier: "en_US")
        XCTAssertEqual(DoseAmount.text(milligrams: 2.5, locale: tr), "2,5 mg")
        XCTAssertEqual(DoseAmount.text(milligrams: 2.5, locale: en), "2.5 mg")
        XCTAssertEqual(DoseAmount.display("2,5 mg", locale: en), "2.5 mg")
        XCTAssertEqual(DoseAmount.display("0,25 mg", locale: tr), "0,25 mg")
        XCTAssertEqual(DoseAmount.display("1 tablet", locale: en), "1 tablet")
        XCTAssertEqual(DoseAmount.display("—", locale: en), "—")
        XCTAssertEqual(Money.tl(16031.91, locale: tr), "16.031,91 TL")
        XCTAssertEqual(Money.tl(16031.91, locale: en), "16,031.91 TL")
        XCTAssertEqual(Weight.kg(-2.3, signed: true, locale: en), "\u{2212}2.3 kg")
        XCTAssertEqual(Weight.kg(0, signed: true, locale: en), "0.0 kg")
        XCTAssertEqual(Weight.kg(0, signed: true, locale: tr), "0,0 kg")
    }

    func testPercentFollowsLocale() {
        XCTAssertEqual(Percent.text(0.62, locale: Locale(identifier: "tr_TR")), "%62")
        XCTAssertEqual(Percent.text(0.62, approximate: true, locale: Locale(identifier: "en_US")), "~62%")
    }

    func testMoneyParseAcceptsBothNotations() {
        let tr = Locale(identifier: "tr_TR"), en = Locale(identifier: "en_US")
        for locale in [tr, en] {
            XCTAssertEqual(Money.parse("16.031,91", locale: locale), 16031.91)
            XCTAssertEqual(Money.parse("16,031.91", locale: locale), 16031.91)
            XCTAssertEqual(Money.parse("16031,91", locale: locale), 16031.91)
            XCTAssertEqual(Money.parse("16031.91", locale: locale), 16031.91)
            XCTAssertEqual(Money.parse("16031", locale: locale), 16031)
            XCTAssertEqual(Money.parse("1.234.567", locale: locale), 1234567)
        }
        XCTAssertEqual(Money.parse("1,500", locale: en), 1500)
        XCTAssertEqual(Money.parse("1,500", locale: tr), 1.5)
        XCTAssertEqual(Money.parse("1.500", locale: tr), 1500)
        XCTAssertEqual(Weight.parse("90.4 kg", locale: en), 90.4)
        XCTAssertEqual(Weight.parse("90,4", locale: tr), 90.4)
    }

    func testCSVKeepsTurkishNumbersRegardlessOfPhoneLocale() {
        XCTAssertEqual(Money.tl(1200.5, locale: NumberLocale.csv), "1.200,50 TL")
        XCTAssertEqual(Money.parse("1.200,50 TL", locale: NumberLocale.csv), 1200.5)
        XCTAssertEqual(Weight.parse(Weight.kg(88.4, locale: NumberLocale.csv), locale: NumberLocale.csv), 88.4)
    }

    func testMoleculeNamesKeepStoredSpellingAndMatchEnglishSearch() {
        XCTAssertEqual(MedicationPreset.displayName("Mounjaro"), "Mounjaro")
        XCTAssertEqual(MedicationPreset.displayName("Özel ilaç"), "Özel ilaç")
        XCTAssertFalse(MedicationPreset.filtered(query: "Tirzepatid").isEmpty)
        XCTAssertEqual(MedicationPreset.matching(name: "tirzepatid")?.title, "Tirzepatid")
    }

    func testLevelScalesByMilligrams() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let small = LevelEstimator.level(
            entries: [(date: now, milligrams: 2.5)],
            halfLifeDays: 5,
            intervalDays: 7,
            referenceMilligrams: 5,
            at: now
        )
        let full = LevelEstimator.level(
            entries: [(date: now, milligrams: 5)],
            halfLifeDays: 5,
            intervalDays: 7,
            referenceMilligrams: 5,
            at: now
        )
        XCTAssertEqual(small * 2, full, accuracy: 0.0001)
        XCTAssertGreaterThan(full, small)
    }

    func testCustomDrugKeepsOptionalHalfLifeAndInterval() {
        let hidden = MedicationEdit.profile(preset: .diger, customName: "Kendi", daily: false, intervalDays: 10, halfLifeDays: nil)
        XCTAssertEqual(hidden?.name, "Kendi")
        XCTAssertEqual(hidden?.intervalDays, 10)
        XCTAssertNil(hidden?.halfLifeDays)
        let shown = MedicationEdit.profile(preset: .diger, customName: "Kendi", daily: false, intervalDays: 10, halfLifeDays: 5)
        XCTAssertEqual(shown?.halfLifeDays, 5)
        XCTAssertTrue(DataMigration.isRetatrutide(" Retatrutid "))
        XCTAssertFalse(DataMigration.isRetatrutide("Tirzepatid"))
    }

    func testBackupCSVRoundTripAndHealthDedup() {
        let csv = "tür;tarih;ayrıntı;değer\ndo z;2026-01-02;Ozempic;0,5 mg\n".replacingOccurrences(of: "do z", with: "doz")
        let backup = BackupCodec.csv(csv)
        XCTAssertEqual(backup?.doses.first?.doseText, "0,5 mg")
        XCTAssertEqual(backup?.doses.first?.doseMg, 0.5)
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let fresh = HealthSync.newWeights(
            imported: [(date: day, kg: 80), (date: day.addingTimeInterval(86_400), kg: 79)],
            localDates: [day]
        )
        XCTAssertEqual(fresh.map(\.kg), [79])
    }

    func testSymptomTrendCountsTheRecentWindow() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let notes = [
            SymptomNote(date: day(-40, from: now), kind: "Bulantı", severity: "Şiddetli"),
            SymptomNote(date: day(-3, from: now), kind: "Bulantı", severity: "Hafif"),
            SymptomNote(date: day(-1, from: now), kind: "Bulantı", severity: "Orta"),
            SymptomNote(date: now, kind: "Yorgunluk", severity: "Hafif")
        ]
        let rows = SymptomTrend.recent(notes: notes, withinDays: 28, now: now, calendar: calendar)
        XCTAssertEqual(rows.map(\.kind), ["Bulantı", "Yorgunluk"])
        XCTAssertEqual(rows[0].count, 2)
        XCTAssertEqual(rows[0].latestSeverity, "Orta")
        XCTAssertTrue(SymptomTrend.recent(notes: notes, withinDays: 0, now: now, calendar: calendar).isEmpty)
    }

    func testPlusEntitlementIgnoresRefundedExpiredAndForeignTransactions() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let later = now.addingTimeInterval(86_400)
        let earlier = now.addingTimeInterval(-86_400)
        // Omur boyu: suresi yok, iade yoksa acik.
        XCTAssertTrue(PlusEntitlement.grants(productID: "serum.plus.lifetime", revocationDate: nil, expirationDate: nil, now: now))
        // Abonelik: donem bitmediyse acik, bittiyse kapali.
        XCTAssertTrue(PlusEntitlement.grants(productID: "serum.plus.monthly", revocationDate: nil, expirationDate: later, now: now))
        XCTAssertFalse(PlusEntitlement.grants(productID: "serum.plus.yearly", revocationDate: nil, expirationDate: earlier, now: now))
        // Iade edilen islem hak vermez.
        XCTAssertFalse(PlusEntitlement.grants(productID: "serum.plus.lifetime", revocationDate: earlier, expirationDate: nil, now: now))
        // Baska urun kimligi hak vermez.
        XCTAssertFalse(PlusEntitlement.grants(productID: "com.example.other", revocationDate: nil, expirationDate: nil, now: now))
    }

    func testPaywallKeepsMonthlyYearlyLifetimeOrder() {
        let shuffled = ["serum.plus.lifetime", "unknown", "serum.plus.monthly", "serum.plus.yearly"]
        XCTAssertEqual(
            PlusEntitlement.ordered(shuffled, by: \.self),
            ["serum.plus.monthly", "serum.plus.yearly", "serum.plus.lifetime", "unknown"]
        )
    }

    func testPaywallShowsBillingPeriodAndLocalizedPrivacyLink() {
        // Testler Turkce calisir (project.yml: language tr).
        XCTAssertEqual(PlusPeriod.month(1).suffix, "/ ay")
        XCTAssertEqual(PlusPeriod.year(1).suffix, "/ yıl")
        XCTAssertEqual(PlusPeriod.oneTime.suffix, "tek seferlik")
        XCTAssertTrue(PlusPeriod.month(1).isSubscription)
        XCTAssertFalse(PlusPeriod.oneTime.isSubscription)
        XCTAssertEqual(LegalLinks.privacy(languageCode: "tr").absoluteString, "https://serum-app-murex.vercel.app/privacy.html")
        XCTAssertEqual(LegalLinks.privacy(languageCode: "en").absoluteString, "https://serum-app-murex.vercel.app/en/privacy.html")
        XCTAssertEqual(LegalLinks.privacy(languageCode: "de").absoluteString, "https://serum-app-murex.vercel.app/en/privacy.html")
    }

    func testPlusGatesStayClosedUntilADoseExists() {
        XCTAssertEqual(PlusGate.offer(hasLoggedDose: false, isPremium: false), .waitForFirstDose)
        XCTAssertEqual(PlusGate.offer(hasLoggedDose: true, isPremium: false), .paywall)
        XCTAssertEqual(PlusGate.offer(hasLoggedDose: false, isPremium: true), .unlocked)
        XCTAssertFalse(PlusGate.canPreparePDF(isPremium: false, usedThisMonth: 1))
        XCTAssertTrue(PlusGate.canPreparePDF(isPremium: false, usedThisMonth: 0))
        XCTAssertTrue(PlusGate.canPreparePDF(isPremium: true, usedThisMonth: 4))
        XCTAssertFalse(PlusGate.canAddDrug(existingCount: 1, isPremium: false))
        XCTAssertTrue(PlusGate.canAddDrug(existingCount: 3, isPremium: true))
        XCTAssertFalse(PlusGate.canLogFromWidget(isPremium: false))
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let defaults = UserDefaults(suiteName: "serum-pdf-\(UUID().uuidString)")!
        XCTAssertEqual(PDFQuota.used(defaults: defaults, now: now), 0)
        PDFQuota.recordUse(defaults: defaults, now: now)
        XCTAssertEqual(PDFQuota.used(defaults: defaults, now: now), 1)
    }

    func testInsightsAndWidgetSnapshot() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let steps = Insights.stepChanges(
            doses: [(date: day(-14, from: now), doseText: "2,5 mg"), (date: day(-7, from: now), doseText: "5 mg")],
            weights: [(date: day(-15, from: now), kg: 90), (date: day(-8, from: now), kg: 88), (date: day(-1, from: now), kg: 87)]
        )
        XCTAssertEqual(steps.map(\.doseText), ["2,5 mg", "5 mg"])
        XCTAssertNotNil(steps[0].weightChange)
        let weekly = Insights.averageWeeklyLoss(weights: [(date: day(-14, from: now), kg: 90), (date: day(0, from: now), kg: 88)])
        XCTAssertEqual(weekly ?? 0, -1, accuracy: 0.05)
        let split = Insights.symptomSplit(
            symptoms: [day(-13, from: now), day(-1, from: now)],
            doses: [day(-14, from: now)]
        )
        XCTAssertEqual(split.near, 1)
        XCTAssertEqual(split.far, 1)
        let adherence = Insights.adherence(doseDates: [day(-14, from: now), day(-7, from: now), day(0, from: now)], intervalDays: 7, now: now, calendar: calendar)
        XCTAssertEqual(adherence ?? 0, 1, accuracy: 0.01)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("serum-snap-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        SnapshotStore.directoryOverride = directory
        defer { SnapshotStore.directoryOverride = nil }
        var snapshot = SerumSnapshot(
            drugs: [
                DrugSnapshot(name: "Ozempic", doseText: "0,5 mg", doseMilligrams: 0.5, halfLifeDays: 7, intervalDays: 7, recentDoseDates: [day(-7, from: now)], pendingDoseDates: []),
                DrugSnapshot(name: "Metformin", doseText: "500 mg", doseMilligrams: 500, halfLifeDays: nil, intervalDays: 1, recentDoseDates: [], pendingDoseDates: [])
            ],
            canLogFromWidget: false,
            updatedAt: now
        )
        XCTAssertNil(snapshot.loggingDose(at: now))
        snapshot.canLogFromWidget = true
        let logged = snapshot.loggingDose(at: now)
        XCTAssertEqual(logged?.drugs.first?.pendingDoseDates.count, 1)
        XCTAssertEqual(logged?.drugs.count, 2)
        XCTAssertNotNil(logged?.primary?.nextDose())
        XCTAssertTrue(SnapshotStore.write(logged!))
        XCTAssertEqual(SnapshotStore.read()?.primary?.name, "Ozempic")
    }

    func testStockAndLateDoseStayPerMedication() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let glp = SupplyBox(date: day(-10, from: now), doseText: "0,5 mg", vialCount: 1, pricePaid: 1, dosesPerPen: 4, medicationName: "Ozempic")
        let oral = SupplyBox(date: day(-2, from: now), doseText: "500 mg", vialCount: 2, pricePaid: 1, dosesPerPen: 1, medicationName: "Metformin")
        let doses = [
            DoseLog(date: day(-7, from: now), medicationName: "Ozempic", doseText: "0,5 mg"),
            DoseLog(date: day(-1, from: now), medicationName: "Ozempic", doseText: "0,5 mg"),
            DoseLog(date: day(-1, from: now), medicationName: "Metformin", doseText: "500 mg")
        ]
        XCTAssertEqual(Stock.remaining(boxes: [glp, oral], doses: doses, medicationName: "Ozempic"), 2)
        XCTAssertEqual(Stock.remaining(boxes: [glp, oral], doses: doses, medicationName: "Metformin"), 1)
        XCTAssertTrue(Stock.isLow(1))
        XCTAssertFalse(Stock.isLow(2))
        let defaults = UserDefaults(suiteName: "serum-late-\(UUID().uuidString)")!
        let due = day(-2, from: now)
        XCTAssertFalse(LateDose.isSkipped(name: "Ozempic", due: due, defaults: defaults, calendar: calendar))
        XCTAssertEqual(
            calendar.startOfDay(for: LateDose.effectiveNext(lastDose: day(-9, from: now), intervalDays: 7, name: "Ozempic", defaults: defaults, calendar: calendar)!),
            calendar.startOfDay(for: due)
        )
        LateDose.skip(name: "Ozempic", due: due, defaults: defaults, calendar: calendar)
        XCTAssertTrue(LateDose.isSkipped(name: "Ozempic", due: due, defaults: defaults, calendar: calendar))
        XCTAssertEqual(
            calendar.startOfDay(for: LateDose.effectiveNext(lastDose: day(-9, from: now), intervalDays: 7, name: "Ozempic", defaults: defaults, calendar: calendar)!),
            calendar.startOfDay(for: day(5, from: now))
        )
        LateDose.skip(name: "Ozempic", due: day(5, from: now), defaults: defaults, calendar: calendar)
        XCTAssertEqual(
            calendar.startOfDay(for: LateDose.effectiveNext(lastDose: day(-9, from: now), intervalDays: 7, name: "Ozempic", defaults: defaults, calendar: calendar)!),
            calendar.startOfDay(for: day(12, from: now))
        )
        XCTAssertFalse(LateDose.isSkipped(name: "Metformin", due: due, defaults: defaults, calendar: calendar))
        let note = MissedDose.note(presetID: "ozempic", daysLate: 2)
        XCTAssertTrue(note.contains("tavsiye değildir"))
        XCTAssertFalse(note.contains("mg al"))
        XCTAssertEqual(MissedDose.daysLate(lastDose: day(-7, from: now), intervalDays: 7, now: now, calendar: calendar), 0)
        XCTAssertEqual(MissedDose.daysLate(lastDose: day(-9, from: now), intervalDays: 7, now: now, calendar: calendar), 2)
        XCTAssertTrue(MissedDose.note(presetID: nil, daysLate: 1).contains("hazır bir ürün metni yok"))
    }

    func testReminderPlansKeepEachDrugOnItsOwnSchedule() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let defaults = UserDefaults(suiteName: "serum-plans-\(UUID().uuidString)")!
        let ozempic = Medication(name: "Ozempic", doseText: "0,5 mg", intervalDays: 7, halfLifeDays: 7, createdAt: day(-40, from: now))
        let rybelsus = Medication(name: "Rybelsus", doseText: "7 mg", intervalDays: 1, halfLifeDays: 7, createdAt: day(-20, from: now))
        let boxes = [
            SupplyBox(date: day(-30, from: now), doseText: "0,5 mg", vialCount: 1, pricePaid: 1, dosesPerPen: 4, medicationName: "Ozempic"),
            SupplyBox(date: day(-5, from: now), doseText: "7 mg", vialCount: 10, pricePaid: 1, dosesPerPen: 1, medicationName: "Rybelsus")
        ]
        let doses = [
            DoseLog(date: day(-18, from: now), medicationName: "Ozempic", doseText: "0,5 mg"),
            DoseLog(date: day(-14, from: now), medicationName: "Ozempic", doseText: "0,5 mg"),
            DoseLog(date: day(-10, from: now), medicationName: "Ozempic", doseText: "0,5 mg"),
            DoseLog(date: day(0, from: now), medicationName: "Rybelsus", doseText: "7 mg")
        ]
        let rows = Reminders.plans(medications: [ozempic, rybelsus], doses: doses, boxes: boxes, now: now, defaults: defaults, calendar: calendar)
        let glp = rows.first { $0.token == Reminders.token(for: "Ozempic") }
        let oral = rows.first { $0.token == Reminders.token(for: "Rybelsus") }
        XCTAssertNotEqual(glp?.token, oral?.token)
        XCTAssertEqual(glp?.remaining, 1)
        XCTAssertTrue(Stock.isLow(glp?.remaining))
        XCTAssertGreaterThanOrEqual(glp?.daysLate ?? 0, 1)
        XCTAssertEqual(oral?.remaining, 9)
        XCTAssertFalse(Stock.isLow(oral?.remaining))
        XCTAssertEqual(oral?.daysLate, 0)
        XCTAssertEqual(oral?.unit, "tablet")
        XCTAssertEqual(Stock.label(remaining: 1, boxes: [boxes[0]]), "1 doz")
        XCTAssertEqual(Stock.label(remaining: 9, boxes: [boxes[1]]), "9 kalem")
        XCTAssertTrue(Stock.isLow(0))
        XCTAssertFalse(Stock.isLow(nil))
        XCTAssertEqual(Stock.reminder(remaining: 0, intervalDays: 7), "Kutu bitti. Yeni kutu şimdi gerekli.")
        if let due = glp?.nextDose {
            LateDose.skip(name: "Ozempic", due: due, defaults: defaults, calendar: calendar)
        }
        let after = Reminders.plans(medications: [ozempic], doses: doses, boxes: boxes, now: now, defaults: defaults, calendar: calendar)
        XCTAssertEqual(after.first?.daysLate, 0)
    }

    func testLowStockReminderFiresAtMostOncePerEvening() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let morning = day(0, hour: 9, from: now)
        let night = day(0, hour: 22, from: now)
        let todayEight = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: morning)!
        XCTAssertEqual(Reminders.stockFireDate(now: morning, calendar: calendar), todayEight)
        // 20:00 gectiyse "hemen" degil, yarin 20:00.
        let tomorrowEight = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: day(1, from: now))!
        XCTAssertEqual(Reminders.stockFireDate(now: night, calendar: calendar), tomorrowEight)
        XCTAssertEqual(Reminders.stockTitle(unit: "tablet"), "Tabletler bitiyor")
        XCTAssertEqual(Reminders.stockTitle(unit: "kalem"), "Kalem bitiyor")
    }

    func testDoseReminderNamesTheDrugOnlyWhenThereAreSeveral() {
        XCTAssertEqual(Reminders.doseDayTitle(name: "Ozempic", multipleDrugs: false), "Doz günü.")
        XCTAssertEqual(Reminders.doseDayTitle(name: "Ozempic", multipleDrugs: true), "Doz günü: Ozempic")
        XCTAssertEqual(Reminders.doseDayTitle(name: "", multipleDrugs: true), "Doz günü.")
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let ozempic = Medication(name: "Ozempic", doseText: "0,5 mg", intervalDays: 7, halfLifeDays: 7, createdAt: day(-40, from: now))
        let rows = Reminders.plans(medications: [ozempic], doses: [], boxes: [], now: now,
                                   defaults: UserDefaults(suiteName: "serum-name-\(UUID().uuidString)")!, calendar: calendar)
        XCTAssertEqual(rows.first?.name, "Ozempic")
    }

    func testNotificationLogsTheNotifiedDrugAndNotTwiceADay() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let ozempic = Medication(name: "Ozempic", doseText: "0,5 mg", intervalDays: 7, halfLifeDays: 7, createdAt: day(-40, from: now))
        let mounjaro = Medication(name: "Mounjaro", doseText: "5 mg", intervalDays: 7, halfLifeDays: 5, createdAt: day(-20, from: now))
        let meds = [ozempic, mounjaro]
        let activeStamp = ozempic.createdAt.timeIntervalSince1970
        // Bildirim Mounjaro icinse secili ilac Ozempic olsa da Mounjaro yazilir.
        XCTAssertEqual(DoseAction.target(medications: meds, medicationName: "Mounjaro", stamp: activeStamp)?.name, "Mounjaro")
        // Eski bildirimde ad yok veya ilac silinmis: secili ilac.
        XCTAssertEqual(DoseAction.target(medications: meds, medicationName: nil, stamp: activeStamp)?.name, "Ozempic")
        XCTAssertEqual(DoseAction.target(medications: meds, medicationName: "Silindi", stamp: activeStamp)?.name, "Ozempic")
        XCTAssertNil(DoseAction.target(medications: [], medicationName: "Ozempic", stamp: 0))

        let doses = [
            DoseLog(date: day(0, hour: 8, from: now), medicationName: "Ozempic", doseText: "0,5 mg"),
            DoseLog(date: day(-7, from: now), medicationName: "Mounjaro", doseText: "5 mg")
        ]
        XCTAssertTrue(DoseAction.alreadyLogged(doses: doses, medicationName: "Ozempic", now: now, calendar: calendar))
        XCTAssertFalse(DoseAction.alreadyLogged(doses: doses, medicationName: "Mounjaro", now: now, calendar: calendar))
        XCTAssertFalse(DoseAction.alreadyLogged(doses: doses, medicationName: "Ozempic", now: day(1, from: now), calendar: calendar))
    }

    func testInsightsRejectsThinDataAndClampsAdherence() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        XCTAssertTrue(Insights.stepChanges(doses: [], weights: []).isEmpty)
        XCTAssertNil(Insights.averageWeeklyLoss(weights: []))
        XCTAssertNil(Insights.averageWeeklyLoss(weights: [(date: now, kg: 90)]))
        XCTAssertEqual(Insights.symptomSplit(symptoms: [now], doses: [], windowDays: 0).far, 1)
        let crowded = Insights.adherence(
            doseDates: [day(-1, from: now), day(0, from: now)],
            intervalDays: 7,
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(crowded ?? 0, 1, accuracy: 0.01)
        XCTAssertNil(Insights.adherence(doseDates: [], intervalDays: 7, now: now, calendar: calendar))
    }

    func testBackupRoundTripKeepsOldFilesReadable() throws {
        let when = Date(timeIntervalSince1970: 1_767_225_600)
        var backup = SerumBackup(version: 1)
        backup.medication = .init(
            name: "Ozempic",
            doseText: "0,5 mg",
            doseMg: 0.5,
            intervalDays: 7,
            halfLifeDays: 7,
            isMaintenance: false,
            priorDoseText: "",
            createdAt: when
        )
        backup.doses = [.init(date: when, medicationName: "Ozempic", doseText: "0,5 mg", doseMg: 0.5)]
        backup.boxes = [.init(date: when, doseText: "0,5 mg", vialCount: 1, dosesPerPen: 4, pricePaid: 10, medicationName: "Ozempic")]
        let data = try XCTUnwrap(BackupCodec.json(from: backup))
        let decoded = try XCTUnwrap(BackupCodec.decode(data: data))
        XCTAssertEqual(decoded.medication?.name, "Ozempic")
        XCTAssertEqual(decoded.boxes.first?.medicationName, "Ozempic")
        XCTAssertEqual(decoded.boxes.first?.dosesPerPen, 4)

        let legacy = #"{"version":1,"boxes":[{"date":"2026-01-01T00:00:00Z","doseText":"5 mg","pricePaid":10,"vialCount":2}]}"#
        let old = try XCTUnwrap(BackupCodec.decode(data: Data(legacy.utf8)))
        XCTAssertEqual(old.boxes.first?.dosesPerPen, 1)
        XCTAssertEqual(old.boxes.first?.medicationName, "")
        XCTAssertEqual(old.boxes.first?.vialCount, 2)

        let csv = """
        tür;tarih;ayrıntı;değer
        ilaç;2026-01-02;Ozempic;aralık 7 gün · 0,5 mg
        doz;2026-01-02;Ozempic;0,5 mg
        kilo;2026-01-03;sabah;90,4 kg
        kutu;2026-01-01;0,5 mg;1.200,50
        """
        let fromCSV = try XCTUnwrap(BackupCodec.decode(data: Data(csv.utf8)))
        XCTAssertEqual(fromCSV.medication?.name, "Ozempic")
        XCTAssertEqual(fromCSV.medication?.intervalDays, 7)
        XCTAssertEqual(fromCSV.doses.first?.doseMg, 0.5)
        XCTAssertEqual(fromCSV.weights.first?.kg ?? 0, 90.4, accuracy: 0.01)
        XCTAssertEqual(fromCSV.boxes.first?.dosesPerPen, 1)
        XCTAssertEqual(fromCSV.boxes.first?.medicationName, "")
        XCTAssertEqual(fromCSV.boxes.first?.pricePaid ?? 0, 1200.5, accuracy: 0.01)
    }

    func testPlusAndPDFQuotaStayMonthly() {
        XCTAssertTrue(PlusGate.canAddDrug(existingCount: 0, isPremium: false))
        XCTAssertFalse(PlusGate.canAddDrug(existingCount: 2, isPremium: false))
        XCTAssertTrue(PlusGate.canAddDrug(existingCount: 2, isPremium: true))
        XCTAssertEqual(PlusGate.offer(hasLoggedDose: true, isPremium: true), .unlocked)
        XCTAssertFalse(PlusGate.canPreparePDF(isPremium: false, usedThisMonth: 1))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let january = calendar.date(from: DateComponents(year: 2026, month: 1, day: 15))!
        let february = calendar.date(from: DateComponents(year: 2026, month: 2, day: 15))!
        let defaults = UserDefaults(suiteName: "serum-pdf-month-\(UUID().uuidString)")!
        XCTAssertEqual(PDFQuota.used(defaults: defaults, now: january, calendar: calendar), 0)
        PDFQuota.recordUse(defaults: defaults, now: january, calendar: calendar)
        XCTAssertEqual(PDFQuota.used(defaults: defaults, now: january, calendar: calendar), 1)
        XCTAssertEqual(PDFQuota.used(defaults: defaults, now: february, calendar: calendar), 0)
        XCTAssertFalse(PlusGate.canLogFromWidget(isPremium: false))
        XCTAssertTrue(PlusGate.canLogFromWidget(isPremium: true))
    }

    @MainActor
    func testUnnamedStockBelongsToTheOldestMedication() throws {
        let schema = Schema(versionedSchema: SerumSchemaV5.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, migrationPlan: SerumMigrationPlan.self, configurations: config)
        let context = container.mainContext
        let older = Date(timeIntervalSince1970: 1_700_000_000)
        context.insert(Medication(name: "Mounjaro", doseText: "5 mg", intervalDays: 7, halfLifeDays: 5, createdAt: older.addingTimeInterval(86_400)))
        context.insert(Medication(name: "Ozempic", doseText: "0,5 mg", intervalDays: 7, halfLifeDays: 7, createdAt: older))
        context.insert(SupplyBox(date: older, doseText: "0,5 mg", vialCount: 1, pricePaid: 1))
        DataMigration.repair(context, clearRetatrutide: false)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SupplyBox>()).first?.medicationName, "Ozempic")
    }

    func testHabitDayKeepsOneIndexPerDay() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let dates = [day(-1, from: now), day(0, hour: 8, from: now), day(0, hour: 21, from: now)]
        XCTAssertEqual(HabitDay.sameDayIndex(in: dates, on: now, calendar: calendar), 2)
        XCTAssertNil(HabitDay.sameDayIndex(in: dates, on: day(-3, from: now), calendar: calendar))
    }

    // MARK: - Backup keeps every medication, restore is all-or-nothing

    private func memoryContainer() throws -> ModelContainer {
        let schema = Schema(versionedSchema: SerumSchemaV5.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, migrationPlan: SerumMigrationPlan.self, configurations: config)
    }

    private func withSnapshotDirectory(_ body: (URL) throws -> Void) rethrows {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("serum-snap-\(UUID().uuidString)")
        SnapshotStore.directoryOverride = directory
        defer {
            SnapshotStore.directoryOverride = nil
            try? FileManager.default.removeItem(at: directory)
        }
        try body(directory)
    }

    func testBackupKeepsEveryMedicationAndOldReadersSeeTheOldest() throws {
        // Keep each container alive: a ModelContext does not retain its container.
        let sourceContainer = try memoryContainer()
        let source = sourceContainer.mainContext
        let older = Date(timeIntervalSince1970: 1_700_000_000)
        let changed = older.addingTimeInterval(10 * 86_400)
        let ozempic = Medication(name: "Ozempic", doseText: "1 mg", intervalDays: 7, halfLifeDays: 7, createdAt: older)
        ozempic.priorDoseText = "0,5 mg"
        ozempic.doseTextChangedAt = changed
        source.insert(Medication(name: "Saxenda", doseText: "1,2 mg", intervalDays: 1, halfLifeDays: 0.55, createdAt: older.addingTimeInterval(86_400)))
        source.insert(ozempic)
        source.insert(DoseLog(date: older, medicationName: "Ozempic", doseText: "0,5 mg", doseMg: 0.5))
        source.insert(DoseLog(date: older.addingTimeInterval(86_400), medicationName: "Saxenda", doseText: "1,2 mg", doseMg: 1.2))
        try source.save()

        let backup = BackupStore.make(context: source)
        XCTAssertEqual(backup.version, SerumBackup.currentVersion)
        XCTAssertEqual(backup.medications.map(\.name), ["Ozempic", "Saxenda"])
        let data = try XCTUnwrap(BackupCodec.json(from: backup))

        // A version 1 reader only knows the single "medication" key: it must get the oldest drug.
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual((raw["medication"] as? [String: Any])?["name"] as? String, "Ozempic")
        XCTAssertEqual((raw["medications"] as? [[String: Any]])?.count, 2)

        let targetContainer = try memoryContainer()
        let target = targetContainer.mainContext
        target.insert(Medication(name: "Eski", doseText: "5 mg", intervalDays: 7, halfLifeDays: 5))
        try target.save()
        try withSnapshotDirectory { _ in
            XCTAssertTrue(BackupStore.restore(data, context: target))
        }
        let restored = try target.fetch(FetchDescriptor<Medication>(sortBy: [SortDescriptor(\.createdAt)]))
        XCTAssertEqual(restored.map(\.name), ["Ozempic", "Saxenda"])
        XCTAssertEqual(restored.first?.priorDoseText, "0,5 mg")
        XCTAssertEqual(restored.first?.doseTextChangedAt, changed)
        XCTAssertEqual(restored.first?.doseText(on: older, calendar: calendar), "0,5 mg")
        XCTAssertEqual(try target.fetch(FetchDescriptor<DoseLog>()).count, 2)
    }

    func testVersionOneBackupStillRestoresItsSingleMedication() throws {
        let legacy = #"{"version":1,"medication":{"name":"Mounjaro","doseText":"5 mg","intervalDays":7,"halfLifeDays":5,"isMaintenance":false,"priorDoseText":"","createdAt":"2026-01-01T00:00:00Z"},"doses":[]}"#
        let decoded = try XCTUnwrap(BackupCodec.decode(data: Data(legacy.utf8)))
        XCTAssertEqual(decoded.medications.map(\.name), ["Mounjaro"])
        XCTAssertNil(decoded.medications.first?.doseTextChangedAt)
    }

    // MARK: - Stock unit (kalem / flakon / tablet)

    func testStockUnitDefaultsToVialForTirzepatideInTurkey() {
        let mounjaro = MedicationPreset.all.first { $0.id == "mounjaro" }
        let ozempic = MedicationPreset.all.first { $0.id == "ozempic" }
        let rybelsus = MedicationPreset.all.first { $0.id == "rybelsus" }
        XCTAssertEqual(StockUnit.defaultUnit(preset: mounjaro, region: "TR"), StockUnit.vial)
        XCTAssertEqual(StockUnit.defaultUnit(preset: mounjaro, region: "US"), StockUnit.pen)
        XCTAssertEqual(StockUnit.defaultUnit(preset: ozempic, region: "TR"), StockUnit.pen)
        XCTAssertEqual(StockUnit.defaultUnit(preset: rybelsus, region: "TR"), StockUnit.tablet)
        XCTAssertEqual(StockUnit.defaultUnit(preset: nil, region: "TR"), StockUnit.pen)
    }

    func testStockUnitChoiceIsStoredPerMedication() {
        let defaults = UserDefaults(suiteName: "stockUnitTest")!
        defaults.removePersistentDomain(forName: "stockUnitTest")
        StockUnit.set(StockUnit.vial, for: "Ozempic", defaults: defaults)
        XCTAssertEqual(StockUnit.current(for: "Ozempic", defaults: defaults), StockUnit.vial)
        defaults.set("bogus", forKey: StockUnit.key(for: "Ozempic"))
        XCTAssertNotEqual(StockUnit.current(for: "Ozempic", defaults: defaults), "bogus")
        XCTAssertEqual(StockUnit.boxDefaults(StockUnit.vial).count, 4)
        XCTAssertEqual(StockUnit.boxDefaults(StockUnit.vial).dosesPerUnit, 1)
        XCTAssertEqual(StockUnit.boxDefaults(StockUnit.pen).dosesPerUnit, 4)
    }

    func testVialWording() {
        XCTAssertEqual(Stock.reminder(remaining: 1, intervalDays: 7, unit: StockUnit.vial), "Son flakon. Yeni kutuyu bu hafta al.")
        XCTAssertEqual(Reminders.stockTitle(unit: StockUnit.vial), "Flakon bitiyor")
        XCTAssertEqual(Stock.count(3, unit: StockUnit.vial), "3 flakon")
    }

    // MARK: - Currency

    func testCurrencyDefaultsToTRYAndFormatsWithTheLocale() {
        let en = Locale(identifier: "en_US"), tr = Locale(identifier: "tr_TR")
        XCTAssertEqual(Currency(code: nil), .TRY)
        XCTAssertEqual(Currency(code: "xyz"), .TRY)
        XCTAssertEqual(Currency(code: "usd"), .USD)
        XCTAssertEqual(Set(Currency.allCases.map(\.rawValue)), ["TRY", "USD", "EUR", "GBP", "GEL"])
        XCTAssertEqual(Money.format(1200.5, currency: .TRY, locale: en), "1,200.50 TL")
        XCTAssertEqual(Money.format(1200.5, currency: .TRY, locale: tr), "1.200,50 TL")
        XCTAssertEqual(Money.format(1200.5, currency: .USD, locale: en), "$1,200.50")
        XCTAssertEqual(Money.format(1200.5, currency: .EUR, locale: en), "€1,200.50")
        XCTAssertEqual(Money.format(1200.5, currency: .GBP, locale: en), "£1,200.50")
        let lari = Money.format(1200.5, currency: .GEL, locale: en)
        XCTAssertTrue(lari.contains("1,200.50"), lari)
        let trUSD = Money.format(1200.5, currency: .USD, locale: tr)
        XCTAssertTrue(trUSD.contains("1.200,50") && trUSD.contains("$"), trUSD)
    }

    func testCurrencyNeverConvertsStoredAmounts() {
        for currency in Currency.allCases {
            let text = Money.csv(16031.91, currency: currency)
            XCTAssertEqual(Money.parse(text, locale: NumberLocale.csv), 16031.91, text)
            XCTAssertEqual(Currency.fromCSVValue(text), currency, text)
        }
        XCTAssertEqual(Money.csv(1200.5, currency: .TRY), "1.200,50 TL")
        XCTAssertEqual(Money.csv(1200.5, currency: .USD), "1.200,50 USD")
        XCTAssertNil(Currency.fromCSVValue("1.200,50"))
        XCTAssertNil(Money.parse("-5"))
    }

    func testBackupCarriesTheCurrencyAndOldFilesFallBackToTRY() throws {
        var backup = SerumBackup()
        backup.currencyCode = "EUR"
        let data = try XCTUnwrap(BackupCodec.json(from: backup))
        XCTAssertEqual(BackupCodec.decode(data: data)?.currencyCode, "EUR")
        let legacy = #"{"version":2,"medications":[],"doses":[]}"#
        let old = try XCTUnwrap(BackupCodec.decode(data: Data(legacy.utf8)))
        XCTAssertNil(old.currencyCode)
        XCTAssertEqual(Currency(code: old.currencyCode), .TRY)
        let csv = "tür;tarih;ayrıntı;değer\nilaç;2026-11-01;Mounjaro;aralık 7 gün · 5 mg\nkutu;2026-11-01;5 mg;1.200,50 USD\n"
        let fromCSV = try XCTUnwrap(BackupCodec.csv(csv))
        XCTAssertEqual(fromCSV.currencyCode, "USD")
        XCTAssertEqual(fromCSV.boxes.first?.pricePaid, 1200.5)
        let oldCSV = csv.replacingOccurrences(of: "USD", with: "TL")
        XCTAssertEqual(try XCTUnwrap(BackupCodec.csv(oldCSV)).currencyCode, "TRY")
    }

    func testRestoreAppliesTheBackupCurrencyOrTRY() throws {
        let saved = UserDefaults.standard.string(forKey: Currency.storageKey)
        defer { UserDefaults.standard.set(saved, forKey: Currency.storageKey) }
        try withSnapshotDirectory { _ in
            let container = try memoryContainer()
            var backup = SerumBackup()
            backup.medications = [.init(name: "Ozempic", doseText: "0,5 mg", doseMg: 0.5, intervalDays: 7, halfLifeDays: 7, isMaintenance: false, priorDoseText: "", createdAt: .now)]
            backup.currencyCode = "GBP"
            XCTAssertTrue(BackupStore.restore(try XCTUnwrap(BackupCodec.json(from: backup)), context: container.mainContext))
            XCTAssertEqual(Currency.current, .GBP)
            XCTAssertEqual(BackupStore.make(context: container.mainContext).currencyCode, "GBP")
            backup.currencyCode = nil
            XCTAssertTrue(BackupStore.restore(try XCTUnwrap(BackupCodec.json(from: backup)), context: container.mainContext))
            XCTAssertEqual(Currency.current, .TRY)
        }
    }

    // MARK: - Widget text and dose button scaling

    func testWidgetTextHelpersFollowTheLocale() {
        XCTAssertEqual(DoseAmount.display("2,5 mg", locale: Locale(identifier: "en_US")), "2.5 mg")
        XCTAssertEqual(DoseAmount.display("2,5 mg", locale: Locale(identifier: "tr_TR")), "2,5 mg")
        XCTAssertEqual(DrugName.display("Mounjaro"), "Mounjaro")
        XCTAssertEqual(DrugName.display("Özel"), "Özel")
        XCTAssertEqual(MedicationPreset.displayName("Tirzepatid"), DrugName.display("Tirzepatid"))
        XCTAssertEqual(LocaleNumber.parse("₺1.200,50", locale: NumberLocale.csv), 1200.5)
    }

    func testDoseButtonTextScalesButStaysInsideTheCore() {
        XCTAssertEqual(CoreView.labelSize(diameter: 300, scale: 1), 300 * 0.133, accuracy: 0.001)
        XCTAssertEqual(CoreView.labelSize(diameter: 300, scale: 1.2), 300 * 0.133 * 1.2, accuracy: 0.001)
        XCTAssertEqual(CoreView.labelSize(diameter: 300, scale: 3.5), 300 * 0.133 * CoreView.maxLabelScale, accuracy: 0.001)
        XCTAssertEqual(CoreView.hintSize(diameter: 300, scale: 0.8), 300 * 0.043, accuracy: 0.001)
        XCTAssertEqual(CoreView.hintSize(diameter: 300, scale: 5), 300 * 0.043 * CoreView.maxHintScale, accuracy: 0.001)
    }

    func testUnreadableBackupLeavesTheStoreUntouched() throws {
        let container = try memoryContainer()
        let context = container.mainContext
        context.insert(Medication(name: "Ozempic", doseText: "0,5 mg", intervalDays: 7, halfLifeDays: 7))
        context.insert(DoseLog(date: .now, medicationName: "Ozempic", doseText: "0,5 mg", doseMg: 0.5))
        try context.save()
        XCTAssertFalse(BackupStore.restore(Data("not a backup".utf8), context: context))
        XCTAssertEqual(try context.fetch(FetchDescriptor<Medication>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<DoseLog>()).count, 1)
    }

    // MARK: - Widget snapshot lifecycle

    func testEraseAllAndRestoreDropTheWidgetSnapshot() throws {
        try withSnapshotDirectory { _ in
            let snapshot = SerumSnapshot(drugs: [], canLogFromWidget: false, updatedAt: .now)
            XCTAssertTrue(SnapshotStore.write(snapshot))
            XCTAssertNotNil(SnapshotStore.read())
            let container = try memoryContainer()
            try Store.eraseAll(container.mainContext)
            XCTAssertNil(SnapshotStore.read())
        }
    }

    func testFreshInstallClearsAStaleSnapshotOnlyOnce() throws {
        let defaults = UserDefaults(suiteName: "serum-install-\(UUID().uuidString)")!
        try withSnapshotDirectory { _ in
            let stale = SerumSnapshot(drugs: [], canLogFromWidget: true, updatedAt: .now)
            XCTAssertTrue(SnapshotStore.write(stale))
            SnapshotStore.clearIfFreshInstall(defaults: defaults)
            XCTAssertNil(SnapshotStore.read(), "a reinstall must not inherit the old widget data")
            XCTAssertTrue(SnapshotStore.write(stale))
            SnapshotStore.clearIfFreshInstall(defaults: defaults)
            XCTAssertNotNil(SnapshotStore.read(), "later launches keep the snapshot")
        }
    }

    // MARK: - Calendar edge cases

    func testWeeklyDoseLandsOnTheSameWeekdayAcrossDaylightSavingChanges() throws {
        var berlin = Calendar(identifier: .gregorian)
        berlin.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
        // Saturday 2026-03-28 21:00, the night before clocks go forward.
        let spring = try XCTUnwrap(berlin.date(from: DateComponents(year: 2026, month: 3, day: 28, hour: 21)))
        let nextSpring = try XCTUnwrap(DoseSchedule.nextDate(afterLastDose: spring, intervalDays: 7, calendar: berlin))
        XCTAssertEqual(berlin.dateComponents([.year, .month, .day, .hour], from: nextSpring), DateComponents(year: 2026, month: 4, day: 4, hour: 0))
        // Saturday 2026-10-24, the night before clocks go back.
        let autumn = try XCTUnwrap(berlin.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 23, minute: 30)))
        let nextAutumn = try XCTUnwrap(DoseSchedule.nextDate(afterLastDose: autumn, intervalDays: 7, calendar: berlin))
        XCTAssertEqual(berlin.dateComponents([.year, .month, .day, .hour], from: nextAutumn), DateComponents(year: 2026, month: 10, day: 31, hour: 0))
        // Daily doses never skip or double a day on the short or long night.
        let daily = try XCTUnwrap(DoseSchedule.nextDate(afterLastDose: spring, intervalDays: 1, calendar: berlin))
        XCTAssertEqual(berlin.component(.day, from: daily), 29)
    }

    private func flatWeights(now: Date) -> [WeightEntry] {
        [
            WeightEntry(date: day(-18, from: now), kg: 90.4),
            WeightEntry(date: day(-11, from: now), kg: 90.2),
            WeightEntry(date: day(-4, from: now), kg: 90.5)
        ]
    }
}
