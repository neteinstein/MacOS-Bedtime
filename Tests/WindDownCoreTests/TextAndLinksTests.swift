import WindDownCore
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
        XCTAssertEqual(WindDownLink(url: URL(string: "winddown://snooze?minutes=30")!), .snooze(minutes: 30))
        XCTAssertEqual(WindDownLink(url: URL(string: "winddown://snooze")!), .snooze(minutes: 15))
        XCTAssertEqual(WindDownLink(url: URL(string: "winddown:snooze?minutes=5")!), .snooze(minutes: 5))
        XCTAssertEqual(WindDownLink(url: URL(string: "WINDDOWN://Skip")!), .skipTonight)
        XCTAssertEqual(WindDownLink(url: URL(string: "winddown://pause")!), .pause)
        XCTAssertEqual(WindDownLink(url: URL(string: "winddown://resume")!), .resume)
        XCTAssertEqual(WindDownLink(url: URL(string: "winddown://settings")!), .settings)
        XCTAssertNil(WindDownLink(url: URL(string: "winddown://snooze?minutes=0")!))
        XCTAssertNil(WindDownLink(url: URL(string: "winddown://explode")!))
        XCTAssertNil(WindDownLink(url: URL(string: "https://example.com/snooze")!))
    }

    /// Links made for the app when it was called Bedtime keep working.
    func testLegacyLinks() {
        XCTAssertEqual(WindDownLink(url: URL(string: "bedtime://snooze?minutes=30")!), .snooze(minutes: 30))
        XCTAssertEqual(WindDownLink(url: URL(string: "bedtime:skip")!), .skipTonight)
        XCTAssertEqual(WindDownLink(url: URL(string: "BEDTIME://Pause")!), .pause)
        XCTAssertNil(WindDownLink(url: URL(string: "bedtime://explode")!))
    }

    func testLinksRoundTrip() {
        for link in [WindDownLink.snooze(minutes: 45), .skipTonight, .pause, .resume, .settings] {
            XCTAssertEqual(WindDownLink(url: link.url), link)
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
        let json = #"{"tag_name": "v1.2.0", "html_url": "https://github.com/neteinstein/MacOS-Wind-down/releases/tag/v1.2.0"}"#
        XCTAssertEqual(UpdateCheck.latest(fromReleaseJSON: Data(json.utf8))?.version, "v1.2.0")
        XCTAssertNil(UpdateCheck.latest(fromReleaseJSON: Data("{}".utf8)))
    }

    func testFormulaVersion() {
        XCTAssertEqual(UpdateCheck.version(fromFormula: "class WindDown < Formula\n  version \"1.0.3\"\nend"), "1.0.3")
        XCTAssertNil(UpdateCheck.version(fromFormula: "class WindDown < Formula\nend"))
    }

    func testHomebrewBundles() {
        XCTAssertTrue(UpdateCheck.isHomebrewBundle(URL(fileURLWithPath: "/opt/homebrew/Cellar/wind-down/1.0.0/Wind-down.app")))
        XCTAssertFalse(UpdateCheck.isHomebrewBundle(URL(fileURLWithPath: "/Applications/Wind-down.app")))
    }

    func testHomebrewPrefix() {
        let bundle = URL(fileURLWithPath: "/opt/homebrew/Cellar/wind-down/1.0.0/Wind-down.app")
        XCTAssertEqual(UpdateCheck.homebrewPrefix(ofBundle: bundle)?.path, "/opt/homebrew")
        XCTAssertNil(UpdateCheck.homebrewPrefix(ofBundle: URL(fileURLWithPath: "/Applications/Wind-down.app")))
    }

    func testUpdateScriptRunsAsHomebrewsOwnerWhenTheCellarIsntWritable() {
        let script = UpdateCheck.homebrewUpdateScript(prefix: "/opt/homebrew")
        XCTAssertTrue(script.hasPrefix("#!/bin/bash\nprefix='/opt/homebrew'\n"))
        XCTAssertTrue(script.contains(#"if [ -w "$prefix/Cellar" ]; then"#))
        XCTAssertTrue(script.contains(#"su -l "$owner" -c "'$brew' update && '$brew' upgrade wind-down""#))
        XCTAssertTrue(script.contains("Wind-down wasn't updated."))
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
        XCTAssertTrue(body.contains("Wind-down 1.0.0, macOS 15.1"))
        XCTAssertTrue(body.contains("```\nline\n```"))
        XCTAssertFalse(DebugLog.feedbackBody(version: "1.0.0", system: "macOS", log: "").contains("Debug log"))
        let url = DebugLog.newIssueURL(repo: URL(string: "https://github.com/neteinstein/MacOS-Wind-down")!, body: "a+b")
        XCTAssertEqual(url.absoluteString, "https://github.com/neteinstein/MacOS-Wind-down/issues/new?body=a%2Bb")
    }
}

final class RenameTests: XCTestCase {
    func testCarriesBedtimesSettingsOverOnTheFirstRun() {
        let old: [String: Any] = ["rules": Data([1]), "showsCountdown": false, "debugLogging": true]
        let carried = Rename.settingsToCarryOver(old: old, current: ["debugLogging": false])
        XCTAssertEqual(Set(carried.keys), ["rules", "showsCountdown"], "a key Wind-down already has keeps its value")
    }

    func testLeavesWindDownsOwnRulesAlone() {
        let old: [String: Any] = ["rules": Data([1]), "showsCountdown": false]
        XCTAssertTrue(Rename.settingsToCarryOver(old: old, current: ["rules": Data([2])]).isEmpty)
    }

    func testNothingToCarryOverWithoutBedtime() {
        XCTAssertTrue(Rename.settingsToCarryOver(old: nil, current: [:]).isEmpty)
        XCTAssertTrue(Rename.settingsToCarryOver(old: [:], current: [:]).isEmpty)
    }
}
