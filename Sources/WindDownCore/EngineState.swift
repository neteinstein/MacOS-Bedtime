import Foundation

/// What Wind-down changed on the Mac and has to put back, saved to a file as it changes, so a
/// restart, a crash or a night the Mac slept through still ends with everything as it was.
public struct EngineState: Codable, Equatable, Sendable {
    /// The night under way, between its start and its end.
    public var session: Session?
    /// The volume Wind-down took down, until it's back.
    public var sound: SoundHold?
    /// The appearance Wind-down switched to Dark, until it's back.
    public var appearance: AppearanceHold?
    /// Whether Wind-down turned grayscale on, until it's off again.
    public var grayscaleOn: Bool
    /// Events already shown, by key, with when they were due; older ones are dropped.
    public var shownEvents: [String: Date]

    public init(session: Session? = nil, sound: SoundHold? = nil, appearance: AppearanceHold? = nil,
                grayscaleOn: Bool = false, shownEvents: [String: Date] = [:]) {
        self.session = session
        self.sound = sound
        self.appearance = appearance
        self.grayscaleOn = grayscaleOn
        self.shownEvents = shownEvents
    }

    /// Drops the record of events due more than a day before `now`.
    public mutating func forgetOldEvents(now: Date) {
        shownEvents = shownEvents.filter { now.timeIntervalSince($0.value) < 24 * 3600 }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        session = try c.decodeIfPresent(Session.self, forKey: .session)
        sound = try c.decodeIfPresent(SoundHold.self, forKey: .sound)
        appearance = try c.decodeIfPresent(AppearanceHold.self, forKey: .appearance)
        grayscaleOn = try c.decodeIfPresent(Bool.self, forKey: .grayscaleOn) ?? false
        shownEvents = try c.decodeIfPresent([String: Date].self, forKey: .shownEvents) ?? [:]
    }

    private enum CodingKeys: String, CodingKey {
        case session, sound, appearance, grayscaleOn, shownEvents
    }
}

/// One night of a rule, from when it came on, with what it did at its start that its end undoes.
public struct Session: Codable, Equatable, Sendable {
    public var ruleID: UUID
    public var ruleName: String
    public var occurrenceKey: String
    public var end: Date
    /// The apps it quit, to open again at the end when the rule says so.
    public var quitApps: [AppRef]
    public var reopensApps: Bool
    /// The shortcut that turns the Focus off, when the start turned it on.
    public var focusOffShortcut: String?
    public var endShortcut: String
    public var endScript: String

    public init(ruleID: UUID, ruleName: String, occurrenceKey: String, end: Date, quitApps: [AppRef] = [],
                reopensApps: Bool = false, focusOffShortcut: String? = nil, endShortcut: String = "", endScript: String = "") {
        self.ruleID = ruleID
        self.ruleName = ruleName
        self.occurrenceKey = occurrenceKey
        self.end = end
        self.quitApps = quitApps
        self.reopensApps = reopensApps
        self.focusOffShortcut = focusOffShortcut
        self.endShortcut = endShortcut
        self.endScript = endScript
    }
}

/// The volume before Wind-down touched it, per output device, and what Wind-down last set.
public struct SoundHold: Codable, Equatable, Sendable {
    public struct Level: Codable, Equatable, Sendable {
        /// nil for a device without a volume control (some HDMI and digital outputs): mute only.
        public var volume: Double?
        public var muted: Bool

        public init(volume: Double?, muted: Bool) {
            self.volume = volume
            self.muted = muted
        }
    }

    /// Before the rule, by device UID: the device in use when it started, and any switched to since.
    public var previous: [String: Level]
    /// What Wind-down last set, to tell the user's own changes from its own.
    public var lastSet: Level?
    public var lastDevice: String?
    /// The user changed the volume themselves while the rule was on: Wind-down leaves the sound
    /// alone, and doesn't put it back, until the night is over.
    public var userTookOver: Bool

    public init(previous: [String: Level] = [:], lastSet: Level? = nil, lastDevice: String? = nil, userTookOver: Bool = false) {
        self.previous = previous
        self.lastSet = lastSet
        self.lastDevice = lastDevice
        self.userTookOver = userTookOver
    }

    /// Whether `current` is something other than what Wind-down last set: the user changed it.
    public func changedByUser(_ current: Level) -> Bool {
        guard let lastSet else { return false }
        if current.muted != lastSet.muted { return true }
        // While muted, the volume behind the mute doesn't matter.
        if current.muted { return false }
        switch (current.volume, lastSet.volume) {
        case let (a?, b?): return !SoundMath.same(a, b)
        default: return false
        }
    }

    /// What to set for `silence` on the device whose level before the rule was `before`.
    public static func target(before: Level, silence: Double) -> Level {
        if silence >= 1 { return Level(volume: before.volume.map { SoundMath.volume(previous: $0, silence: 1) }, muted: true) }
        return Level(volume: before.volume.map { SoundMath.volume(previous: $0, silence: silence) }, muted: before.muted)
    }
}

/// The appearance before Wind-down switched it to Dark.
public struct AppearanceHold: Codable, Equatable, Sendable {
    public var wasDark: Bool
    /// The user switched the appearance themselves while the rule was on: Wind-down leaves it.
    public var userTookOver: Bool

    public init(wasDark: Bool, userTookOver: Bool = false) {
        self.wasDark = wasDark
        self.userTookOver = userTookOver
    }
}
