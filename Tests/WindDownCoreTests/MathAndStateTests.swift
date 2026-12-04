import WindDownCore
import XCTest

final class ScreenMathTests: XCTestCase {
    func testNoDimAndNoWarmthKeepsTheScreen() {
        let channels = ScreenMath.channels(dim: 0, warmth: 0)
        XCTAssertEqual(channels.red, 1, accuracy: 0.0001)
        XCTAssertEqual(channels.green, 1, accuracy: 0.0001)
        XCTAssertEqual(channels.blue, 1, accuracy: 0.0001)
    }

    func testDimScalesEveryChannel() {
        let channels = ScreenMath.channels(dim: 0.4, warmth: 0)
        XCTAssertEqual(channels.red, 0.6, accuracy: 0.0001)
        XCTAssertEqual(channels.green, 0.6, accuracy: 0.0001)
        XCTAssertEqual(channels.blue, 0.6, accuracy: 0.0001)
    }

    func testWarmthTakesBlueDownMoreThanGreen() {
        let channels = ScreenMath.channels(dim: 0, warmth: 1)
        XCTAssertEqual(channels.red, 1, accuracy: 0.0001)
        XCTAssertLessThan(channels.green, 1)
        XCTAssertLessThan(channels.blue, channels.green)
        XCTAssertGreaterThan(channels.blue, 0.2)
    }

    func testWarmthGrowsSteadily() {
        let blues = stride(from: 0.0, through: 1.0, by: 0.1).map { ScreenMath.channels(dim: 0, warmth: $0).blue }
        XCTAssertEqual(blues, blues.sorted(by: >))
    }

    func testDimNeverGoesBlack() {
        XCTAssertEqual(ScreenMath.channels(dim: 1, warmth: 0).red, 1 - Rule.maxDim, accuracy: 0.0001)
    }

    func testKelvinRange() {
        XCTAssertEqual(ScreenMath.kelvin(forWarmth: 0), 6500)
        XCTAssertEqual(ScreenMath.kelvin(forWarmth: 1), 2300)
        XCTAssertEqual(ScreenMath.kelvin(forWarmth: 2), 2300)
    }

    func testTablesScale() {
        let table = ScreenMath.identityTable(count: 3)
        XCTAssertEqual(table, [0, 0.5, 1])
        XCTAssertEqual(ScreenMath.scaled(table, by: 0.5), [0, 0.25, 0.5])
    }
}

final class SoundTests: XCTestCase {
    func testTheVolumeComesDownInACurve() {
        XCTAssertEqual(SoundMath.volume(previous: 0.8, silence: 0), 0.8, accuracy: 0.0001)
        XCTAssertEqual(SoundMath.volume(previous: 0.8, silence: 0.5), 0.2, accuracy: 0.0001)
        XCTAssertEqual(SoundMath.volume(previous: 0.8, silence: 1), 0, accuracy: 0.0001)
    }

    func testFullSilenceMutes() {
        let target = SoundHold.target(before: .init(volume: 0.5, muted: false), silence: 1)
        XCTAssertTrue(target.muted)
        let halfway = SoundHold.target(before: .init(volume: 0.5, muted: false), silence: 0.5)
        XCTAssertFalse(halfway.muted)
        XCTAssertEqual(halfway.volume ?? 0, 0.125, accuracy: 0.0001)
    }

    func testADeviceWithoutVolumeIsOnlyMuted() {
        let target = SoundHold.target(before: .init(volume: nil, muted: false), silence: 1)
        XCTAssertNil(target.volume)
        XCTAssertTrue(target.muted)
    }

    func testTheUsersOwnChangesAreNoticed() {
        let hold = SoundHold(lastSet: .init(volume: 0.3, muted: false))
        XCTAssertFalse(hold.changedByUser(.init(volume: 0.305, muted: false)), "devices round what they're given")
        XCTAssertTrue(hold.changedByUser(.init(volume: 0.5, muted: false)))
        XCTAssertTrue(hold.changedByUser(.init(volume: 0.3, muted: true)))
        let muted = SoundHold(lastSet: .init(volume: 0, muted: true))
        XCTAssertTrue(muted.changedByUser(.init(volume: 0, muted: false)), "unmuted")
        XCTAssertFalse(muted.changedByUser(.init(volume: 0.4, muted: true)), "the volume behind a mute doesn't count")
        XCTAssertFalse(SoundHold().changedByUser(.init(volume: 1, muted: false)), "nothing set yet")
    }
}

final class EngineStateTests: XCTestCase {
    func testStateRoundTrips() throws {
        var state = EngineState()
        state.session = Session(ruleID: UUID(), ruleName: "Weeknights", occurrenceKey: "k", end: at(24, 7),
                                quitApps: [AppRef(bundleID: "com.tinyspeck.slackmacgap", name: "Slack")], reopensApps: true,
                                focusOffShortcut: "Focus off")
        state.sound = SoundHold(previous: ["BuiltIn": .init(volume: 0.6, muted: false)], lastSet: .init(volume: 0, muted: true))
        state.appearance = AppearanceHold(wasDark: false)
        state.grayscaleOn = true
        state.shownEvents = ["a": at(23, 22)]
        let data = try JSONEncoder().encode(state)
        XCTAssertEqual(try JSONDecoder().decode(EngineState.self, from: data), state)
    }

    func testAnEmptyFileReadsAsNothingHeld() throws {
        XCTAssertEqual(try JSONDecoder().decode(EngineState.self, from: Data("{}".utf8)), EngineState())
    }

    func testOldEventsAreForgotten() {
        var state = EngineState(shownEvents: ["old": at(21, 22), "new": at(23, 22)])
        state.forgetOldEvents(now: at(23, 23))
        XCTAssertEqual(Array(state.shownEvents.keys), ["new"])
    }
}

final class RuleCodingTests: XCTestCase {
    func testRulesRoundTrip() throws {
        let rules = Rule.samples()
        let data = try JSONEncoder().encode(rules)
        XCTAssertEqual(try JSONDecoder().decode([Rule].self, from: data), rules)
    }

    func testMissingSettingsTakeTheirDefaults() throws {
        let json = #"{"name": "Old", "days": [1, 2], "start": {"hour": 23, "minute": 0}, "end": {"hour": 6, "minute": 30}}"#
        let rule = try JSONDecoder().decode(Rule.self, from: Data(json.utf8))
        XCTAssertEqual(rule.name, "Old")
        XCTAssertEqual(rule.days, [.sunday, .monday])
        XCTAssertEqual(rule.start, time(23))
        XCTAssertEqual(rule.end, time(6, 30))
        XCTAssertEqual(rule.fadeInMinutes, Rule(name: "").fadeInMinutes)
        XCTAssertTrue(rule.mutesSound)
        XCTAssertEqual(rule.reminderStyle, .notification)
    }

    func testProblems() {
        var rule = bare()
        XCTAssertTrue(rule.problems.isEmpty)
        rule.setsFocus = true
        rule.quitsApps = true
        XCTAssertEqual(rule.problems.count, 2)
        // Missing shortcuts and apps don't stop the rest of the rule.
        XCTAssertTrue(rule.canRun)
    }

    func testTimeOfDayClamps() {
        XCTAssertEqual(TimeOfDay(hour: 25, minute: -3), time(23, 0))
        XCTAssertEqual(time(7, 5).text, "07:05")
    }
}
