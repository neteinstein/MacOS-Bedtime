import AppKit
import WindDownCore
import Foundation

/// Light and Dark appearance, switched through System Events (macOS asks once for permission
/// to control it).
@MainActor
enum Appearance {
    /// When Wind-down last switched the appearance, to tell its own changes from the user's.
    private(set) static var lastSwitched = Date.distantPast

    /// Whether the Mac is in Dark Mode now.
    static var isDark: Bool {
        if let answer = run("tell application \"System Events\" to tell appearance preferences to get dark mode") {
            return answer.booleanValue
        }
        return UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    /// The appearance follows the time of day (Auto in System Settings › Appearance). Wind-down
    /// leaves it alone then, since switching would turn Auto off.
    static var isAutomatic: Bool {
        UserDefaults.standard.bool(forKey: "AppleInterfaceStyleSwitchesAutomatically")
    }

    @discardableResult
    static func setDark(_ dark: Bool) -> Bool {
        lastSwitched = Date()
        let done = run("tell application \"System Events\" to tell appearance preferences to set dark mode to \(dark)") != nil
        if !done {
            AppLog.write("Couldn't switch to \(dark ? "Dark" : "Light") Mode: allow Wind-down to control System Events in System Settings › Privacy & Security › Automation.")
        }
        return done
    }

    /// Posted by macOS whenever the appearance changes, whoever changed it.
    static let changed = Notification.Name("AppleInterfaceThemeChangedNotification")

    private static func run(_ source: String) -> NSAppleEventDescriptor? {
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error { AppLog.write("AppleScript failed: \(error[NSAppleScript.errorMessage] ?? error)") }
        return error == nil ? result : nil
    }
}

/// Runs shortcuts, shell scripts and `pmset`, off the main thread.
enum Runner {
    /// Runs the shortcut named `name` in Shortcuts, through its command line tool.
    static func runShortcut(_ name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        run("/usr/bin/shortcuts", ["run", name], label: "Shortcut “\(name)”")
    }

    /// Runs `script` with zsh, as the user, from their home folder.
    static func runScript(_ script: String, label: String) {
        guard !script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        run("/bin/zsh", ["-c", script], label: label)
    }

    static func sleepDisplays() {
        run("/usr/bin/pmset", ["displaysleepnow"], label: "Turning the displays off")
    }

    static func sleepMac() {
        run("/usr/bin/pmset", ["sleepnow"], label: "Putting the Mac to sleep")
    }

    /// The user's shortcuts, by name, for the pickers in Settings.
    static func shortcutNames() async -> [String] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let output = capture("/usr/bin/shortcuts", ["list"]) ?? ""
                let names = output.split(whereSeparator: \.isNewline).map(String.init).filter { !$0.isEmpty }
                continuation.resume(returning: names.sorted { $0.localizedStandardCompare($1) == .orderedAscending })
            }
        }
    }

    private static func run(_ tool: String, _ arguments: [String], label: String) {
        DispatchQueue.global(qos: .utility).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: tool)
            process.arguments = arguments
            process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
            let errors = Pipe()
            process.standardError = errors
            process.standardOutput = FileHandle.nullDevice
            do {
                try process.run()
                process.waitUntilExit()
                let message = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if process.terminationStatus == 0 {
                    AppLog.write("\(label): done")
                } else {
                    AppLog.write("\(label) failed (\(process.terminationStatus))\(message.isEmpty ? "" : ": \(message)")")
                }
            } catch {
                AppLog.write("\(label) couldn't start: \(error.localizedDescription)")
            }
        }
    }

    private static func capture(_ tool: String, _ arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}

/// Quits apps at bedtime and opens them again in the morning.
@MainActor
enum Apps {
    /// Asks each of `apps` that's running to quit, the way ⌘Q does (an app with unsaved
    /// changes can still ask about them), and returns the ones that were running.
    static func quit(_ apps: [AppRef]) -> [AppRef] {
        var quit: [AppRef] = []
        for app in apps {
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID)
            guard !running.isEmpty else { continue }
            running.forEach { $0.terminate() }
            quit.append(app)
        }
        if !quit.isEmpty { AppLog.write("Quit \(quit.map(\.name).joined(separator: ", "))") }
        return quit
    }

    /// Opens `apps` again, in the background, unless they're running already.
    static func reopen(_ apps: [AppRef]) {
        for app in apps where NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID).isEmpty {
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID) else {
                AppLog.write("Couldn't find \(app.name) to open it again")
                continue
            }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
                if let error { AppLog.write("Couldn't open \(app.name) again: \(error.localizedDescription)") }
            }
        }
        if !apps.isEmpty { AppLog.write("Opened again: \(apps.map(\.name).joined(separator: ", "))") }
    }

    /// The app at `url`, for the app list in Settings.
    static func ref(for url: URL) -> AppRef? {
        guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { return nil }
        let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent
        return AppRef(bundleID: id, name: name)
    }

    static func icon(for app: AppRef) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }
}
