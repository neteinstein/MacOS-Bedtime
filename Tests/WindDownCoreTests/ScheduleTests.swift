import WindDownCore
import XCTest

final class ScheduleTests: XCTestCase {
    func testTheTestCalendarStartsOnAMonday() {
        XCTAssertEqual(lisbon.component(.weekday, from: at(23, 12)), Weekday.monday.rawValue)
    }

    func testAnOvernightRuleEndsTheNextMorning() {
        let rule = bare(start: time(22, 30), end: time(7))
        let night = rule.occurrence(startingOn: at(23, 12), calendar: lisbon)
        XCTAssertEqual(night?.start, at(23, 22, 30))
        XCTAssertEqual(night?.end, at(24, 7))
        XCTAssertTrue(rule.endsNextDay)
        XCTAssertEqual(rule.durationMinutes, 8 * 60 + 30)
    }

    func testAnEveningRuleEndsTheSameDay() {
        let rule = bare(start: time(19), end: time(21, 15))
        let night = rule.occurrence(startingOn: at(23, 3), calendar: lisbon)
        XCTAssertEqual(night?.start, at(23, 19))
        XCTAssertEqual(night?.end, at(23, 21, 15))
        XCTAssertFalse(rule.endsNextDay)
    }

    func testARuleThatEndsWhenItStartsNeverRuns() {
        let rule = bare(start: time(22), end: time(22))
        XCTAssertEqual(rule.durationMinutes, 0)
        XCTAssertFalse(rule.canRun)
        XCTAssertTrue(rule.occurrences(from: at(23, 0), to: at(30, 0), calendar: lisbon).isEmpty)
        XCTAssertFalse(rule.problems.isEmpty)
    }

    func testOnlyTheChosenStartDaysCount() {
        // Sunday to Thursday nights.
        let rule = bare(days: [.sunday, .monday, .tuesday, .wednesday, .thursday])
        let nights = rule.occurrences(from: at(23, 0), to: at(30, 0), calendar: lisbon)
        // Sunday night is still on at midnight; then Mon 23 … Thu 26, and Sun 29.
        XCTAssertEqual(nights.map(\.start), [at(22, 22, 30), at(23, 22, 30), at(24, 22, 30), at(25, 22, 30), at(26, 22, 30), at(29, 22, 30)])
    }

    func testANightThatStartedTheDayBeforeIsIncluded() {
        let rule = bare(days: [.sunday])
        // Monday 03:00 is still Sunday night.
        let nights = rule.occurrences(from: at(23, 3), to: at(23, 4), calendar: lisbon)
        XCTAssertEqual(nights.map(\.start), [at(22, 22, 30)])
    }

    func testDisabledRulesHaveNoNights() {
        var rule = bare()
        rule.isEnabled = false
        XCTAssertTrue(rule.occurrences(from: at(23, 0), to: at(30, 0), calendar: lisbon).isEmpty)
    }

    func testTheClockTimeHoldsAcrossDaylightSavingTime() {
        // Lisbon goes back an hour at 02:00 on Sunday 25 October 2026.
        let rule = bare(start: time(22, 30), end: time(7))
        let night = rule.occurrence(startingOn: date(2026, 10, 24, 12), calendar: lisbon)!
        XCTAssertEqual(lisbon.component(.hour, from: night.end), 7)
        // The night is an hour longer.
        XCTAssertEqual(night.end.timeIntervalSince(night.start), 9.5 * 3600)
    }

    func testAStartInTheSkippedHourMovesLater() {
        // Lisbon skips 01:00–02:00 on Sunday 29 March 2026.
        let rule = bare(start: time(1, 30), end: time(6))
        let night = rule.occurrence(startingOn: date(2026, 3, 29, 12), calendar: lisbon)
        XCTAssertNotNil(night)
        XCTAssertGreaterThanOrEqual(lisbon.component(.hour, from: night!.start), 2)
    }

    func testOccurrenceKeysTellNightsApart() {
        let rule = bare()
        let nights = rule.occurrences(from: at(23, 0), to: at(26, 0), calendar: lisbon)
        XCTAssertEqual(Set(nights.map(\.key)).count, nights.count)
    }
}
