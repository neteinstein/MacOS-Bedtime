import AppKit
import WindDownCore
import ServiceManagement
import SwiftUI

/// Which pane Settings shows: General, one of the rules, About or Logs.
enum SettingsPane: Hashable, RawRepresentable {
    case general
    case rule(UUID)
    case about
    case logs

    /// Where the shown pane is kept.
    static let defaultsKey = "settingsPane"

    init?(rawValue: String) {
        switch rawValue {
        case "general": self = .general
        case "about": self = .about
        case "logs": self = .logs
        default:
            guard rawValue.hasPrefix("rule:"), let id = UUID(uuidString: String(rawValue.dropFirst(5))) else { return nil }
            self = .rule(id)
        }
    }

    var rawValue: String {
        switch self {
        case .general: "general"
        case .rule(let id): "rule:\(id.uuidString)"
        case .about: "about"
        case .logs: "logs"
        }
    }
}

/// Settings: General, the rules in their order, About, and Logs while debug logging is on.
struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var controller: WindDownController
    @AppStorage(SettingsPane.defaultsKey) private var pane: SettingsPane = .general
    @AppStorage(AppLog.enabledKey) private var logging = false
    /// Shows this pane whatever was left open: for the README's screenshots.
    var fixedPane: SettingsPane?
    /// Taller for the screenshot of a whole rule.
    var height: CGFloat = 620

    private var shown: SettingsPane {
        let pane = fixedPane ?? self.pane
        switch pane {
        case .rule(let id) where settings.rule(id: id) == nil: return .general
        case .logs where !logging: return .general
        default: return pane
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { shown }, set: { if let picked = $0 { pane = picked } })) {
                Section {
                    PaneLabel(title: "General", symbol: "gearshape.fill", color: .gray).tag(SettingsPane.general)
                }
                Section("Rules") {
                    ForEach(settings.rules) { rule in
                        RuleRow(rule: rule, isActive: controller.plan.active?.rule.id == rule.id)
                            .tag(SettingsPane.rule(rule.id))
                            .contextMenu { ruleMenu(rule) }
                    }
                    .onMove { from, to in settings.rules.move(fromOffsets: from, toOffset: to) }
                }
                Section {
                    PaneLabel(title: "About", symbol: "info", color: .gray).tag(SettingsPane.about)
                    if logging {
                        PaneLabel(title: "Logs", symbol: "doc.text.magnifyingglass", color: .brown).tag(SettingsPane.logs)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Button {
                        pane = .rule(settings.addRule().id)
                    } label: {
                        Label("Add Rule", systemImage: "plus")
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                }
                .padding(10)
            }
            .navigationSplitViewColumnWidth(230)
            .frame(minWidth: 230)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            detail
        }
        .frame(width: 820, height: height)
        .toggleStyle(AccentSwitchStyle())
        // Not while rendering the README's screenshots, which must leave the user's app in front.
        .onAppear { if Snapshots.folder == nil { NSApp.activate(ignoringOtherApps: true) } }
    }

    @ViewBuilder
    private var detail: some View {
        switch shown {
        case .general:
            GeneralPane().navigationTitle("General")
        case .rule(let id):
            RuleEditor(ruleID: id, select: { pane = $0 })
                .id(id)
                .navigationTitle(settings.rule(id: id)?.name ?? "Rule")
        case .about:
            AboutPane().navigationTitle("About")
        case .logs:
            LogsPane(close: { pane = .about }).navigationTitle("Logs")
        }
    }

    @ViewBuilder
    private func ruleMenu(_ rule: Rule) -> some View {
        Button(rule.isEnabled ? "Turn Off" : "Turn On") {
            var changed = rule
            changed.isEnabled.toggle()
            settings.update(changed)
        }
        Button("Duplicate") { pane = .rule(settings.duplicate(rule).id) }
        Divider()
        Button("Move Up") { settings.move(rule, by: -1) }.disabled(settings.rules.first?.id == rule.id)
        Button("Move Down") { settings.move(rule, by: 1) }.disabled(settings.rules.last?.id == rule.id)
        Divider()
        Button("Delete", role: .destructive) { settings.remove(rule) }
    }
}

/// A sidebar row with a coloured square icon, as System Settings draws them.
struct PaneLabel: View {
    let title: String
    let symbol: String
    let color: Color

    var body: some View {
        Label {
            Text(title)
        } icon: {
            PaneIcon(symbol: symbol, color: color)
        }
    }
}

struct PaneIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 5))
    }
}

/// A rule in the sidebar: its name, its days and times, and a mark when it's on or has a problem.
private struct RuleRow: View {
    let rule: Rule
    let isActive: Bool

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(rule.name).lineLimit(1)
                    if isActive {
                        Circle().fill(.green).frame(width: 6, height: 6).help("On now")
                    }
                }
                Text(rule.isEnabled ? "\(Formatting.days(rule.days, firstWeekday: Calendar.current.firstWeekday)) · \(Formatting.window(rule, time: clockText))" : "Off")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } icon: {
            PaneIcon(symbol: rule.problems.isEmpty ? "moon.stars.fill" : "exclamationmark.triangle.fill",
                     color: !rule.isEnabled ? .gray : rule.problems.isEmpty ? .indigo : .orange)
        }
        .opacity(rule.isEnabled ? 1 : 0.6)
    }
}

/// "22:30" or "10:30 PM", as the user's clock shows times.
func clockText(_ time: TimeOfDay) -> String {
    let date = Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: Date()) ?? Date()
    return date.formatted(date: .omitted, time: .shortened)
}

// MARK: - General

private struct GeneralPane: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var controller: WindDownController
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                Toggle("Pause all rules", isOn: Binding(get: { settings.overrides.paused }, set: { controller.setPaused($0) }))
                Text("When two rules are on at the same time, the one higher in the sidebar wins. Drag rules to change their order.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Rules")
            }

            Section("Menu bar") {
                Toggle("Show the time left until bedtime", isOn: $settings.showsCountdown)
                Picker("When bedtime is within", selection: $settings.countdownHours) {
                    ForEach([1, 2, 3, 4, 6, 12], id: \.self) { hours in
                        Text(hours == 1 ? "1 hour" : "\(hours) hours").tag(hours)
                    }
                }
                .disabled(!settings.showsCountdown)
            }

            Section {
                Toggle("Open Wind-down at login", isOn: Binding(get: { opensAtLogin }, set: { setOpensAtLogin($0) }))
                if UpdateChecker.isHomebrew {
                    Text("Installed with Homebrew? `brew services start wind-down` does this too: use one or the other.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } header: {
                Text("Start")
            }

            Section {
                PermissionRow(title: "Notifications", detail: "For reminders shown as notifications.",
                              settingsURL: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
                PermissionRow(title: "Automation › System Events", detail: "For Dark Mode. macOS asks the first time a rule switches it.",
                              settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
                if !Grayscale.isAvailable {
                    Text("Grayscale isn't available on this version of macOS.").font(.caption).foregroundStyle(.orange)
                }
            } header: {
                Text("Permissions")
            } footer: {
                Text("Dimming, warmth, grayscale and the volume need no permission.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                LinkRow(link: "winddown://snooze?minutes=30", detail: "Push bedtime back 30 minutes")
                LinkRow(link: "winddown://skip", detail: "Skip tonight")
                LinkRow(link: "winddown://pause", detail: "Pause all rules")
                LinkRow(link: "winddown://resume", detail: "Undo a pause, snooze or skip")
            } header: {
                Text("Links")
            } footer: {
                Text("Open these from Shortcuts (Open URLs), a script (`open winddown://skip`) or any app.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func setOpensAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            AppLog.write("Couldn't \(on ? "add" : "remove") the login item: \(error.localizedDescription)")
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let settingsURL: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Open Settings") {
                if let url = URL(string: settingsURL) { NSWorkspace.shared.open(url) }
            }
        }
    }
}

private struct LinkRow: View {
    let link: String
    let detail: String

    var body: some View {
        HStack {
            Text(link).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
            Spacer()
            Text(detail).foregroundStyle(.secondary)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(link, forType: .string)
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .help("Copy")
        }
    }
}

// MARK: - About

/// In a scroll view, like the other panes: without one, the Settings sidebar can go blank.
private struct AboutPane: View {
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var updates: UpdateChecker
    @AppStorage(AppLog.enabledKey) private var logging = false
    @AppStorage(SettingsPane.defaultsKey) private var pane: SettingsPane = .about
    @AppStorage(Support.stoppedKey) private var supportStopped = false

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
                .frame(maxWidth: .infinity)
        }
    }

    private var content: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 88, height: 88)
            VStack(spacing: 2) {
                Text("Wind-down").font(.title2.bold())
                Text("Version \(updates.currentVersion)").foregroundStyle(.secondary)
            }

            UpdateStatus()

            VStack(spacing: 4) {
                Text("Made by Pedro Vicente").font(.headline)
                Link("pedrovicente.pt", destination: URL(string: "https://pedrovicente.pt")!)
            }

            HStack(spacing: 10) {
                Button {
                    AppLog.shared.sendFeedback(openURL: openURL)
                } label: {
                    Label("Send feedback or report a bug", systemImage: "ladybug")
                }
                Button {
                    AppLog.shared.setEnabled(true)
                    pane = .logs
                } label: {
                    Label(logging ? "Show debug logs" : "Enable debug logs", systemImage: "doc.text.magnifyingglass")
                }
                .help("Keeps a log of what Wind-down does, in Settings › Logs, and sends it with your feedback.")
            }
            if logging {
                Text("Debug logging is on: feedback includes the log.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Divider().frame(width: 280)

            Text("If Wind-down helps your evenings, a donation helps me keep developing open source and free software.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 400)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Support.donate()
            } label: {
                Label("Support Wind-down", systemImage: "heart.fill")
            }
            .controlSize(.large)
            Toggle("Ask now and then in the menu", isOn: Binding(get: { !supportStopped }, set: { supportStopped = !$0 }))
                .toggleStyle(.checkbox)
                .help("Every few months, a short note in the menu asks for a donation. It stops once you donate.")
                .foregroundStyle(.secondary)
                .fixedSize()
        }
    }
}

/// The update line in About: the new version when one is out, otherwise a manual check.
private struct UpdateStatus: View {
    @EnvironmentObject private var updates: UpdateChecker

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                if let latest = updates.available {
                    Label("Version \(latest.version) is available", systemImage: "arrow.down.circle.fill")
                        .foregroundStyle(.blue)
                    Button(UpdateChecker.isHomebrew ? "Update in Terminal…" : "Download") { UpdateChecker.update() }
                } else {
                    Button("Check for updates") { Task { await updates.check() } }
                        .disabled(updates.isChecking)
                    if updates.isChecking {
                        ProgressView().controlSize(.small)
                    } else if updates.lastCheckFailed {
                        Text("Couldn't reach GitHub.").foregroundStyle(.secondary)
                    } else if updates.lastChecked != nil {
                        Text("Up to date.").foregroundStyle(.secondary)
                    }
                }
            }
            if updates.available != nil {
                Text(UpdateChecker.howToUpdate)
                    .font(.caption).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Logs

/// The debug log, live: new lines appear at the bottom as Wind-down works.
private struct LogsPane: View {
    @Environment(\.openURL) private var openURL
    @ObservedObject private var appLog = AppLog.shared
    let close: () -> Void
    @State private var follow = true

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        if appLog.log.entries.isEmpty {
                            Text("Nothing logged yet. Lines appear here as rules come on and go off, and reminders show.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(appLog.log.entries) { entry in
                            Text(DebugLog.line(entry))
                                .font(.system(size: 11, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(entry.id)
                        }
                    }
                    .textSelection(.enabled)
                    .padding(12)
                }
                .background(Color(nsColor: .textBackgroundColor))
                .onChange(of: appLog.log.entries.last?.id) { _, last in
                    if follow, let last { proxy.scrollTo(last, anchor: .bottom) }
                }
                .onAppear {
                    if let last = appLog.log.entries.last?.id { proxy.scrollTo(last, anchor: .bottom) }
                }
            }
            Divider()
            HStack {
                Toggle("Follow new lines", isOn: $follow).toggleStyle(.checkbox)
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(appLog.log.text(), forType: .string)
                }
                Button("Show in Finder") { appLog.revealFile() }
                    .help("The log is also saved in ~/Library/Logs/Wind-down, with the lines from earlier launches.")
                Button("Clear") { appLog.clear() }
                Button("Turn off") {
                    appLog.setEnabled(false)
                    close()
                }
                Button {
                    appLog.sendFeedback(openURL: openURL)
                } label: {
                    Label("Send feedback", systemImage: "ladybug")
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
    }
}
