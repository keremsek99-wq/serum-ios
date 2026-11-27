import XCTest
import SwiftData
@testable import Serum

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
            "retatrutid", "saxenda", "victoza", "trulicity", "diger"
        ]))
        let groups = MedicationPreset.grouped(matching: "")
        XCTAssertEqual(groups.map(\.molecule), MedicationPreset.moleculeOrder)
        XCTAssertEqual(groups.first?.presets.map(\.id), ["tirzepatid", "mounjaro", "zepbound"])
        XCTAssertEqual(MedicationPreset.grouped(matching: "reta").map(\.molecule), ["Retatrutid"])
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
        XCTAssertEqual(preset("retatrutid").halfLifeDays, 6)
        XCTAssertEqual(preset("retatrutid").intervalDays, 7)
        XCTAssertEqual(preset("retatrutid").strengths, ["1 mg", "2 mg", "4 mg", "8 mg", "12 mg"])
        XCTAssertEqual(preset("saxenda").intervalDays, 1)
        XCTAssertEqual(preset("victoza").intervalDays, 1)
        XCTAssertEqual(preset("saxenda").halfLifeDays!, 13.0 / 24.0, accuracy: 0.000_001)
        XCTAssertEqual(preset("trulicity").halfLifeDays, 5)
        XCTAssertEqual(preset("trulicity").strengths, ["0,75 mg", "1,5 mg", "3 mg", "4,5 mg"])
        XCTAssertNil(preset("diger").halfLifeDays)
        XCTAssertTrue(preset("ozempic").scheduleHint.contains("önermez"))
        XCTAssertTrue(preset("diger").scheduleHint.isEmpty)
        XCTAssertEqual(preset("ozempic").stockUnit, "flakon")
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
        XCTAssertTrue(InjectionSite.hint(after: "Karın").contains("Uyluk"))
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

    func testStockReminderUsesTheMedicationUnit() {
        XCTAssertEqual(Stock.reminder(remaining: 1, intervalDays: 7), "Son flakon. Yeni kutuyu bu hafta al.")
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

        let legacySchema = Schema(versionedSchema: SerumSchemaV2.self)
        let legacyConfig = ModelConfiguration(schema: legacySchema, url: url)
        do {
            let container = try ModelContainer(for: legacySchema, configurations: legacyConfig)
            let context = container.mainContext
            context.insert(Medication(name: "Tirzepatid", doseText: "5 mg", intervalDays: 7, halfLifeDays: 5, createdAt: when))
            context.insert(DoseLog(date: when, medicationName: "Tirzepatid", doseText: "5 mg"))
            context.insert(WeightEntry(date: when, kg: 90))
            XCTAssertTrue(context.saveReporting())
        }

        let currentSchema = Schema(versionedSchema: SerumSchemaV4.self)
        let currentConfig = ModelConfiguration(schema: currentSchema, url: url)
        let container = try ModelContainer(for: currentSchema, migrationPlan: SerumMigrationPlan.self, configurations: currentConfig)
        let context = container.mainContext
        let medications = try context.fetch(FetchDescriptor<Medication>())
        XCTAssertEqual(medications.map(\.name), ["Tirzepatid"])
        XCTAssertEqual(medications.first?.doseText, "5 mg")
        XCTAssertEqual(medications.first?.intervalDays, 7)
        let doses = try context.fetch(FetchDescriptor<DoseLog>())
        XCTAssertEqual(doses.count, 1)
        XCTAssertEqual(doses.first?.doseText, "5 mg")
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
        XCTAssertTrue(MissedDose.note(presetID: "retatrutid", daysLate: 2).contains("onaylı"))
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

    func testPenMathConvertsMillilitresAndClicks() {
        XCTAssertEqual(PenMath.unitsToDraw(doseMg: 2, concentrationMgPerMl: 10), 20)
        XCTAssertEqual(PenMath.volumeMl(doseMg: 2, concentrationMgPerMl: 10), 0.2)
        XCTAssertEqual(PenMath.dosesRemaining(volumeMl: 2, concentrationMgPerMl: 10, doseMg: 2), 10)
        XCTAssertNil(PenMath.unitsToDraw(doseMg: 0, concentrationMgPerMl: 10))
        XCTAssertNil(PenMath.dosesRemaining(volumeMl: -1, concentrationMgPerMl: 10, doseMg: 2))
        XCTAssertEqual(PenMath.doseFromClicks(clicks: 4, mgPerClick: 0.25), 1)
        XCTAssertEqual(PenMath.wholeClicks(doseMg: 1, mgPerClick: 0.25), 4)
        XCTAssertNil(PenMath.wholeClicks(doseMg: 1, mgPerClick: 0.3))
        XCTAssertNil(PenMath.doseFromClicks(clicks: 0, mgPerClick: 0.25))
    }

    func testSymptomTrendCountsTheRecentWindow() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let notes = [
            SymptomNote(date: day(-40, from: now), kind: "Bulantı", severity: "Şiddetli"),
            SymptomNote(date: day(-3, from: now), kind: "Bulantı", severity: "Hafif"),
            SymptomNote(date: day(-1, from: now), kind: "Bulantı", severity: "Orta"),
            SymptomNote(date: day(0, from: now), kind: "Yorgunluk", severity: "Hafif")
        ]
        let rows = SymptomTrend.recent(notes: notes, withinDays: 28, now: now, calendar: calendar)
        XCTAssertEqual(rows.map(\.kind), ["Bulantı", "Yorgunluk"])
        XCTAssertEqual(rows[0].count, 2)
        XCTAssertEqual(rows[0].latestSeverity, "Orta")
        XCTAssertTrue(SymptomTrend.recent(notes: notes, withinDays: 0, now: now, calendar: calendar).isEmpty)
    }

    func testHabitDayKeepsOneIndexPerDay() {
        let now = Date(timeIntervalSince1970: 1_764_201_600)
        let dates = [day(-1, from: now), day(0, hour: 8, from: now), day(0, hour: 21, from: now)]
        XCTAssertEqual(HabitDay.sameDayIndex(in: dates, on: now, calendar: calendar), 2)
        XCTAssertNil(HabitDay.sameDayIndex(in: dates, on: day(-3, from: now), calendar: calendar))
    }

    private func flatWeights(now: Date) -> [WeightEntry] {
        [
            WeightEntry(date: day(-18, from: now), kg: 90.4),
            WeightEntry(date: day(-11, from: now), kg: 90.2),
            WeightEntry(date: day(-4, from: now), kg: 90.5)
        ]
    }
}
