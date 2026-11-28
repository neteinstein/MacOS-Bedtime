import Foundation

/// Text for the menu and Settings: rule summaries, countdowns, times.
public enum Formatting {
    /// "Every day", "Weekdays", "Weekends", "Sun–Thu", or "Mon, Wed, Fri": the days a rule starts on,
    /// in the week's order where the user lives.
    public static func days(_ days: Set<Weekday>, firstWeekday: Int = 2) -> String {
        if days.isEmpty { return "No days" }
        if days.count == 7 { return "Every day" }
        if days == Weekday.weekdays { return "Weekdays" }
        if days == Weekday.weekend { return "Weekends" }
        let order = Weekday.ordered(firstWeekday: firstWeekday)
        // A run of three or more days in a row reads as a range, wrapping around the week's end.
        let picked = order.map { days.contains($0) }
        if let range = singleRun(picked), range.count >= 3 {
            let first = order[range.first! % 7]
            let last = order[range.last! % 7]
            return "\(first.shortName)–\(last.shortName)"
        }
        return order.filter(days.contains).map(\.shortName).joined(separator: ", ")
    }

    /// The positions of the one run of `true` in `flags`, taken as a circle; nil when there are
    /// several runs (or none).
    static func singleRun(_ flags: [Bool]) -> [Int]? {
        let count = flags.count
        guard flags.contains(true), flags.contains(false) else { return nil }
        // Start right after a false, so a run that wraps is counted once.
        let startAfter = flags.firstIndex(of: false)!
        var runs: [[Int]] = []
        var current: [Int] = []
        for step in 1...count {
            let index = startAfter + step
            if flags[index % count] {
                current.append(index)
            } else if !current.isEmpty {
                runs.append(current)
                current = []
            }
        }
        if !current.isEmpty { runs.append(current) }
        return runs.count == 1 ? runs[0] : nil
    }

    /// "22:30 – 07:00", with the times in the user's style when a formatter is given.
    public static func window(_ rule: Rule, time: (TimeOfDay) -> String = { $0.text }) -> String {
        "\(time(rule.start)) – \(time(rule.end))"
    }

    /// "8h 30m", "45m", "2h": a length of time in minutes, rounded down to the minute.
    public static func duration(minutes: Int) -> String {
        let minutes = max(minutes, 0)
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        if rest == 0 { return "\(hours)h" }
        return "\(hours)h \(rest)m"
    }

    /// "1h 20m", "12m", "<1m": the time left until `date`. Rounded up, so "1m" shows until it's due.
    public static func countdown(from now: Date, to date: Date) -> String {
        let seconds = date.timeIntervalSince(now)
        if seconds <= 0 { return "now" }
        if seconds < 60 { return "<1m" }
        let minutes = Int((seconds / 60).rounded(.up))
        return duration(minutes: minutes)
    }

    /// "0:42", "1:00": a countdown in minutes and seconds, for the sleep countdown.
    public static func clock(seconds: Int) -> String {
        let seconds = max(seconds, 0)
        return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
    }

    /// "Tonight", "Tomorrow" or the week day, for when a night starts. A night that starts
    /// after midnight but before 6 belongs to the evening before.
    public static func night(of date: Date, now: Date, calendar: Calendar) -> String {
        func evening(_ day: Date) -> Date {
            let hour = calendar.component(.hour, from: day)
            let start = calendar.startOfDay(for: day)
            return hour < 6 ? (calendar.date(byAdding: .day, value: -1, to: start) ?? start) : start
        }
        let days = calendar.dateComponents([.day], from: evening(now), to: evening(date)).day ?? 0
        switch days {
        case ..<1: return "Tonight"
        case 1: return "Tomorrow"
        default:
            guard let weekday = Weekday(rawValue: calendar.component(.weekday, from: evening(date))) else { return "" }
            return ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][weekday.rawValue - 1]
        }
    }

    /// What a rule does, in a few words, for the rule list: "Mutes · Dims 40% · Warm · Quits 2 apps".
    public static func actions(of rule: Rule) -> String {
        var parts: [String] = []
        if rule.mutesSound { parts.append("Mutes") }
        if rule.dimsScreen, rule.dimAmount > 0 { parts.append("Dims \(Int((rule.dimAmount * 100).rounded()))%") }
        if rule.warmsScreen, rule.warmth > 0 { parts.append("Warm") }
        if rule.grayscale { parts.append("Grayscale") }
        if rule.darkMode { parts.append("Dark Mode") }
        if rule.setsFocus { parts.append("Focus") }
        if rule.quitsApps, !rule.apps.isEmpty {
            parts.append(rule.apps.count == 1 ? "Quits \(rule.apps[0].name)" : "Quits \(rule.apps.count) apps")
        }
        switch rule.sleepAction {
        case .none: break
        case .displays: parts.append("Displays off")
        case .mac: parts.append("Sleeps")
        }
        return parts.isEmpty ? "Does nothing yet" : parts.joined(separator: " · ")
    }
}
