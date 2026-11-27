import XCTest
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

    private func flatWeights(now: Date) -> [WeightEntry] {
        [
            WeightEntry(date: day(-18, from: now), kg: 90.4),
            WeightEntry(date: day(-11, from: now), kg: 90.2),
            WeightEntry(date: day(-4, from: now), kg: 90.5)
        ]
    }
}
