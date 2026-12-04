import Foundation

/// Something that happens once in a rule's night, at a set time: a reminder, or the Mac going to sleep.
public struct NightEvent: Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// "Time to wind down": a while before bedtime.
        case windDown
        /// "Bedtime": as the rule comes on.
        case bedtime
        /// The displays or the Mac go to sleep, after a countdown.
        case sleep
    }

    public var kind: Kind
    public var rule: Rule
    public var occurrence: Occurrence
    /// When the rule comes on, after any snooze.
    public var effectiveStart: Date
    public var date: Date

    /// Names the event, so it's shown once. A snooze moves bedtime, and with it the key, so the
    /// reminder comes again before the new bedtime.
    public var key: String { "\(kind.rawValue)|\(occurrence.key)|\(Int(date.timeIntervalSince1970))" }
}

public enum NightEvents {
    /// An event is still shown this long after its time, for a Mac that was asleep or busy then.
    /// Later than that, last night's reminder waking the Mac in the morning would be noise.
    public static let staleAfter: TimeInterval = 10 * 60

    /// The events due in `after ..< upTo`, oldest first: the ones of nights that come on, for the
    /// rule that wins at their time.
    public static func due(rules: [Rule], overrides: Overrides, after: Date, upTo: Date, calendar: Calendar) -> [NightEvent] {
        guard !overrides.paused, after < upTo else { return [] }
        let held = overrides.heldUntil
        var events: [NightEvent] = []
        // Wide enough for a wind-down reminder up to a few hours early and a sleep a few hours late.
        let margin: TimeInterval = 6 * 3600
        for rule in rules where rule.canRun {
            for occurrence in rule.occurrences(from: after.addingTimeInterval(-margin), to: upTo.addingTimeInterval(margin),
                                               calendar: calendar) {
                let effectiveStart = max(occurrence.start, held ?? occurrence.start)
                guard effectiveStart < occurrence.end else { continue }
                var candidates: [(NightEvent.Kind, Date)] = []
                if rule.remindsToWindDown, rule.windDownMinutes > 0 {
                    candidates.append((.windDown, effectiveStart.addingTimeInterval(TimeInterval(-rule.windDownMinutes * 60))))
                }
                if rule.remindsAtBedtime { candidates.append((.bedtime, effectiveStart)) }
                if rule.sleepAction != .none {
                    let sleep = effectiveStart.addingTimeInterval(TimeInterval(max(rule.sleepAfterMinutes, 0) * 60))
                    if sleep < occurrence.end { candidates.append((.sleep, sleep)) }
                }
                for (kind, date) in candidates where date >= after && date < upTo {
                    // Only the rule that wins then: bedtime and its reminders belong to it.
                    let at = kind == .sleep ? date : effectiveStart
                    guard Plan.active(rules: rules, held: held, at: at, calendar: calendar)?.occurrence == occurrence
                    else { continue }
                    // A wind-down reminder can't come while the night is already on.
                    if kind == .windDown,
                       let current = Plan.active(rules: rules, held: held, at: date, calendar: calendar), current.isInWindow {
                        continue
                    }
                    events.append(NightEvent(kind: kind, rule: rule, occurrence: occurrence,
                                             effectiveStart: effectiveStart, date: date))
                }
            }
        }
        return events.sorted { $0.date < $1.date }
    }
}
