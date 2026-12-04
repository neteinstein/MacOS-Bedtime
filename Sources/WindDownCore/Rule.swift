import Foundation

/// A time on the clock, without a date: when a rule starts or ends.
public struct TimeOfDay: Codable, Hashable, Sendable, Comparable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    public var minutesSinceMidnight: Int { hour * 60 + minute }

    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool {
        lhs.minutesSinceMidnight < rhs.minutesSinceMidnight
    }

    /// "22:30", always on the 24-hour clock with two digits, for logs and tests.
    public var text: String { String(format: "%02d:%02d", hour, minute) }
}

/// A day of the week, numbered as `Calendar` numbers them (Sunday is 1).
public enum Weekday: Int, Codable, CaseIterable, Comparable, Sendable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday

    public static func < (lhs: Weekday, rhs: Weekday) -> Bool { lhs.rawValue < rhs.rawValue }

    public var shortName: String {
        ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][rawValue - 1]
    }

    /// One letter, for the day buttons in Settings.
    public var initial: String {
        ["S", "M", "T", "W", "T", "F", "S"][rawValue - 1]
    }

    /// The days in the order the week is laid out where the user lives: Monday first in most
    /// of Europe, Sunday first in the US.
    public static func ordered(firstWeekday: Int) -> [Weekday] {
        (0..<7).compactMap { Weekday(rawValue: (firstWeekday - 1 + $0) % 7 + 1) }
    }

    public static let weekdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    public static let weekend: Set<Weekday> = [.saturday, .sunday]
}

/// How a reminder shows.
public enum ReminderStyle: String, Codable, CaseIterable, Sendable {
    /// A macOS notification, with Snooze and Skip tonight.
    case notification
    /// A card in the middle of a blurred screen, with Snooze, Skip tonight and OK.
    case fullScreen
}

/// What a rule puts to sleep, if anything, a while after it starts.
public enum SleepAction: String, Codable, CaseIterable, Sendable {
    case none
    /// Turns the displays off; the Mac keeps running (downloads, music).
    case displays
    /// Puts the whole Mac to sleep.
    case mac
}

/// An app a rule quits, by bundle identifier, with its name for Settings and the logs.
public struct AppRef: Codable, Hashable, Identifiable, Sendable {
    public var bundleID: String
    public var name: String

    public var id: String { bundleID }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// One wind-down rule: when it's on, and what it does to the Mac while it is.
///
/// Rules are kept in an order. When two are on at once, the one higher in the list wins
/// outright: its settings are used and the other's are ignored until it ends.
public struct Rule: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var isEnabled: Bool
    /// The days the rule *starts* on. A rule from 22:30 to 07:00 on Sunday ends on Monday morning.
    public var days: Set<Weekday>
    public var start: TimeOfDay
    /// When the rule ends. At or before `start` means the next day.
    public var end: TimeOfDay
    /// How long the screen and the sound take to reach the rule's settings, from the start. 0 is at once.
    public var fadeInMinutes: Int
    /// How long they take to come back, from the end. 0 is at once.
    public var fadeOutMinutes: Int

    // Sound
    /// Mutes the sound while the rule is on, and puts back the volume it had when the rule ends.
    public var mutesSound: Bool

    // Screen
    public var dimsScreen: Bool
    /// How much darker the screen gets, 0.1 (a little) to 0.85 (very dark).
    public var dimAmount: Double
    public var warmsScreen: Bool
    /// How warm the colours get, 0 (none) to 1 (very warm, about 2300 K).
    public var warmth: Double
    public var grayscale: Bool
    public var darkMode: Bool

    // Focus
    /// Runs `focusOnShortcut` at the start and `focusOffShortcut` at the end. macOS has no
    /// public way to set a Focus, so the user makes two shortcuts with Shortcuts' Set Focus action.
    public var setsFocus: Bool
    public var focusOnShortcut: String
    public var focusOffShortcut: String

    // Reminders
    public var remindsToWindDown: Bool
    /// How long before the start the wind-down reminder comes.
    public var windDownMinutes: Int
    public var remindsAtBedtime: Bool
    public var reminderStyle: ReminderStyle

    // Apps
    public var quitsApps: Bool
    public var apps: [AppRef]
    /// Opens again, when the rule ends, the apps it quit.
    public var reopensApps: Bool

    // Sleep
    public var sleepAction: SleepAction
    /// How long after the start the displays or the Mac go to sleep.
    public var sleepAfterMinutes: Int

    // Shortcuts and scripts
    public var startShortcut: String
    public var endShortcut: String
    /// Shell commands run with zsh at the start and at the end.
    public var startScript: String
    public var endScript: String

    public init(
        id: UUID = UUID(),
        name: String,
        isEnabled: Bool = true,
        days: Set<Weekday> = Set(Weekday.allCases),
        start: TimeOfDay = TimeOfDay(hour: 22, minute: 30),
        end: TimeOfDay = TimeOfDay(hour: 7, minute: 0),
        fadeInMinutes: Int = 30,
        fadeOutMinutes: Int = 0,
        mutesSound: Bool = true,
        dimsScreen: Bool = true,
        dimAmount: Double = 0.4,
        warmsScreen: Bool = true,
        warmth: Double = 0.5,
        grayscale: Bool = false,
        darkMode: Bool = false,
        setsFocus: Bool = false,
        focusOnShortcut: String = "",
        focusOffShortcut: String = "",
        remindsToWindDown: Bool = true,
        windDownMinutes: Int = 15,
        remindsAtBedtime: Bool = false,
        reminderStyle: ReminderStyle = .notification,
        quitsApps: Bool = false,
        apps: [AppRef] = [],
        reopensApps: Bool = true,
        sleepAction: SleepAction = .none,
        sleepAfterMinutes: Int = 30,
        startShortcut: String = "",
        endShortcut: String = "",
        startScript: String = "",
        endScript: String = ""
    ) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.days = days
        self.start = start
        self.end = end
        self.fadeInMinutes = fadeInMinutes
        self.fadeOutMinutes = fadeOutMinutes
        self.mutesSound = mutesSound
        self.dimsScreen = dimsScreen
        self.dimAmount = dimAmount
        self.warmsScreen = warmsScreen
        self.warmth = warmth
        self.grayscale = grayscale
        self.darkMode = darkMode
        self.setsFocus = setsFocus
        self.focusOnShortcut = focusOnShortcut
        self.focusOffShortcut = focusOffShortcut
        self.remindsToWindDown = remindsToWindDown
        self.windDownMinutes = windDownMinutes
        self.remindsAtBedtime = remindsAtBedtime
        self.reminderStyle = reminderStyle
        self.quitsApps = quitsApps
        self.apps = apps
        self.reopensApps = reopensApps
        self.sleepAction = sleepAction
        self.sleepAfterMinutes = sleepAfterMinutes
        self.startShortcut = startShortcut
        self.endShortcut = endShortcut
        self.startScript = startScript
        self.endScript = endScript
    }

    /// The most the screen is dimmed, so it never goes black.
    public static let maxDim = 0.85

    /// How long the rule lasts, in minutes: from the start to the next time the clock shows `end`.
    /// 0 when it ends when it starts, which Settings flags as a problem.
    public var durationMinutes: Int {
        let minutes = end.minutesSinceMidnight - start.minutesSinceMidnight
        return minutes < 0 ? minutes + 24 * 60 : minutes
    }

    /// Whether the rule ends on the day after the one it starts on.
    public var endsNextDay: Bool { end <= start }

    /// What's wrong with the rule, for Settings. A rule with problems never comes on.
    public var problems: [String] {
        var problems: [String] = []
        if days.isEmpty { problems.append("Pick at least one day.") }
        if durationMinutes == 0 { problems.append("It ends when it starts: pick a different end time.") }
        if setsFocus, focusOnShortcut.isEmpty { problems.append("Pick the shortcut that turns your Focus on.") }
        if quitsApps, apps.isEmpty { problems.append("Add the apps to quit.") }
        return problems
    }

    /// The rule can come on: enabled and nothing in `problems` that stops it.
    public var canRun: Bool { isEnabled && !days.isEmpty && durationMinutes > 0 }

    /// Whether the rule changes the screen's colours: dimming, warmth or grayscale.
    public var changesScreen: Bool { (dimsScreen && dimAmount > 0) || (warmsScreen && warmth > 0) || grayscale }

    /// The rules a new copy of Wind-down starts with.
    public static func samples() -> [Rule] {
        [
            Rule(name: "Weeknights",
                 days: [.sunday, .monday, .tuesday, .wednesday, .thursday],
                 start: TimeOfDay(hour: 22, minute: 30), end: TimeOfDay(hour: 7, minute: 0)),
            Rule(name: "Weekend",
                 days: [.friday, .saturday],
                 start: TimeOfDay(hour: 23, minute: 30), end: TimeOfDay(hour: 9, minute: 0)),
        ]
    }
}

// Reads rules saved by older versions, which lack the settings added since: each one missing
// takes its default.
extension Rule {
    private enum CodingKeys: String, CodingKey {
        case id, name, isEnabled, days, start, end, fadeInMinutes, fadeOutMinutes, mutesSound
        case dimsScreen, dimAmount, warmsScreen, warmth, grayscale, darkMode
        case setsFocus, focusOnShortcut, focusOffShortcut
        case remindsToWindDown, windDownMinutes, remindsAtBedtime, reminderStyle
        case quitsApps, apps, reopensApps, sleepAction, sleepAfterMinutes
        case startShortcut, endShortcut, startScript, endScript
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Rule(name: "")
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Bedtime"
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? d.isEnabled
        days = try c.decodeIfPresent(Set<Weekday>.self, forKey: .days) ?? d.days
        start = try c.decodeIfPresent(TimeOfDay.self, forKey: .start) ?? d.start
        end = try c.decodeIfPresent(TimeOfDay.self, forKey: .end) ?? d.end
        fadeInMinutes = try c.decodeIfPresent(Int.self, forKey: .fadeInMinutes) ?? d.fadeInMinutes
        fadeOutMinutes = try c.decodeIfPresent(Int.self, forKey: .fadeOutMinutes) ?? d.fadeOutMinutes
        mutesSound = try c.decodeIfPresent(Bool.self, forKey: .mutesSound) ?? d.mutesSound
        dimsScreen = try c.decodeIfPresent(Bool.self, forKey: .dimsScreen) ?? d.dimsScreen
        dimAmount = try c.decodeIfPresent(Double.self, forKey: .dimAmount) ?? d.dimAmount
        warmsScreen = try c.decodeIfPresent(Bool.self, forKey: .warmsScreen) ?? d.warmsScreen
        warmth = try c.decodeIfPresent(Double.self, forKey: .warmth) ?? d.warmth
        grayscale = try c.decodeIfPresent(Bool.self, forKey: .grayscale) ?? d.grayscale
        darkMode = try c.decodeIfPresent(Bool.self, forKey: .darkMode) ?? d.darkMode
        setsFocus = try c.decodeIfPresent(Bool.self, forKey: .setsFocus) ?? d.setsFocus
        focusOnShortcut = try c.decodeIfPresent(String.self, forKey: .focusOnShortcut) ?? d.focusOnShortcut
        focusOffShortcut = try c.decodeIfPresent(String.self, forKey: .focusOffShortcut) ?? d.focusOffShortcut
        remindsToWindDown = try c.decodeIfPresent(Bool.self, forKey: .remindsToWindDown) ?? d.remindsToWindDown
        windDownMinutes = try c.decodeIfPresent(Int.self, forKey: .windDownMinutes) ?? d.windDownMinutes
        remindsAtBedtime = try c.decodeIfPresent(Bool.self, forKey: .remindsAtBedtime) ?? d.remindsAtBedtime
        reminderStyle = try c.decodeIfPresent(ReminderStyle.self, forKey: .reminderStyle) ?? d.reminderStyle
        quitsApps = try c.decodeIfPresent(Bool.self, forKey: .quitsApps) ?? d.quitsApps
        apps = try c.decodeIfPresent([AppRef].self, forKey: .apps) ?? d.apps
        reopensApps = try c.decodeIfPresent(Bool.self, forKey: .reopensApps) ?? d.reopensApps
        sleepAction = try c.decodeIfPresent(SleepAction.self, forKey: .sleepAction) ?? d.sleepAction
        sleepAfterMinutes = try c.decodeIfPresent(Int.self, forKey: .sleepAfterMinutes) ?? d.sleepAfterMinutes
        startShortcut = try c.decodeIfPresent(String.self, forKey: .startShortcut) ?? d.startShortcut
        endShortcut = try c.decodeIfPresent(String.self, forKey: .endShortcut) ?? d.endShortcut
        startScript = try c.decodeIfPresent(String.self, forKey: .startScript) ?? d.startScript
        endScript = try c.decodeIfPresent(String.self, forKey: .endScript) ?? d.endScript
    }
}
