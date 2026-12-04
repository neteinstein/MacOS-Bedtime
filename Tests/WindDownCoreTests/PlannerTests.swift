import WindDownCore
import XCTest

final class PlannerTests: XCTestCase {
    private func plan(_ rules: [Rule], _ now: Date, _ overrides: Overrides = Overrides()) -> Plan {
        Plan(rules: rules, overrides: overrides, now: now, calendar: lisbon)
    }

    // MARK: Active rule

    func testNothingIsOnDuringTheDay() {
        let p = plan([bare()], at(23, 15))
        XCTAssertNil(p.active)
        XCTAssertEqual(p.effects, .none)
        XCTAssertEqual(p.next?.effectiveStart, at(23, 22, 30))
    }

    func testAnInstantRuleIsFullyOnAtItsStart() {
        var rule = bare()
        rule.mutesSound = true
        rule.dimsScreen = true
        rule.dimAmount = 0.5
        let p = plan([rule], at(23, 22, 30))
        XCTAssertEqual(p.active?.phase, .full)
        XCTAssertEqual(p.effects.silence, 1)
        XCTAssertEqual(p.effects.dim, 0.5, accuracy: 0.0001)
    }

    func testARuleIsOffAtItsEnd() {
        let p = plan([bare()], at(24, 7))
        XCTAssertNil(p.active)
    }

    func testFadingInRampsUpFromTheStart() {
        var rule = bare(fadeIn: 30)
        rule.dimsScreen = true
        rule.dimAmount = 0.6
        rule.mutesSound = true
        let p = plan([rule], at(23, 22, 45))
        XCTAssertEqual(p.active?.phase, .fadingIn(0.5))
        XCTAssertEqual(p.effects.dim, 0.3, accuracy: 0.0001)
        XCTAssertEqual(p.effects.silence ?? 0, 0.5, accuracy: 0.0001)
        XCTAssertEqual(plan([rule], at(23, 23, 0)).active?.phase, .full)
    }

    func testFadingOutStartsAtTheEnd() {
        var rule = bare(fadeOut: 20)
        rule.warmsScreen = true
        rule.warmth = 1
        rule.darkMode = true
        let p = plan([rule], at(24, 7, 5))
        XCTAssertEqual(p.active?.phase, .fadingOut(0.25))
        XCTAssertEqual(p.effects.warmth, 0.75, accuracy: 0.0001)
        // What's switched at the start is switched back at the end, not faded.
        XCTAssertFalse(p.effects.darkMode)
        XCTAssertEqual(p.active?.isInWindow, false)
        XCTAssertNil(plan([rule], at(24, 7, 20)).active)
    }

    func testAShortNightFadesBackFromWhereItGot() {
        var rule = bare(start: time(22), end: time(22, 10), fadeIn: 20, fadeOut: 10)
        rule.dimsScreen = true
        rule.dimAmount = 0.8
        // It reached half way by its end.
        let p = plan([rule], at(23, 22, 15))
        XCTAssertEqual(p.active?.intensity ?? 0, 0.25, accuracy: 0.0001)
    }

    func testTheRuleHigherInTheListWins() {
        var first = bare("Late", start: time(23, 30))
        first.dimsScreen = true
        first.dimAmount = 0.7
        var second = bare("Early", start: time(22))
        second.dimsScreen = true
        second.dimAmount = 0.2
        // Only the second is on yet.
        XCTAssertEqual(plan([first, second], at(23, 22, 30)).active?.rule.name, "Early")
        // Both are on: the first wins outright.
        let p = plan([first, second], at(23, 23, 45))
        XCTAssertEqual(p.active?.rule.name, "Late")
        XCTAssertEqual(p.effects.dim, 0.7, accuracy: 0.0001)
        // Reordered, the second wins.
        XCTAssertEqual(plan([second, first], at(23, 23, 45)).active?.rule.name, "Early")
    }

    func testBinaryEffectsHoldThroughTheFadeIn() {
        var rule = bare(fadeIn: 60)
        rule.grayscale = true
        rule.darkMode = true
        let p = plan([rule], at(23, 22, 31))
        XCTAssertTrue(p.effects.grayscale)
        XCTAssertTrue(p.effects.darkMode)
    }

    func testDimIsCapped() {
        var rule = bare()
        rule.dimsScreen = true
        rule.dimAmount = 1
        XCTAssertEqual(plan([rule], at(23, 23)).effects.dim, Rule.maxDim, accuracy: 0.0001)
    }

    func testARuleThatDoesntMuteLeavesTheSoundAlone() {
        XCTAssertNil(plan([bare()], at(23, 23)).effects.silence)
    }

    // MARK: Overrides

    func testPausedTurnsEverythingOff() {
        let p = plan([bare()], at(23, 23), Overrides(paused: true))
        XCTAssertNil(p.active)
        XCTAssertNil(p.next)
    }

    func testSnoozingDuringTheNightTurnsItOffForAWhile() {
        let rules = [bare(fadeIn: 10)]
        let now = at(23, 23)
        let overrides = Overrides().snoozing(minutes: 30, plan: plan(rules, now), now: now)
        XCTAssertEqual(overrides.snoozedUntil, at(23, 23, 30))
        XCTAssertNil(plan(rules, now, overrides).active)
        // It comes back at the end of the snooze, fading in again from there.
        let back = plan(rules, at(23, 23, 35), overrides)
        XCTAssertEqual(back.active?.effectiveStart, at(23, 23, 30))
        XCTAssertEqual(back.active?.phase, .fadingIn(0.5))
    }

    func testSnoozingBeforeBedtimeMovesBedtime() {
        let rules = [bare()]
        let now = at(23, 22, 20)
        let overrides = Overrides().snoozing(minutes: 15, plan: plan(rules, now), now: now)
        XCTAssertEqual(overrides.snoozedUntil, at(23, 22, 45))
        XCTAssertEqual(plan(rules, now, overrides).next?.effectiveStart, at(23, 22, 45))
        XCTAssertNil(plan(rules, at(23, 22, 40), overrides).active)
    }

    func testSnoozingAgainAddsToIt() {
        let rules = [bare()]
        let now = at(23, 22, 20)
        let once = Overrides().snoozing(minutes: 15, plan: plan(rules, now), now: now)
        let twice = once.snoozing(minutes: 30, plan: plan(rules, now, once), now: now)
        XCTAssertEqual(twice.snoozedUntil, at(23, 23, 15))
    }

    func testSkippingTonightDuringTheNight() {
        let rules = [bare()]
        let now = at(23, 23)
        let overrides = Overrides().skippingTonight(plan: plan(rules, now))
        XCTAssertEqual(overrides.skippedUntil, at(24, 7))
        XCTAssertNil(plan(rules, now, overrides).active)
        // Tomorrow night comes as usual.
        let tomorrow = plan(rules, at(24, 12), overrides.pruned(now: at(24, 12)))
        XCTAssertEqual(tomorrow.next?.effectiveStart, at(24, 22, 30))
    }

    func testSkippingTonightBeforeBedtime() {
        let rules = [bare()]
        let now = at(23, 20)
        let overrides = Overrides().skippingTonight(plan: plan(rules, now))
        XCTAssertEqual(overrides.skippedUntil, at(24, 7))
        XCTAssertNil(plan(rules, at(23, 23), overrides).active)
        XCTAssertEqual(plan(rules, now, overrides).next?.effectiveStart, at(24, 22, 30))
    }

    func testResumingUndoesEverything() {
        let overrides = Overrides(paused: true, snoozedUntil: at(23, 23), skippedUntil: at(24, 7)).resumed()
        XCTAssertEqual(overrides, Overrides())
    }

    func testPruningDropsWhatsOver() {
        let overrides = Overrides(snoozedUntil: at(23, 23), skippedUntil: at(24, 7))
        XCTAssertEqual(overrides.pruned(now: at(23, 23, 30)), Overrides(skippedUntil: at(24, 7)))
        XCTAssertEqual(overrides.pruned(now: at(24, 8)), Overrides())
    }

    // MARK: Next bedtime

    func testTheNextBedtimeSkipsNightsAnotherRuleWins() {
        // "Always" is on every night from 21:00 and wins; "Late" at 23:00 never gets a night of its own.
        let always = bare("Always", start: time(21), end: time(8))
        let late = bare("Late", start: time(23), end: time(7))
        let p = plan([always, late], at(23, 12))
        XCTAssertEqual(p.next?.rule.name, "Always")
        XCTAssertEqual(p.next?.effectiveStart, at(23, 21))
    }

    func testTheNextBedtimeLooksPastTheNightUnderWay() {
        let p = plan([bare()], at(23, 23))
        XCTAssertEqual(p.next?.effectiveStart, at(24, 22, 30))
    }

    func testRulesWithProblemsAreIgnored() {
        let p = plan([bare(days: [])], at(23, 23))
        XCTAssertNil(p.active)
        XCTAssertNil(p.next)
    }

    func testTheNextNights() {
        let weeknights = bare("Weeknights", days: [.sunday, .monday, .tuesday, .wednesday, .thursday])
        let weekend = bare("Weekend", days: [.friday, .saturday], start: time(23, 30), end: time(9))
        // Wednesday afternoon.
        let nights = Plan.nights(rules: [weeknights, weekend], overrides: Overrides(), after: at(25, 15), count: 4,
                                 calendar: lisbon)
        XCTAssertEqual(nights.map(\.rule.name), ["Weeknights", "Weeknights", "Weekend", "Weekend"])
        XCTAssertEqual(nights.map(\.effectiveStart), [at(25, 22, 30), at(26, 22, 30), at(27, 23, 30), at(28, 23, 30)])
        // During a night, the list starts with the next one.
        let during = Plan.nights(rules: [weeknights], overrides: Overrides(), after: at(25, 23), count: 1, calendar: lisbon)
        XCTAssertEqual(during.first?.effectiveStart, at(26, 22, 30))
        // A rule higher up that takes over during a night is listed when it does.
        let late = bare("Late", start: time(23, 30), end: time(7))
        let both = Plan.nights(rules: [late, weeknights], overrides: Overrides(), after: at(25, 15), count: 3, calendar: lisbon)
        XCTAssertEqual(both.map(\.rule.name), ["Weeknights", "Late", "Weeknights"])
        XCTAssertEqual(both.map(\.effectiveStart), [at(25, 22, 30), at(25, 23, 30), at(26, 22, 30)])
        XCTAssertTrue(Plan.nights(rules: [weeknights], overrides: Overrides(paused: true), after: at(25, 15), count: 3,
                                  calendar: lisbon).isEmpty)
    }
}
