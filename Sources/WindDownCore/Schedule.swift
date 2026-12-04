import Foundation

/// One night of a rule: when it starts and ends on the calendar.
public struct Occurrence: Hashable, Codable, Sendable {
    public var ruleID: UUID
    public var start: Date
    public var end: Date

    public init(ruleID: UUID, start: Date, end: Date) {
        self.ruleID = ruleID
        self.start = start
        self.end = end
    }

    /// Names this night of this rule, to tell whether the night under way is still the same one.
    public var key: String { "\(ruleID.uuidString)@\(Int(start.timeIntervalSince1970))" }
}

extension Rule {
    /// The rule's nights that overlap `from ..< to`, in order. A night that started the day
    /// before `from` and is still on counts. Times follow the calendar's time zone, so a rule
    /// at 22:30 stays at 22:30 across a daylight saving change; a start that falls in the hour
    /// the clocks skip moves to the first time after it.
    public func occurrences(from: Date, to: Date, calendar: Calendar) -> [Occurrence] {
        guard canRun, from < to else { return [] }
        var result: [Occurrence] = []
        var day = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: from) ?? from)
        while day < to {
            if let weekday = Weekday(rawValue: calendar.component(.weekday, from: day)), days.contains(weekday),
               let occurrence = occurrence(startingOn: day, calendar: calendar),
               occurrence.end > from, occurrence.start < to {
                result.append(occurrence)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    /// The night that starts on the day of `day`, whatever its week day.
    public func occurrence(startingOn day: Date, calendar: Calendar) -> Occurrence? {
        let dayStart = calendar.startOfDay(for: day)
        guard let startDate = calendar.date(bySettingHour: start.hour, minute: start.minute, second: 0, of: dayStart),
              let endDay = endsNextDay ? calendar.date(byAdding: .day, value: 1, to: dayStart) : dayStart,
              let endDate = calendar.date(bySettingHour: end.hour, minute: end.minute, second: 0, of: endDay),
              endDate > startDate
        else { return nil }
        return Occurrence(ruleID: id, start: startDate, end: endDate)
    }
}
