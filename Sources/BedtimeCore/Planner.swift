import Foundation

/// What the user asked for tonight, over the rules: pause them all, push bedtime back, or skip it.
public struct Overrides: Codable, Equatable, Sendable {
    /// Every rule is off until this is switched back.
    public var paused: Bool
    /// Bedtime comes no earlier than this: a rule that starts before it starts at it instead.
    public var snoozedUntil: Date?
    /// Like `snoozedUntil`, but set to when tonight's rule ends, so the night is skipped.
    public var skippedUntil: Date?

    public init(paused: Bool = false, snoozedUntil: Date? = nil, skippedUntil: Date? = nil) {
        self.paused = paused
        self.snoozedUntil = snoozedUntil
        self.skippedUntil = skippedUntil
    }

    /// Nothing comes on before this.
    public var heldUntil: Date? {
        switch (snoozedUntil, skippedUntil) {
        case let (a?, b?): max(a, b)
        case let (a?, nil): a
        case let (nil, b?): b
        case (nil, nil): nil
        }
    }

    /// Without the snooze and the skip once they're over, so the menu doesn't mention them.
    public func pruned(now: Date) -> Overrides {
        var copy = self
        if let until = copy.snoozedUntil, until <= now { copy.snoozedUntil = nil }
        if let until = copy.skippedUntil, until <= now { copy.skippedUntil = nil }
        return copy
    }
}

/// Where a rule's night is.
public enum Phase: Equatable, Sendable {
    /// The screen and the sound are on their way to the rule's settings; how far, 0 to 1.
    case fadingIn(Double)
    /// The rule's settings hold.
    case full
    /// The rule ended and the screen and the sound are on their way back; how far back, 0 to 1.
    case fadingOut(Double)
}

/// The rule that's on now, and how far into its night.
public struct ActiveRule: Equatable, Sendable {
    public var rule: Rule
    public var occurrence: Occurrence
    /// When it came on: its start, or later after a snooze.
    public var effectiveStart: Date
    public var phase: Phase
    /// How much of the rule's dimming, warmth and silence applies, 0 to 1.
    public var intensity: Double

    /// Between its start and its end: what the rule turns on at its start (Focus, Dark Mode,
    /// grayscale, quitting apps) holds; after the end only the fade back is left.
    public var isInWindow: Bool {
        if case .fadingOut = phase { return false }
        return true
    }
}

/// The next time a rule comes on.
public struct Upcoming: Equatable, Sendable {
    public var rule: Rule
    public var occurrence: Occurrence
    /// After any snooze.
    public var effectiveStart: Date
}

/// What the Mac should look and sound like now.
public struct Effects: Equatable, Sendable {
    /// How far the sound is taken down, 0 to 1, where 1 is muted. nil leaves the sound alone.
    public var silence: Double?
    /// How much darker the screen is, 0 to `Rule.maxDim`.
    public var dim: Double
    /// How warm the colours are, 0 to 1.
    public var warmth: Double
    public var grayscale: Bool
    public var darkMode: Bool

    public init(silence: Double? = nil, dim: Double = 0, warmth: Double = 0, grayscale: Bool = false, darkMode: Bool = false) {
        self.silence = silence
        self.dim = dim
        self.warmth = warmth
        self.grayscale = grayscale
        self.darkMode = darkMode
    }

    public static let none = Effects()

    /// The screen's colours are changed.
    public var changesGamma: Bool { dim > 0.001 || warmth > 0.001 }
}

/// Works out, from the rules and tonight's overrides, which rule is on and what it does now.
public struct Plan: Equatable, Sendable {
    /// The rule on now, fading back included. nil when none is.
    public var active: ActiveRule?
    /// The next night of any rule after the one on now, if one starts within `lookAhead`.
    public var next: Upcoming?
    public var effects: Effects

    /// How far ahead the next bedtime is looked for.
    public static let lookAhead: TimeInterval = 8 * 24 * 3600

    public init(rules: [Rule], overrides: Overrides, now: Date, calendar: Calendar) {
        guard !overrides.paused else {
            active = nil
            next = nil
            effects = .none
            return
        }
        let held = overrides.heldUntil
        active = Self.active(rules: rules, held: held, at: now, calendar: calendar)
        next = Self.upcoming(rules: rules, held: held, after: now, excluding: active?.occurrence, calendar: calendar)
        effects = active.map(Self.effects) ?? .none
    }

    /// The rule on at `date`: the first in `rules` with a night that covers it, fading back
    /// included. Rules higher in the list win.
    public static func active(rules: [Rule], held: Date?, at date: Date, calendar: Calendar) -> ActiveRule? {
        for rule in rules where rule.canRun {
            let fadeOut = TimeInterval(max(rule.fadeOutMinutes, 0) * 60)
            let window = rule.occurrences(from: date.addingTimeInterval(-fadeOut - 1), to: date.addingTimeInterval(1),
                                          calendar: calendar)
            for occurrence in window {
                if let active = active(rule, occurrence, held: held, at: date) { return active }
            }
        }
        return nil
    }

    static func active(_ rule: Rule, _ occurrence: Occurrence, held: Date?, at date: Date) -> ActiveRule? {
        let effectiveStart = max(occurrence.start, held ?? occurrence.start)
        // Snoozed or skipped past its end: tonight doesn't happen.
        guard effectiveStart < occurrence.end, date >= effectiveStart else { return nil }
        let fadeIn = TimeInterval(max(rule.fadeInMinutes, 0) * 60)
        let fadeOut = TimeInterval(max(rule.fadeOutMinutes, 0) * 60)
        func rising(at time: Date) -> Double {
            fadeIn <= 0 ? 1 : min(1, max(0, time.timeIntervalSince(effectiveStart) / fadeIn))
        }
        if date < occurrence.end {
            let level = rising(at: date)
            return ActiveRule(rule: rule, occurrence: occurrence, effectiveStart: effectiveStart,
                              phase: level < 1 ? .fadingIn(level) : .full, intensity: level)
        }
        let since = date.timeIntervalSince(occurrence.end)
        guard since < fadeOut else { return nil }
        // A short night may end before it faded all the way in: the fade back starts from where it got to.
        let peak = rising(at: occurrence.end)
        let back = since / fadeOut
        return ActiveRule(rule: rule, occurrence: occurrence, effectiveStart: effectiveStart,
                          phase: .fadingOut(back), intensity: peak * (1 - back))
    }

    /// The first night, after `date`, that a rule comes on: skipped nights and nights another
    /// rule wins at their start are passed over.
    static func upcoming(rules: [Rule], held: Date?, after date: Date, excluding current: Occurrence?,
                         calendar: Calendar) -> Upcoming? {
        var candidates: [Upcoming] = []
        for rule in rules where rule.canRun {
            for occurrence in rule.occurrences(from: date, to: date.addingTimeInterval(lookAhead), calendar: calendar)
            where occurrence != current {
                let effectiveStart = max(occurrence.start, held ?? occurrence.start)
                guard effectiveStart < occurrence.end, effectiveStart > date else { continue }
                candidates.append(Upcoming(rule: rule, occurrence: occurrence, effectiveStart: effectiveStart))
            }
        }
        candidates.sort { $0.effectiveStart < $1.effectiveStart }
        // A night only counts if its rule is the one that wins when it starts.
        return candidates.first { candidate in
            let winner = active(rules: rules, held: held, at: candidate.effectiveStart, calendar: calendar)
            return winner?.occurrence == candidate.occurrence
        }
    }

    /// The next `count` nights that come on after `date`, for the menu's list: each one the
    /// night after the one before, so a long night hides the shorter ones it covers.
    public static func nights(rules: [Rule], overrides: Overrides, after date: Date, count: Int,
                              calendar: Calendar) -> [Upcoming] {
        guard !overrides.paused else { return [] }
        var nights: [Upcoming] = []
        var from = date
        var current = active(rules: rules, held: overrides.heldUntil, at: date, calendar: calendar)?.occurrence
        while nights.count < count,
              let next = upcoming(rules: rules, held: overrides.heldUntil, after: from, excluding: current, calendar: calendar) {
            nights.append(next)
            from = next.occurrence.end
            current = next.occurrence
        }
        return nights
    }

    static func effects(of active: ActiveRule) -> Effects {
        let rule = active.rule
        let level = active.intensity
        return Effects(
            silence: rule.mutesSound ? level : nil,
            dim: rule.dimsScreen ? min(max(rule.dimAmount, 0), Rule.maxDim) * level : 0,
            warmth: rule.warmsScreen ? min(max(rule.warmth, 0), 1) * level : 0,
            grayscale: rule.grayscale && active.isInWindow,
            darkMode: rule.darkMode && active.isInWindow
        )
    }
}

// MARK: - Snooze and skip

extension Overrides {
    /// Pushes bedtime back by `minutes`: from now while a rule is on, otherwise from when the next
    /// one comes on. Snoozing again adds to it.
    public func snoozing(minutes: Int, plan: Plan, now: Date) -> Overrides {
        var copy = self
        let base: Date
        if let active = plan.active, active.isInWindow {
            base = max(now, copy.snoozedUntil ?? now)
        } else if let next = plan.next {
            base = next.effectiveStart
        } else {
            base = now
        }
        copy.snoozedUntil = base.addingTimeInterval(TimeInterval(minutes * 60))
        return copy
    }

    /// Skips tonight: the rule on now, or the next one, until it ends.
    public func skippingTonight(plan: Plan) -> Overrides {
        var copy = self
        if let active = plan.active, active.isInWindow {
            copy.skippedUntil = active.occurrence.end
        } else if let next = plan.next {
            copy.skippedUntil = next.occurrence.end
        }
        return copy
    }

    /// Back to the rules as set: no snooze, no skip.
    public func resumed() -> Overrides {
        Overrides(paused: false, snoozedUntil: nil, skippedUntil: nil)
    }
}
