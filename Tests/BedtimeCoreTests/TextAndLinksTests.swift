import BedtimeCore
import XCTest

final class FormattingTests: XCTestCase {
    func testDays() {
        XCTAssertEqual(Formatting.days(Set(Weekday.allCases)), "Every day")
        XCTAssertEqual(Formatting.days(Weekday.weekdays), "Weekdays")
        XCTAssertEqual(Formatting.days(Weekday.weekend), "Weekends")
        XCTAssertEqual(Formatting.days([.sunday, .monday, .tuesday, .wednesday, .thursday]), "Sun–Thu")
        XCTAssertEqual(Formatting.days([.friday, .saturday]), "Fri, Sat")
        XCTAssertEqual(Formatting.days([.monday, .wednesday, .friday]), "Mon, Wed, Fri")
        XCTAssertEqual(Formatting.days([]), "No days")
        // With the week starting on Sunday, the same days read the same.
        XCTAssertEqual(Formatting.days([.sunday, .monday, .tuesday, .wednesday, .thursday], firstWeekday: 1), "Sun–Thu")
        // A run across the week's end.
        XCTAssertEqual(Formatting.days([.friday, .saturday, .sunday], firstWeekday: 2), "Fri–Sun")
        XCTAssertEqual(Formatting.days([.friday, .saturday, .sunday], firstWeekday: 1), "Fri–Sun")
    }

    func testDurations() {
        XCTAssertEqual(Formatting.duration(minutes: 510), "8h 30m")
        XCTAssertEqual(Formatting.duration(minutes: 45), "45m")
        XCTAssertEqual(Formatting.duration(minutes: 120), "2h")
        XCTAssertEqual(Formatting.duration(minutes: -5), "0m")
    }

    func testCountdowns() {
        let now = at(23, 21)
        XCTAssertEqual(Formatting.countdown(from: now, to: at(23, 22, 20)), "1h 20m")
        XCTAssertEqual(Formatting.countdown(from: now, to: now.addingTimeInterval(61)), "2m")
        XCTAssertEqual(Formatting.countdown(from: now, to: now.addingTimeInterval(30)), "<1m")
        XCTAssertEqual(Formatting.countdown(from: now, to: now), "now")
        XCTAssertEqual(Formatting.clock(seconds: 42), "0:42")
        XCTAssertEqual(Formatting.clock(seconds: 60), "1:00")
    }

    func testNights() {
        let now = at(23, 15)
        XCTAssertEqual(Formatting.night(of: at(23, 22, 30), now: now, calendar: lisbon), "Tonight")
        // After midnight still belongs to tonight.
        XCTAssertEqual(Formatting.night(of: at(24, 0, 30), now: now, calendar: lisbon), "Tonight")
        XCTAssertEqual(Formatting.night(of: at(24, 22, 30), now: now, calendar: lisbon), "Tomorrow")
        XCTAssertEqual(Formatting.night(of: at(26, 22, 30), now: now, calendar: lisbon), "Thursday")
        // At 02:00, the night under way is tonight.
        XCTAssertEqual(Formatting.night(of: at(24, 2), now: at(24, 2), calendar: lisbon), "Tonight")
    }

    func testActions() {
        var rule = bare()
        XCTAssertEqual(Formatting.actions(of: rule), "Does nothing yet")
        rule.mutesSound = true
        rule.dimsScreen = true
        rule.dimAmount = 0.4
        rule.warmsScreen = true
        rule.quitsApps = true
        rule.apps = [AppRef(bundleID: "a", name: "Slack")]
        rule.sleepAction = .displays
        XCTAssertEqual(Formatting.actions(of: rule), "Mutes · Dims 40% · Warm · Quits Slack · Displays off")
    }

    func testWindow() {
        XCTAssertEqual(Formatting.window(bare()), "22:30 – 07:00")
    }
}

final class LinkTests: XCTestCase {
    func testLinks() {
        XCTAssertEqual(BedtimeLink(url: URL(string: "bedtime://snooze?minutes=30")!), .snooze(minutes: 30))
        XCTAssertEqual(BedtimeLink(url: URL(string: "bedtime://snooze")!), .snooze(minutes: 15))
        XCTAssertEqual(BedtimeLink(url: URL(string: "bedtime:snooze?minutes=5")!), .snooze(minutes: 5))
        XCTAssertEqual(BedtimeLink(url: URL(string: "BEDTIME://Skip")!), .skipTonight)
        XCTAssertEqual(BedtimeLink(url: URL(string: "bedtime://pause")!), .pause)
        XCTAssertEqual(BedtimeLink(url: URL(string: "bedtime://resume")!), .resume)
        XCTAssertEqual(BedtimeLink(url: URL(string: "bedtime://settings")!), .settings)
        XCTAssertNil(BedtimeLink(url: URL(string: "bedtime://snooze?minutes=0")!))
        XCTAssertNil(BedtimeLink(url: URL(string: "bedtime://explode")!))
        XCTAssertNil(BedtimeLink(url: URL(string: "https://example.com/snooze")!))
    }

    func testLinksRoundTrip() {
        for link in [BedtimeLink.snooze(minutes: 45), .skipTonight, .pause, .resume, .settings] {
            XCTAssertEqual(BedtimeLink(url: link.url), link)
        }
    }
}

final class UpdateAndSupportTests: XCTestCase {
    func testVersions() {
        XCTAssertTrue(UpdateCheck.isNewer("v1.0.1", than: "1.0.0"))
        XCTAssertTrue(UpdateCheck.isNewer("1.10", than: "1.9"))
        XCTAssertFalse(UpdateCheck.isNewer("1.2", than: "1.2.0"))
        XCTAssertFalse(UpdateCheck.isNewer("1.0.0-beta", than: "1.0.0"))
        XCTAssertFalse(UpdateCheck.isNewer("", than: "1.0.0"))
    }

    func testReleaseJSON() {
        let json = #"{"tag_name": "v1.2.0", "html_url": "https://github.com/neteinstein/MacOS-Bedtime/releases/tag/v1.2.0"}"#
        XCTAssertEqual(UpdateCheck.latest(fromReleaseJSON: Data(json.utf8))?.version, "v1.2.0")
        XCTAssertNil(UpdateCheck.latest(fromReleaseJSON: Data("{}".utf8)))
    }

    func testFormulaVersion() {
        XCTAssertEqual(UpdateCheck.version(fromFormula: "class Bedtime < Formula\n  version \"1.0.3\"\nend"), "1.0.3")
        XCTAssertNil(UpdateCheck.version(fromFormula: "class Bedtime < Formula\nend"))
    }

    func testHomebrewBundles() {
        XCTAssertTrue(UpdateCheck.isHomebrewBundle(URL(fileURLWithPath: "/opt/homebrew/Cellar/bedtime/1.0.0/Bedtime.app")))
        XCTAssertFalse(UpdateCheck.isHomebrewBundle(URL(fileURLWithPath: "/Applications/Bedtime.app")))
    }

    func testHomebrewPrefix() {
        let bundle = URL(fileURLWithPath: "/opt/homebrew/Cellar/bedtime/1.0.0/Bedtime.app")
        XCTAssertEqual(UpdateCheck.homebrewPrefix(ofBundle: bundle)?.path, "/opt/homebrew")
        XCTAssertNil(UpdateCheck.homebrewPrefix(ofBundle: URL(fileURLWithPath: "/Applications/Bedtime.app")))
    }

    func testUpdateScriptRunsAsHomebrewsOwnerWhenTheCellarIsntWritable() {
        let script = UpdateCheck.homebrewUpdateScript(prefix: "/opt/homebrew")
        XCTAssertTrue(script.hasPrefix("#!/bin/bash\nprefix='/opt/homebrew'\n"))
        XCTAssertTrue(script.contains(#"if [ -w "$prefix/Cellar" ]; then"#))
        XCTAssertTrue(script.contains(#"su -l "$owner" -c "'$brew' update && '$brew' upgrade bedtime""#))
        XCTAssertTrue(script.contains("Bedtime wasn't updated."))
        XCTAssertFalse(script.contains("set -e"), "a failure explains itself instead of just stopping")
    }

    func testShellQuoting() {
        XCTAssertEqual(UpdateCheck.shellQuoted("/opt/home brew"), "'/opt/home brew'")
        XCTAssertEqual(UpdateCheck.shellQuoted("it's"), #"'it'\''s'"#)
    }

    func testChecksAreDaily() {
        XCTAssertTrue(UpdateCheck.isDue(lastChecked: nil, now: at(23, 12)))
        XCTAssertFalse(UpdateCheck.isDue(lastChecked: at(23, 0), now: at(23, 12)))
        XCTAssertTrue(UpdateCheck.isDue(lastChecked: at(22, 11), now: at(23, 12)))
        XCTAssertTrue(UpdateCheck.isDue(lastChecked: at(25, 12), now: at(23, 12)), "a clock set back")
    }

    func testTheNudge() {
        let first = at(1, 12)
        XCTAssertFalse(SupportNudge.isDue(now: at(20, 12), firstRun: first, lastPutAway: nil, stopped: false))
        XCTAssertTrue(SupportNudge.isDue(now: date(2026, 12, 5, 12), firstRun: first, lastPutAway: nil, stopped: false))
        XCTAssertFalse(SupportNudge.isDue(now: date(2026, 12, 5, 12), firstRun: first, lastPutAway: nil, stopped: true))
        XCTAssertFalse(SupportNudge.isDue(now: date(2026, 12, 5, 12), firstRun: first, lastPutAway: date(2026, 12, 1, 12), stopped: false))
    }

    func testFeedbackBody() {
        let body = DebugLog.feedbackBody(version: "1.0.0", system: "macOS 15.1", log: "line")
        XCTAssertTrue(body.contains("Bedtime 1.0.0, macOS 15.1"))
        XCTAssertTrue(body.contains("```\nline\n```"))
        XCTAssertFalse(DebugLog.feedbackBody(version: "1.0.0", system: "macOS", log: "").contains("Debug log"))
        let url = DebugLog.newIssueURL(repo: URL(string: "https://github.com/neteinstein/MacOS-Bedtime")!, body: "a+b")
        XCTAssertEqual(url.absoluteString, "https://github.com/neteinstein/MacOS-Bedtime/issues/new?body=a%2Bb")
    }
}
