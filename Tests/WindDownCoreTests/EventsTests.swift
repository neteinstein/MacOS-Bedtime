import WindDownCore
import XCTest

final class EventsTests: XCTestCase {
    private func due(_ rules: [Rule], _ after: Date, _ upTo: Date, _ overrides: Overrides = Overrides()) -> [NightEvent] {
        NightEvents.due(rules: rules, overrides: overrides, after: after, upTo: upTo, calendar: lisbon)
    }

    private func reminding(_ rule: Rule) -> Rule {
        var rule = rule
        rule.remindsToWindDown = true
        rule.windDownMinutes = 15
        rule.remindsAtBedtime = true
        return rule
    }

    func testRemindersComeBeforeAndAtBedtime() {
        let events = due([reminding(bare())], at(23, 12), at(24, 12))
        XCTAssertEqual(events.map(\.kind), [.windDown, .bedtime])
        XCTAssertEqual(events.map(\.date), [at(23, 22, 15), at(23, 22, 30)])
    }

    func testOnlyEventsInTheWindowAreDue() {
        let events = due([reminding(bare())], at(23, 22, 20), at(23, 22, 31))
        XCTAssertEqual(events.map(\.kind), [.bedtime])
    }

    func testSleepComesAfterTheStart() {
        var rule = bare()
        rule.sleepAction = .displays
        rule.sleepAfterMinutes = 45
        let events = due([rule], at(23, 12), at(24, 12))
        XCTAssertEqual(events.map(\.kind), [.sleep])
        XCTAssertEqual(events.first?.date, at(23, 23, 15))
    }

    func testSleepAfterTheEndIsDropped() {
        var rule = bare(start: time(22), end: time(22, 30))
        rule.sleepAction = .mac
        rule.sleepAfterMinutes = 45
        XCTAssertTrue(due([rule], at(23, 12), at(24, 12)).isEmpty)
    }

    func testASnoozeMovesTheReminders() {
        let rules = [reminding(bare())]
        let overrides = Overrides(snoozedUntil: at(23, 23))
        let events = due(rules, at(23, 22, 20), at(24, 12), overrides)
        XCTAssertEqual(events.map(\.date), [at(23, 22, 45), at(23, 23)])
        // A new bedtime, a new key: the reminder shows again.
        let before = due(rules, at(23, 12), at(24, 12))
        XCTAssertNotEqual(before.first?.key, events.first?.key)
    }

    func testASkippedNightHasNoEvents() {
        let events = due([reminding(bare())], at(23, 12), at(24, 12), Overrides(skippedUntil: at(24, 7)))
        XCTAssertTrue(events.isEmpty)
    }

    func testPausedHasNoEvents() {
        XCTAssertTrue(due([reminding(bare())], at(23, 12), at(24, 12), Overrides(paused: true)).isEmpty)
    }

    func testAnotherRulesNightHasNoReminders() {
        // "Always" wins every night; "Late" never comes on, so it never reminds.
        let always = bare("Always", start: time(21), end: time(8))
        let late = reminding(bare("Late", start: time(23), end: time(7)))
        XCTAssertTrue(due([always, late], at(23, 12), at(24, 12)).isEmpty)
    }

    func testNoWindDownReminderWhileANightIsOn() {
        // "Early" is on from 21:00 to 23:00; "Late" starts at 23:00 and would remind at 22:45.
        let early = bare("Early", start: time(21), end: time(23))
        let late = reminding(bare("Late", start: time(23), end: time(7)))
        let events = due([early, late], at(23, 12), at(24, 12))
        XCTAssertEqual(events.map(\.kind), [.bedtime])
        XCTAssertEqual(events.first?.rule.name, "Late")
    }
}
