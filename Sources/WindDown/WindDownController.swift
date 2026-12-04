import AppKit
import WindDownCore
import Combine
import Foundation

/// Runs the rules: every few seconds works out which rule is on and how far into its night,
/// and makes the Mac match. At a night's start it quits apps, turns a Focus on and runs the
/// rule's shortcut and script; at its end it undoes them. In between it fades the sound and the
/// screen, switches Dark Mode and grayscale, and shows reminders and the sleep countdown.
///
/// What it changed is saved as it goes (`EngineState`), so a restart, a crash or a night the
/// Mac slept through still ends with the volume, the appearance and the apps as they were.
@MainActor
final class WindDownController: ObservableObject {
    @Published private(set) var plan: Plan
    /// The current minute, so countdowns move on without redrawing every tick.
    @Published private(set) var minute: Date
    @Published private(set) var state: EngineState
    /// A preview of a rule's screen settings is on, from Settings.
    @Published private(set) var isPreviewing = false

    let settings: SettingsStore
    let calendar = Calendar.autoupdatingCurrent
    /// Works out the plan but changes nothing on the Mac: for the README's screenshots.
    let isDemo: Bool
    let cards = CardPresenter()

    private let clock: () -> Date
    private let tint = ScreenTint()
    private var timer: Timer?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var cancellables: Set<AnyCancellable> = []
    private var preview: (effects: Effects, until: Date)?
    /// Said once per launch: the appearance is on Auto, so Dark Mode is left to macOS.
    private var saidAppearanceIsAutomatic = false

    /// How often the rules are checked: often enough for a smooth fade.
    static let interval: TimeInterval = 5

    init(settings: SettingsStore, demo: Bool = false, clock: @escaping () -> Date = Date.init) {
        self.settings = settings
        self.isDemo = demo
        self.clock = clock
        let now = clock()
        state = demo ? EngineState() : Self.loadState()
        plan = Plan(rules: settings.rules, overrides: settings.overrides, now: now, calendar: .autoupdatingCurrent)
        minute = now
    }

    func start() {
        guard timer == nil else { return }
        // Grayscale is turned off as Wind-down quits, and by a restart: on again if a rule still wants it.
        if state.grayscaleOn, !Grayscale.isOn {
            state.grayscaleOn = false
            Self.save(state)
        }
        Notifier.onAction = { [weak self] action in
            switch action {
            case .snooze(let minutes): self?.snooze(minutes: minutes)
            case .skipTonight: self?.skipTonight()
            }
        }
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        // After a change, once the new value is in place (@Published sends before it's set).
        settings.$rules.map { _ in () }.merge(with: settings.$overrides.map { _ in () })
            .dropFirst(2)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.tick()
                self?.askForNotificationsIfNeeded()
            }
            .store(in: &cancellables)

        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.didWakeNotification) { $0.tick() }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { $0.tick() }
        observe(.default, NSApplication.didChangeScreenParametersNotification) { controller in
            controller.tint.displaysChanged()
            controller.tick()
        }
        observe(.default, .NSSystemClockDidChange) { $0.tick() }
        observe(.default, .NSSystemTimeZoneDidChange) { $0.tick() }
        observe(DistributedNotificationCenter.default(), Appearance.changed) { $0.appearanceChanged() }

        askForNotificationsIfNeeded()
        tick()
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping (WindDownController) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                action(self)
            }
        }
        observers.append((center, token))
    }

    // MARK: - The tick

    func tick() {
        let now = clock()
        let overrides = settings.overrides.pruned(now: now)
        if overrides != settings.overrides { settings.overrides = overrides }
        let plan = Plan(rules: settings.rules, overrides: overrides, now: now, calendar: calendar)
        if plan != self.plan { self.plan = plan }
        let minute = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        if minute != self.minute { self.minute = minute }
        guard !isDemo else {
            showDemoSession(plan)
            return
        }

        var state = self.state
        updateSession(plan, &state)
        applyEffects(plan.effects, &state, now: now)
        showDueEvents(&state, overrides: overrides, now: now)
        state.forgetOldEvents(now: now)
        if state != self.state {
            self.state = state
            Self.save(state)
        }
    }

    /// The demo changes nothing, so it has no night of its own: one is made up from the plan,
    /// for the menu to show what the rule does.
    private func showDemoSession(_ plan: Plan) {
        var state = EngineState()
        if let active = plan.active, active.isInWindow {
            let rule = active.rule
            state.session = Session(ruleID: rule.id, ruleName: rule.name, occurrenceKey: active.occurrence.key,
                                    end: active.occurrence.end, quitApps: rule.quitsApps ? rule.apps : [],
                                    reopensApps: rule.reopensApps)
        }
        if state != self.state { self.state = state }
    }

    // MARK: - Start and end of a night

    private func updateSession(_ plan: Plan, _ state: inout EngineState) {
        let current = plan.active.flatMap { $0.isInWindow ? $0 : nil }
        guard state.session?.occurrenceKey != current?.occurrence.key else { return }
        if let old = state.session {
            end(old)
            state.session = nil
        }
        if let current { state.session = begin(current) }
    }

    private func begin(_ active: ActiveRule) -> Session {
        let rule = active.rule
        AppLog.write("\(rule.name) is on until \(active.occurrence.end.formatted(date: .abbreviated, time: .shortened))")
        var session = Session(ruleID: rule.id, ruleName: rule.name, occurrenceKey: active.occurrence.key,
                              end: active.occurrence.end, reopensApps: rule.reopensApps,
                              endShortcut: rule.endShortcut, endScript: rule.endScript)
        if rule.quitsApps { session.quitApps = Apps.quit(rule.apps) }
        if rule.setsFocus, !rule.focusOnShortcut.isEmpty {
            Runner.runShortcut(rule.focusOnShortcut)
            session.focusOffShortcut = rule.focusOffShortcut.isEmpty ? nil : rule.focusOffShortcut
        }
        Runner.runShortcut(rule.startShortcut)
        Runner.runScript(rule.startScript, label: "\(rule.name)'s start script")
        return session
    }

    private func end(_ session: Session) {
        AppLog.write("\(session.ruleName) is over")
        if session.reopensApps, !session.quitApps.isEmpty { Apps.reopen(session.quitApps) }
        if let off = session.focusOffShortcut { Runner.runShortcut(off) }
        Runner.runShortcut(session.endShortcut)
        Runner.runScript(session.endScript, label: "\(session.ruleName)'s end script")
    }

    // MARK: - Effects

    private func applyEffects(_ planned: Effects, _ state: inout EngineState, now: Date) {
        var effects = planned
        if let preview {
            if preview.until > now {
                effects.dim = preview.effects.dim
                effects.warmth = preview.effects.warmth
                effects.grayscale = preview.effects.grayscale
            } else {
                self.preview = nil
                isPreviewing = false
            }
        }
        tint.apply(dim: effects.dim, warmth: effects.warmth)
        applyGrayscale(effects.grayscale, &state)
        applyAppearance(effects.darkMode, &state)
        applySound(effects.silence, &state)
    }

    private func applyGrayscale(_ on: Bool, _ state: inout EngineState) {
        guard Grayscale.isAvailable else { return }
        if on {
            // Already on, by the user (Accessibility) or by Wind-down: left as it is, and if the
            // user turns it off while the rule is on, that's their choice.
            guard !state.grayscaleOn, !Grayscale.isOn else { return }
            Grayscale.set(true)
            state.grayscaleOn = true
        } else if state.grayscaleOn {
            if Grayscale.isOn { Grayscale.set(false) }
            state.grayscaleOn = false
        }
    }

    private func applyAppearance(_ dark: Bool, _ state: inout EngineState) {
        if dark {
            guard state.appearance == nil else { return }
            if Appearance.isAutomatic {
                if !saidAppearanceIsAutomatic {
                    AppLog.write("The appearance is on Auto, so Wind-down leaves Dark Mode to macOS")
                    saidAppearanceIsAutomatic = true
                }
                return
            }
            let wasDark = Appearance.isDark
            state.appearance = AppearanceHold(wasDark: wasDark)
            if !wasDark { Appearance.setDark(true) }
        } else if let hold = state.appearance {
            if !hold.userTookOver, !hold.wasDark { Appearance.setDark(false) }
            state.appearance = nil
        }
    }

    /// The appearance changed. Not by Wind-down a moment ago: by the user, who then has it their way tonight.
    private func appearanceChanged() {
        guard Date().timeIntervalSince(Appearance.lastSwitched) > 5, var hold = state.appearance, !hold.userTookOver else { return }
        hold.userTookOver = true
        state.appearance = hold
        Self.save(state)
        AppLog.write("The appearance was switched by hand, so Wind-down leaves it as it is tonight")
    }

    private func applySound(_ silence: Double?, _ state: inout EngineState) {
        guard let silence else {
            if let hold = state.sound {
                if !hold.userTookOver { restore(hold) }
                state.sound = nil
            }
            return
        }
        guard let device = SystemAudio.defaultOutput() else { return }
        var hold = state.sound ?? SoundHold()
        defer { state.sound = hold }
        guard !hold.userTookOver else { return }
        let current = SystemAudio.level(of: device.id)
        if hold.previous[device.uid] == nil {
            // The first time on this device: as it is now is how it was before the rule.
            guard let current else { return }
            hold.previous[device.uid] = current
            hold.lastSet = nil
        } else if hold.lastDevice == device.uid, let current, hold.changedByUser(current) {
            hold.userTookOver = true
            AppLog.write("The sound was changed by hand, so Wind-down leaves it alone until the night is over")
            return
        }
        guard let before = hold.previous[device.uid] else { return }
        let target = SoundHold.target(before: before, silence: silence)
        if current.map({ !Self.matches($0, target) }) ?? true {
            if !SystemAudio.set(target, on: device.id), hold.lastSet == nil {
                AppLog.write("\(device.name) has no volume or mute Wind-down can set")
            }
        }
        hold.lastSet = SystemAudio.level(of: device.id) ?? target
        hold.lastDevice = device.uid
    }

    private static func matches(_ a: SoundHold.Level, _ b: SoundHold.Level) -> Bool {
        guard a.muted == b.muted else { return false }
        switch (a.volume, b.volume) {
        case let (x?, y?): return SoundMath.same(x, y)
        default: return true
        }
    }

    /// Puts each device back as it was before the rule.
    private func restore(_ hold: SoundHold) {
        let devices = SystemAudio.outputDevices()
        for (uid, level) in hold.previous {
            guard let device = devices.first(where: { $0.uid == uid }) else { continue }
            SystemAudio.set(level, on: device.id)
        }
        AppLog.write("The sound is back as it was")
    }

    // MARK: - Reminders and sleep

    private func showDueEvents(_ state: inout EngineState, overrides: Overrides, now: Date) {
        let due = NightEvents.due(rules: settings.rules, overrides: overrides,
                                  after: now.addingTimeInterval(-NightEvents.staleAfter), upTo: now.addingTimeInterval(1),
                                  calendar: calendar)
        for event in due where state.shownEvents[event.key] == nil {
            state.shownEvents[event.key] = event.date
            show(event)
        }
    }

    private func show(_ event: NightEvent) {
        let rule = event.rule
        let title: String
        let message: String
        switch event.kind {
        case .windDown:
            title = "Time to wind down"
            message = "\(rule.name) starts at \(time(event.effectiveStart)). \(Formatting.actions(of: rule))."
        case .bedtime:
            title = "Bedtime"
            message = "\(rule.name) is on until \(time(event.occurrence.end))."
        case .sleep:
            AppLog.write("Sleep countdown for \(rule.name)")
            cards.showSleepCountdown(rule.sleepAction, ruleName: rule.name, onSleep: {
                rule.sleepAction == .mac ? Runner.sleepMac() : Runner.sleepDisplays()
            }, onCancel: {
                AppLog.write("Sleep put off tonight")
            })
            return
        }
        AppLog.write("Reminder: \(title), for \(rule.name)")
        switch rule.reminderStyle {
        case .notification:
            Notifier.post(id: "reminder-\(rule.id.uuidString)", title: title, body: message, withActions: true)
        case .fullScreen:
            cards.showReminder(title: title, message: message,
                               onSnooze: { [weak self] in self?.snooze(minutes: $0) },
                               onSkip: { [weak self] in self?.skipTonight() })
        }
    }

    private func askForNotificationsIfNeeded() {
        guard !isDemo, settings.rules.contains(where: {
            $0.isEnabled && $0.reminderStyle == .notification && ($0.remindsToWindDown || $0.remindsAtBedtime)
        }) else { return }
        Notifier.requestPermission()
    }

    // MARK: - What the user asks for

    func snooze(minutes: Int) {
        let now = clock()
        settings.overrides = settings.overrides.snoozing(minutes: minutes, plan: currentPlan(now), now: now)
        AppLog.write("Snoozed \(minutes) minutes, until \(settings.overrides.snoozedUntil.map { time($0) } ?? "?")")
        tick()
    }

    func skipTonight() {
        settings.overrides = settings.overrides.skippingTonight(plan: currentPlan(clock()))
        AppLog.write("Skipping tonight, until \(settings.overrides.skippedUntil.map { time($0) } ?? "?")")
        tick()
    }

    func setPaused(_ paused: Bool) {
        settings.overrides = paused ? Overrides(paused: true) : settings.overrides.resumed()
        AppLog.write(paused ? "All rules paused" : "Rules resumed")
        tick()
    }

    /// Undoes a snooze, a skip and a pause.
    func resume() {
        settings.overrides = settings.overrides.resumed()
        AppLog.write("Back to the rules as set")
        tick()
    }

    /// Shows a rule's screen settings for a few seconds, to try them out from Settings.
    func preview(_ rule: Rule, seconds: TimeInterval = 6) {
        guard !isDemo else { return }
        preview = (Effects(dim: rule.dimsScreen ? rule.dimAmount : 0, warmth: rule.warmsScreen ? rule.warmth : 0,
                           grayscale: rule.grayscale), clock().addingTimeInterval(seconds))
        isPreviewing = true
        tick()
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds + 0.2) { [weak self] in self?.tick() }
    }

    func open(_ link: WindDownLink) {
        switch link {
        case .snooze(let minutes): snooze(minutes: minutes)
        case .skipTonight: skipTonight()
        case .pause: setPaused(true)
        case .resume: resume()
        case .settings: SettingsOpener.open()
        }
    }

    /// Puts everything back, for Quit in the menu: the sound, the screen, the appearance, and
    /// the night's end (apps opened again, Focus off).
    func restoreEverything() {
        guard !isDemo else { return }
        var state = self.state
        preview = nil
        tint.restore()
        applyGrayscale(false, &state)
        applyAppearance(false, &state)
        applySound(nil, &state)
        if let session = state.session {
            end(session)
            state.session = nil
        }
        self.state = state
        Self.save(state)
    }

    private func currentPlan(_ now: Date) -> Plan {
        Plan(rules: settings.rules, overrides: settings.overrides.pruned(now: now), now: now, calendar: calendar)
    }

    func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    // MARK: - Saved state

    static var stateFile: URL { stateFile(bundleID: "org.neteinstein.winddown") }

    /// Where the copy with `bundleID` saves what it changed. Bedtime's is under its old identifier.
    static func stateFile(bundleID: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("\(bundleID)/state.json")
    }

    private static func loadState() -> EngineState {
        guard let data = try? Data(contentsOf: stateFile),
              let state = try? JSONDecoder().decode(EngineState.self, from: data) else { return EngineState() }
        return state
    }

    private static func save(_ state: EngineState) {
        let url = stateFile
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(state).write(to: url, options: .atomic)
        } catch {
            AppLog.write("Couldn't save what Wind-down changed: \(error.localizedDescription)")
        }
    }
}
