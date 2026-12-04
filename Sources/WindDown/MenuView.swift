import AppKit
import WindDownCore
import SwiftUI

/// The window under the moon in the menu bar: where tonight stands, what's on, snooze and skip,
/// the next nights, and the way to Settings.
struct MenuView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var controller: WindDownController
    @EnvironmentObject private var updates: UpdateChecker
    #if compiler(>=6.0)
    @Environment(\.openSettings) private var openSettings
    #endif
    @AppStorage(Support.firstRunKey) private var supportFirstRun = 0.0
    @AppStorage(Support.putAwayKey) private var supportPutAway = 0.0
    @AppStorage(Support.stoppedKey) private var supportStopped = false

    private var now: Date { controller.minute }
    private var plan: Plan { controller.plan }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            StatusHeader()
            if let active = plan.active, active.isInWindow {
                TonightList(active: active)
            }
            if showsTonightActions {
                TonightActions()
            }
            NextNights()
            if Support.nudgeIsDue(now: Date(), firstRun: supportFirstRun, putAway: supportPutAway, stopped: supportStopped) {
                SupportNudgeCard(putAway: { supportPutAway = Date().timeIntervalSince1970 },
                                 stop: { supportStopped = true })
            }
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 330)
        .toggleStyle(AccentSwitchStyle())
        .onAppear {
            #if compiler(>=6.0)
            SettingsOpener.register(openSettings)
            #endif
        }
    }

    /// Snooze and skip, while a night is on or the next is close.
    private var showsTonightActions: Bool {
        guard !settings.overrides.paused else { return false }
        if let active = plan.active, active.isInWindow { return true }
        guard let next = plan.next else { return false }
        return next.effectiveStart.timeIntervalSince(now) <= 3 * 3600
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Toggle(isOn: Binding(get: { settings.overrides.paused }, set: { controller.setPaused($0) })) {
                Text("Pause all rules")
            }
            .fixedSize()
            Spacer()
            if updates.available != nil {
                Button {
                    SettingsOpener.open(at: .about)
                } label: {
                    Image(systemName: "arrow.down.circle.fill").foregroundStyle(.blue)
                }
                .help("A new version of Wind-down is out")
            }
            Button {
                Support.donate()
            } label: {
                Image(systemName: "heart.fill").foregroundStyle(.pink)
            }
            .help("Support Wind-down")
            Button {
                SettingsOpener.open()
            } label: {
                Image(systemName: "gearshape.fill")
            }
            .help("Settings…")
            .keyboardShortcut(",")
            Button {
                controller.restoreEverything()
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .help("Quit Wind-down: the sound, the screen and the apps go back as they were")
            .keyboardShortcut("q")
        }
        .buttonStyle(.borderless)
        .imageScale(.large)
    }
}

// MARK: - Status

/// The big line at the top: what's on, or when bedtime is.
private struct StatusHeader: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var controller: WindDownController

    var body: some View {
        let status = self.status
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: status.symbol)
                .font(.system(size: 24, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.indigo)
                .frame(width: 44, height: 44)
                .background(Color.indigo.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(status.title).font(.headline)
                Text(status.subtitle).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let progress = status.progress {
                    ProgressView(value: progress).progressViewStyle(.linear).tint(.indigo).padding(.top, 3)
                }
            }
            Spacer(minLength: 0)
            if let undo = status.undo {
                Button(undo.title, action: undo.action).controlSize(.small)
            }
        }
    }

    private struct Status {
        var symbol: String
        var title: String
        var subtitle: String
        var progress: Double?
        var undo: (title: String, action: () -> Void)?
    }

    private var status: Status {
        let plan = controller.plan
        let now = controller.minute
        let overrides = settings.overrides
        if overrides.paused {
            return Status(symbol: "moon.zzz", title: "Paused",
                          subtitle: "No rule comes on until you resume.", undo: ("Resume", { controller.resume() }))
        }
        if let active = plan.active {
            switch active.phase {
            case .fadingIn(let level):
                return Status(symbol: "moon.stars.fill", title: active.rule.name,
                              subtitle: "Winding down, until \(controller.time(active.occurrence.end))", progress: level)
            case .full:
                return Status(symbol: "moon.stars.fill", title: active.rule.name,
                              subtitle: "On until \(controller.time(active.occurrence.end))")
            case .fadingOut(let level):
                return Status(symbol: "sunrise.fill", title: "Good morning",
                              subtitle: "The screen and the sound are coming back", progress: level)
            }
        }
        if let skipped = overrides.skippedUntil, skipped > now {
            return Status(symbol: "moon", title: "Skipping tonight",
                          subtitle: "Back to your rules after \(controller.time(skipped)).", undo: ("Undo", { controller.resume() }))
        }
        if let next = plan.next {
            let night = Formatting.night(of: next.effectiveStart, now: now, calendar: controller.calendar)
            if let snoozed = overrides.snoozedUntil, snoozed > now, next.effectiveStart == snoozed {
                return Status(symbol: "moon.haze", title: "Snoozed: bedtime in \(Formatting.countdown(from: now, to: snoozed))",
                              subtitle: "\(next.rule.name) at \(controller.time(snoozed)), not \(controller.time(next.occurrence.start))",
                              undo: ("Undo", { controller.resume() }))
            }
            return Status(symbol: "moon", title: "Bedtime in \(Formatting.countdown(from: now, to: next.effectiveStart))",
                          subtitle: "\(next.rule.name) · \(night) at \(controller.time(next.effectiveStart))")
        }
        if settings.rules.contains(where: \.isEnabled) {
            return Status(symbol: "moon", title: "No bedtime this week", subtitle: "Pick the days in Settings.")
        }
        return Status(symbol: "moon", title: "No rules on", subtitle: "Turn one on or add one in Settings.")
    }
}

/// What the rule on now does, line by line.
private struct TonightList: View {
    @EnvironmentObject private var controller: WindDownController
    let active: ActiveRule

    var body: some View {
        let rule = active.rule
        let state = controller.state
        let effects = controller.plan.effects
        VStack(alignment: .leading, spacing: 6) {
            if rule.mutesSound {
                if state.sound?.userTookOver == true {
                    row("speaker.wave.2", "Sound: yours tonight", "You changed it, so Wind-down leaves it alone")
                } else {
                    let muted = (effects.silence ?? 0) >= 1
                    row(muted ? "speaker.slash.fill" : "speaker.wave.1.fill",
                        muted ? "Sound muted" : "Sound going down",
                        "Back as it was at \(controller.time(active.occurrence.end))")
                }
            }
            if effects.dim > 0.005 { row("sun.min.fill", "Screen dimmed \(percent(effects.dim))", nil) }
            if effects.warmth > 0.005 { row("thermometer.sun.fill", "Warmer colours", nil) }
            if effects.grayscale { row("circle.lefthalf.filled", "Grayscale", nil) }
            if rule.darkMode {
                row("circle.righthalf.filled", state.appearance?.userTookOver == true ? "Appearance: yours tonight" : "Dark Mode", nil)
            }
            if rule.setsFocus { row("moon.circle.fill", "Focus on", nil) }
            if let quit = state.session?.quitApps, !quit.isEmpty {
                row("xmark.app.fill", "Quit \(quit.map(\.name).formatted(.list(type: .and)))",
                    rule.reopensApps ? "They open again at \(controller.time(active.occurrence.end))" : nil)
            }
            if rule.sleepAction != .none {
                let at = active.effectiveStart.addingTimeInterval(TimeInterval(rule.sleepAfterMinutes * 60))
                if at > controller.minute {
                    row("powersleep", rule.sleepAction == .mac ? "Mac sleeps at \(controller.time(at))" : "Displays off at \(controller.time(at))", nil)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    private func row(_ symbol: String, _ title: String, _ detail: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(.indigo).frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.callout)
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
}

/// Snooze 15 / 30 / 60 minutes and Skip tonight.
private struct TonightActions: View {
    @EnvironmentObject private var controller: WindDownController

    var body: some View {
        HStack(spacing: 6) {
            Text("Snooze").font(.callout).foregroundStyle(.secondary)
            ForEach([15, 30, 60], id: \.self) { minutes in
                Button("\(minutes)m") { controller.snooze(minutes: minutes) }
                    .help("Bedtime \(minutes) minutes later")
            }
            Spacer()
            Button("Skip tonight") { controller.skipTonight() }
                .help("Nothing until the rule's end; tomorrow night comes as usual")
        }
        .controlSize(.small)
    }
}

/// The next few nights, with their rule and times.
private struct NextNights: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var controller: WindDownController

    var body: some View {
        let nights = Plan.nights(rules: settings.rules, overrides: settings.overrides, after: controller.minute,
                                 count: 4, calendar: controller.calendar)
        if !nights.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                Text("Next").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(nights, id: \.occurrence) { night in
                    HStack {
                        Text(Formatting.night(of: night.effectiveStart, now: controller.minute, calendar: controller.calendar))
                            .frame(width: 84, alignment: .leading)
                        Text(night.rule.name).lineLimit(1).foregroundStyle(.secondary)
                        Spacer()
                        Text("\(controller.time(night.effectiveStart)) – \(controller.time(night.occurrence.end))")
                            .monospacedDigit()
                    }
                    .font(.callout)
                }
            }
        }
    }
}

/// Now and then, a gentle ask for a donation; see `SupportNudge` for when.
private struct SupportNudgeCard: View {
    let putAway: () -> Void
    let stop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Sleeping better?", systemImage: "heart.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(.pink)
            Text("Wind-down is free. If it helps your evenings, a donation helps me keep making free software.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Donate") { Support.donate() }
                Button("Later", action: putAway)
                Spacer()
                Button("Don't Ask Again", action: stop).buttonStyle(.borderless).foregroundStyle(.secondary)
            }
            .controlSize(.small)
        }
        .padding(10)
        .background(Color.pink.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// A switch drawn in the accent colour, the same in the menu and in Settings.
struct AccentSwitchStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer()
            Capsule()
                .fill(configuration.isOn ? Color.accentColor : Color.secondary.opacity(0.25))
                .overlay(Capsule().strokeBorder(.black.opacity(0.1), lineWidth: 0.5))
                .frame(width: 26, height: 15)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(.white)
                        .shadow(color: .black.opacity(0.25), radius: 0.5, y: 0.5)
                        .frame(width: 13, height: 13)
                        .padding(1)
                }
                .animation(.snappy(duration: 0.15), value: configuration.isOn)
                .opacity(isEnabled ? 1 : 0.5)
                .onTapGesture { if isEnabled { configuration.isOn.toggle() } }
        }
        .contentShape(Rectangle())
    }
}
