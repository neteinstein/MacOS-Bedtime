import AppKit
import WindDownCore
import SwiftUI
import UniformTypeIdentifiers

/// Settings for one rule: when it's on, how it fades, and what it does to the sound, the
/// screen, Focus, apps and sleep.
struct RuleEditor: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var controller: WindDownController
    let ruleID: UUID
    let select: (SettingsPane) -> Void
    /// The user's shortcuts, for the pickers.
    @State private var shortcuts: [String] = []
    @State private var confirmingDelete = false

    private var binding: Binding<Rule> {
        Binding(get: { settings.rule(id: ruleID) ?? Rule(id: ruleID, name: "") },
                set: { settings.update($0) })
    }

    private var rule: Rule { binding.wrappedValue }

    private static let fadeChoices = [0, 5, 10, 15, 20, 30, 45, 60, 90]
    private static let reminderChoices = [5, 10, 15, 20, 30, 45, 60, 90, 120]
    private static let sleepChoices = [0, 10, 15, 30, 45, 60, 90, 120, 180]

    var body: some View {
        Form {
            if !rule.problems.isEmpty {
                Section {
                    ForEach(rule.problems, id: \.self) { problem in
                        Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                }
            }
            ruleSection
            whenSection
            fadeSection
            soundSection
            screenSection
            focusSection
            remindersSection
            appsSection
            sleepSection
            automationSection
            Section {
                HStack {
                    Button("Duplicate Rule") { select(.rule(settings.duplicate(rule).id)) }
                    Spacer()
                    Button("Delete Rule…", role: .destructive) { confirmingDelete = true }
                }
            }
        }
        .formStyle(.grouped)
        .task { shortcuts = await Runner.shortcutNames() }
        .confirmationDialog("Delete “\(rule.name)”?", isPresented: $confirmingDelete) {
            Button("Delete", role: .destructive) {
                settings.remove(rule)
                select(.general)
            }
        } message: {
            Text("If it's on now, the sound, the screen and the apps go back as they were.")
        }
    }

    // MARK: Rule

    private var ruleSection: some View {
        Section {
            TextField("Name", text: binding.name)
            Toggle("On", isOn: binding.isEnabled)
            LabeledContent("Now") {
                Text(status).foregroundStyle(.secondary)
            }
        } header: {
            Text("Rule")
        } footer: {
            Text("When two rules are on at the same time, the one higher in the sidebar wins.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var status: String {
        let plan = controller.plan
        if !rule.isEnabled { return "Off" }
        if settings.overrides.paused { return "Paused, with every rule" }
        if let active = plan.active, active.rule.id == rule.id {
            return active.isInWindow ? "On until \(controller.time(active.occurrence.end))" : "Fading back"
        }
        let nights = Plan.nights(rules: settings.rules, overrides: settings.overrides, after: controller.minute,
                                 count: 14, calendar: controller.calendar)
        if let next = nights.first(where: { $0.rule.id == rule.id }) {
            let night = Formatting.night(of: next.effectiveStart, now: controller.minute, calendar: controller.calendar)
            return "Next: \(night) at \(controller.time(next.effectiveStart))"
        }
        return rule.canRun ? "Another rule higher up wins its nights" : "Never comes on"
    }

    // MARK: When

    private var whenSection: some View {
        Section {
            LabeledContent("Starts on") {
                HStack(spacing: 5) {
                    ForEach(Weekday.ordered(firstWeekday: Calendar.current.firstWeekday), id: \.self) { day in
                        DayButton(day: day, isOn: rule.days.contains(day)) {
                            var changed = rule
                            if changed.days.contains(day) { changed.days.remove(day) } else { changed.days.insert(day) }
                            binding.wrappedValue = changed
                        }
                    }
                    Menu {
                        Button("Every day") { setDays(Set(Weekday.allCases)) }
                        Button("Sunday to Thursday") { setDays([.sunday, .monday, .tuesday, .wednesday, .thursday]) }
                        Button("Weekdays") { setDays(Weekday.weekdays) }
                        Button("Friday and Saturday") { setDays([.friday, .saturday]) }
                        Button("Weekends") { setDays(Weekday.weekend) }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.borderless)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Pick a set of days")
                }
            }
            DatePicker("Starts at", selection: time(\.start), displayedComponents: .hourAndMinute)
            DatePicker("Ends at", selection: time(\.end), displayedComponents: .hourAndMinute)
        } header: {
            Text("When")
        } footer: {
            Text(whenSummary).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var whenSummary: String {
        guard rule.durationMinutes > 0 else { return "It ends when it starts." }
        let days = Formatting.days(rule.days, firstWeekday: Calendar.current.firstWeekday)
        let ends = rule.endsNextDay ? "ends the next day at \(timeText(rule.end))" : "ends at \(timeText(rule.end))"
        return "\(days): starts at \(timeText(rule.start)) and \(ends), \(Formatting.duration(minutes: rule.durationMinutes)) later."
    }

    private func setDays(_ days: Set<Weekday>) {
        var changed = rule
        changed.days = days
        binding.wrappedValue = changed
    }

    private func time(_ keyPath: WritableKeyPath<Rule, TimeOfDay>) -> Binding<Date> {
        Binding(get: {
            let time = rule[keyPath: keyPath]
            return Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: Date()) ?? Date()
        }, set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            var changed = rule
            changed[keyPath: keyPath] = TimeOfDay(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
            binding.wrappedValue = changed
        })
    }

    private func timeText(_ time: TimeOfDay) -> String {
        let date = Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: Date()) ?? Date()
        return controller.time(date)
    }

    // MARK: Fade

    private var fadeSection: some View {
        Section {
            Picker("Fade in", selection: binding.fadeInMinutes) {
                minuteChoices(Self.fadeChoices, current: rule.fadeInMinutes, zero: "At once") { "Over \($0)" }
            }
            Picker("Fade back", selection: binding.fadeOutMinutes) {
                minuteChoices(Self.fadeChoices, current: rule.fadeOutMinutes, zero: "At once") { "Over \($0)" }
            }
        } header: {
            Text("Transition")
        } footer: {
            Text("The fade in starts at the start time: the sound goes down and the screen dims and warms gradually. The fade back starts at the end time. Dark Mode, grayscale, Focus and apps switch at the start and end themselves.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Sound

    private var soundSection: some View {
        Section {
            Toggle("Mute the sound", isOn: binding.mutesSound)
        } header: {
            Text("Sound")
        } footer: {
            Text("The volume goes back to what it was when the rule ends. Change the volume yourself while it's on, and Wind-down leaves the sound alone until the end of the night.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Screen

    private var screenSection: some View {
        Section {
            Toggle("Dim the screen", isOn: binding.dimsScreen)
            if rule.dimsScreen {
                LabeledContent("How much") {
                    HStack {
                        Slider(value: binding.dimAmount, in: 0.1...Rule.maxDim)
                        Text("\(Int((rule.dimAmount * 100).rounded()))%").monospacedDigit().frame(width: 40, alignment: .trailing)
                    }
                }
            }
            Toggle("Warm the colours", isOn: binding.warmsScreen)
            if rule.warmsScreen {
                LabeledContent("How warm") {
                    HStack {
                        Slider(value: binding.warmth, in: 0.1...1)
                        Text("\(Int(ScreenMath.kelvin(forWarmth: rule.warmth) / 100) * 100) K")
                            .monospacedDigit().frame(width: 56, alignment: .trailing)
                    }
                }
            }
            Toggle("Grayscale", isOn: binding.grayscale)
                .disabled(!Grayscale.isAvailable)
            Toggle("Switch to Dark Mode", isOn: binding.darkMode)
            HStack {
                Spacer()
                Button(controller.isPreviewing ? "Previewing…" : "Preview for 6 seconds") { controller.preview(rule) }
                    .disabled(!rule.changesScreen || controller.isPreviewing)
            }
        } header: {
            Text("Screen")
        } footer: {
            Text(screenNote).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var screenNote: String {
        var note = "Dimming and warmth work on every display, external ones too, and go back by themselves if Wind-down quits."
        if rule.darkMode, Appearance.isAutomatic {
            note += " Your appearance is on Auto, so macOS already switches to Dark at night: Wind-down leaves it to macOS."
        } else if rule.darkMode {
            note += " Dark Mode asks once for permission to control System Events."
        }
        if !Grayscale.isAvailable { note += " Grayscale isn't available on this version of macOS." }
        return note
    }

    // MARK: Focus

    private var focusSection: some View {
        Section {
            Toggle("Turn a Focus on", isOn: binding.setsFocus)
            if rule.setsFocus {
                ShortcutPicker(title: "Shortcut that turns it on", selection: binding.focusOnShortcut, names: shortcuts)
                ShortcutPicker(title: "Shortcut that turns it off", selection: binding.focusOffShortcut, names: shortcuts)
                HStack {
                    Text("macOS doesn't let apps set a Focus, so Wind-down runs two shortcuts you make in Shortcuts: one with **Set Focus** › Sleep › **Turn On**, and one with **Turn Off**.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Open Shortcuts") {
                        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Shortcuts.app"))
                    }
                    Button {
                        Task { shortcuts = await Runner.shortcutNames() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .help("Read the list of shortcuts again")
                }
            }
        } header: {
            Text("Focus")
        }
    }

    // MARK: Reminders

    private var remindersSection: some View {
        Section {
            Toggle("Remind me to wind down", isOn: binding.remindsToWindDown)
            if rule.remindsToWindDown {
                Picker("How long before", selection: binding.windDownMinutes) {
                    minuteChoices(Self.reminderChoices, current: rule.windDownMinutes, zero: nil) { "\($0) before" }
                }
            }
            Toggle("Remind me at bedtime", isOn: binding.remindsAtBedtime)
            Picker("Show reminders as", selection: binding.reminderStyle) {
                Text("Notification").tag(ReminderStyle.notification)
                Text("Full screen").tag(ReminderStyle.fullScreen)
            }
            .pickerStyle(.segmented)
            HStack {
                Spacer()
                Button("Show an Example") { showExample() }
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("Reminders come with Snooze and Skip tonight. Full screen blurs the screen behind a card, harder to miss.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func showExample() {
        let title = "Time to wind down"
        let message = "\(rule.name) starts at \(timeText(rule.start)). \(Formatting.actions(of: rule))."
        switch rule.reminderStyle {
        case .notification:
            Notifier.post(id: "example", title: title, body: message, withActions: false)
        case .fullScreen:
            controller.cards.showReminder(title: title, message: message, onSnooze: { _ in }, onSkip: {})
        }
    }

    // MARK: Apps

    private var appsSection: some View {
        Section {
            Toggle("Quit apps at bedtime", isOn: binding.quitsApps)
            if rule.quitsApps {
                ForEach(rule.apps) { app in
                    HStack {
                        if let icon = Apps.icon(for: app) {
                            Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                        }
                        Text(app.name)
                        Spacer()
                        Button {
                            var changed = rule
                            changed.apps.removeAll { $0.id == app.id }
                            binding.wrappedValue = changed
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove")
                    }
                }
                HStack {
                    Button("Add App…") { pickApps() }
                    Menu("Add a Running App") {
                        ForEach(runningApps) { app in
                            Button(app.name) { add([app]) }
                        }
                    }
                    .fixedSize()
                    Spacer()
                }
                Toggle("Open them again when the rule ends", isOn: binding.reopensApps)
            }
        } header: {
            Text("Apps")
        } footer: {
            Text("Apps are asked to quit as with ⌘Q, so they can still ask you to save your work.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var runningApps: [AppRef] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
            .compactMap { app in app.bundleIdentifier.map { AppRef(bundleID: $0, name: app.localizedName ?? $0) } }
            .filter { app in !rule.apps.contains(where: { $0.bundleID == app.bundleID }) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func pickApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        add(panel.urls.compactMap { Apps.ref(for: $0) })
    }

    private func add(_ apps: [AppRef]) {
        var changed = rule
        for app in apps where !changed.apps.contains(where: { $0.bundleID == app.bundleID }) && app.bundleID != Bundle.main.bundleIdentifier {
            changed.apps.append(app)
        }
        binding.wrappedValue = changed
    }

    // MARK: Sleep

    private var sleepSection: some View {
        Section {
            Picker("Then", selection: binding.sleepAction) {
                Text("Leave the Mac on").tag(SleepAction.none)
                Text("Turn the displays off").tag(SleepAction.displays)
                Text("Put the Mac to sleep").tag(SleepAction.mac)
            }
            if rule.sleepAction != .none {
                Picker("When", selection: binding.sleepAfterMinutes) {
                    minuteChoices(Self.sleepChoices, current: rule.sleepAfterMinutes, zero: "At bedtime") { "\($0) after bedtime" }
                }
            }
        } header: {
            Text("Sleep")
        } footer: {
            Text("A one-minute countdown comes first, with Not tonight to put it off.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Shortcuts and scripts

    private var automationSection: some View {
        Section {
            ShortcutPicker(title: "Shortcut at the start", selection: binding.startShortcut, names: shortcuts)
            ShortcutPicker(title: "Shortcut at the end", selection: binding.endShortcut, names: shortcuts)
            ScriptField(title: "Script at the start", text: binding.startScript)
            ScriptField(title: "Script at the end", text: binding.endScript)
        } header: {
            Text("Shortcuts and scripts")
        } footer: {
            Text("For anything else: lights, music, a reminder on your phone. Scripts run with zsh, as you, from your home folder.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Helpers

    /// Minute choices for a picker: `values`, plus the current one if it isn't among them.
    @ViewBuilder
    private func minuteChoices(_ values: [Int], current: Int, zero: String?, label: @escaping (String) -> String) -> some View {
        let all = Array(Set(values + [current])).filter { $0 > 0 || zero != nil }.sorted()
        ForEach(all, id: \.self) { minutes in
            if minutes == 0, let zero {
                Text(zero).tag(0)
            } else {
                Text(label(Formatting.duration(minutes: minutes).replacingOccurrences(of: "m", with: " min"))).tag(minutes)
            }
        }
    }
}

/// A day of the week, as a round button that's filled when the rule starts that day.
private struct DayButton: View {
    let day: Weekday
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(day.initial)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 24, height: 24)
                .foregroundStyle(isOn ? Color.white : Color.primary)
                .background(Circle().fill(isOn ? Color.indigo : Color.primary.opacity(0.08)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(day.shortName)
    }
}

/// Picks one of the user's shortcuts by name, or none.
struct ShortcutPicker: View {
    let title: String
    @Binding var selection: String
    let names: [String]

    var body: some View {
        Picker(title, selection: $selection) {
            Text("None").tag("")
            if !selection.isEmpty, !names.contains(selection) {
                Text(selection).tag(selection)
            }
            ForEach(names, id: \.self) { name in
                Text(name).tag(name)
            }
        }
    }
}

/// A few lines of shell, in a monospaced box.
private struct ScriptField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            TextEditor(text: $text)
                .font(.system(size: 12, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(4)
                .frame(height: 52)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.12)))
        }
    }
}
