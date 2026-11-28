import AppKit
import BedtimeCore
import SwiftUI

/// Sample rules and a fixed clock, for trying the app (`BEDTIME_DEMO=1`) and for the README's
/// screenshots (`BEDTIME_SNAPSHOTS=<folder>`). The demo changes nothing on the Mac: no volume,
/// no screen, no apps, no reminders, and its settings are kept apart from the real ones.
@MainActor
enum Demo {
    static var isRequested: Bool {
        let environment = ProcessInfo.processInfo.environment
        return environment["BEDTIME_DEMO"] != nil || environment["BEDTIME_SNAPSHOTS"] != nil
    }

    static let defaults: UserDefaults = {
        let name = "org.neteinstein.bedtime.demo.\(getpid())"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }()

    /// The demo's clock: tonight at 22:50 unless a screenshot moves it.
    static var now = today(22, 50)

    static func today(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    static func makeSettings() -> SettingsStore {
        let windDown = Rule(
            name: "Wind down",
            days: Set(Weekday.allCases),
            start: TimeOfDay(hour: 22, minute: 30), end: TimeOfDay(hour: 7, minute: 0),
            fadeInMinutes: 30, fadeOutMinutes: 15,
            dimAmount: 0.45, warmth: 0.6,
            setsFocus: true, focusOnShortcut: "Sleep Focus On", focusOffShortcut: "Sleep Focus Off",
            remindsToWindDown: true, windDownMinutes: 15, reminderStyle: .fullScreen,
            quitsApps: true,
            apps: [AppRef(bundleID: "com.tinyspeck.slackmacgap", name: "Slack"), AppRef(bundleID: "com.apple.mail", name: "Mail")],
            sleepAction: .displays, sleepAfterMinutes: 60)
        let weekend = Rule(
            name: "Weekend",
            days: [.friday, .saturday],
            start: TimeOfDay(hour: 23, minute: 45), end: TimeOfDay(hour: 9, minute: 30),
            fadeInMinutes: 45,
            dimAmount: 0.3, warmth: 0.45,
            darkMode: true)
        let study = Rule(
            name: "Kids' study time",
            isEnabled: false,
            days: Weekday.weekdays,
            start: TimeOfDay(hour: 18, minute: 0), end: TimeOfDay(hour: 19, minute: 30),
            fadeInMinutes: 0,
            mutesSound: false, dimsScreen: false, warmsScreen: false,
            remindsToWindDown: false,
            quitsApps: true, apps: [AppRef(bundleID: "com.valvesoftware.steam", name: "Steam")])
        return SettingsStore(defaults: defaults, rules: [weekend, windDown, study])
    }
}

/// Renders the menu, the cards, the menu bar item and the Settings panes to PNG files, in light
/// and dark, then quits. Run by `scripts/screenshots.sh`.
@MainActor
enum Snapshots {
    struct Context {
        let settings: SettingsStore
        let controller: BedtimeController
        let updates: UpdateChecker
    }

    static var context: Context?

    static var folder: URL? {
        ProcessInfo.processInfo.environment["BEDTIME_SNAPSHOTS"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    static func run() {
        guard let folder, let context else {
            NSApp.terminate(nil)
            return
        }
        Support.showsNudge = false
        Task {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                await render(context, appearance: appearance, suffix: suffix, to: folder)
            }
            AppLog.write("Screenshots written to \(folder.path)")
            NSApp.terminate(nil)
        }
    }

    private static func render(_ context: Context, appearance: NSAppearance.Name, suffix: String, to folder: URL) async {
        func environment<V: View>(_ view: V) -> some View {
            view
                .environmentObject(context.settings)
                .environmentObject(context.controller)
                .environmentObject(context.updates)
                .defaultAppStorage(Demo.defaults)
        }
        func at(_ hour: Int, _ minute: Int) {
            Demo.now = Demo.today(hour, minute)
            context.controller.tick()
        }

        at(22, 50)
        await shoot(environment(MenuDesk { MenuView() }), "menu-night-\(suffix)", appearance, to: folder)
        at(21, 5)
        await shoot(environment(MenuDesk { MenuView() }), "menu-evening-\(suffix)", appearance, to: folder)
        await shoot(MenuBarStrips(settings: context.settings, controller: context.controller), "menu-bar-\(suffix)",
                    appearance, to: folder)
        at(22, 50)

        await shoot(CardDesk {
            CardView(symbol: "moon.stars.fill", title: "Time to wind down",
                     message: "Wind down starts at \(context.controller.time(Demo.today(22, 30))). Mutes · Dims 45% · Warm · Focus · Quits 2 apps.",
                     blursDesktop: false) {
                CardButton("Skip tonight", style: .plain) {}
                CardButton("Snooze 15 min", style: .secondary) {}
                CardButton("OK", style: .prominent) {}
            }
        }, "reminder-\(suffix)", appearance, to: folder)
        await shoot(CardDesk {
            SleepCountdownView(what: "The displays turn off", ruleName: "Wind down", deadline: Date().addingTimeInterval(42),
                               sleepNow: {}, cancel: {}, blursDesktop: false)
        }, "sleep-\(suffix)", appearance, to: folder, settle: 0.5)

        let panes: [(String, SettingsPane, CGFloat)] = [
            ("general", .general, 620),
            ("rule", .rule(context.settings.rules[1].id), 1480),
            ("about", .about, 620),
        ]
        for (name, pane, height) in panes {
            Demo.defaults.set(pane.rawValue, forKey: SettingsPane.defaultsKey)
            await shoot(environment(WindowFrame(title: "Settings") { SettingsView(fixedPane: pane, height: height) }),
                        "settings-\(name)-\(suffix)", appearance, to: folder)
        }
    }

    /// Lays `view` out in a borderless window off screen, waits for it to settle, and writes it
    /// to `<name>.png` at the screen's scale.
    private static func shoot<V: View>(_ view: V, _ name: String, _ appearance: NSAppearance.Name,
                                       to folder: URL, settle: Double = 1.2) async {
        // Drawn as in the window in front: sidebars and controls otherwise come out dimmed.
        let host = NSHostingView(rootView: view.environment(\.controlActiveState, .key))
        let size = host.fittingSize
        let window = SnapshotWindow(contentRect: NSRect(x: -20_000, y: -20_000, width: max(size.width, 100),
                                                        height: max(size.height, 100)),
                                    styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.setContentSize(host.fittingSize)
        // Not made key, and the app not activated: a run would otherwise take the keyboard from
        // whatever the user is typing in.
        window.orderFrontRegardless()
        try? await Task.sleep(for: .seconds(settle))
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(for: .milliseconds(300))
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name + ".png"))
        window.orderOut(nil)
    }
}

/// A borderless window that says it's the key one without being it, so what it shows draws as
/// in the window in front while the app stays in the background.
private final class SnapshotWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}

/// A slice of desktop under the menu bar, with the menu open below the moon.
private struct MenuDesk<Content: View>: View {
    @ViewBuilder let content: Content
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var controller: BedtimeController

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 14) {
                Spacer()
                MenuBarLabel(settings: settings, controller: controller)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.15), in: RoundedRectangle(cornerRadius: 5))
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent")
                Text(Demo.now, format: .dateTime.weekday().day().month().hour().minute())
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 16)
            .frame(height: 28)
            .background(.black.opacity(0.18))
            HStack {
                Spacer()
                content
                    .background(Color(nsColor: .windowBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
                    .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
                    .padding(.trailing, 150)
            }
            Spacer(minLength: 48)
        }
        .frame(width: 620)
        .background(Wallpaper())
    }
}

/// The menu bar item: the countdown before bedtime, on during the night, and paused.
private struct MenuBarStrips: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var controller: BedtimeController

    var body: some View {
        VStack(spacing: 12) {
            strip(symbol: "moon", text: Formatting.countdown(from: Demo.today(21, 5), to: Demo.today(22, 30)))
            strip(symbol: "moon.stars.fill", text: nil)
            strip(symbol: "moon.zzz", text: nil)
        }
        .padding(20)
        .frame(width: 460)
        .background(Wallpaper())
    }

    private func strip(symbol: String, text: String?) -> some View {
        HStack(spacing: 14) {
            Spacer()
            HStack(spacing: 3) {
                Image(systemName: symbol)
                if let text { Text(text) }
            }
            Image(systemName: "wifi")
            Image(systemName: "battery.75percent")
            Text(Demo.now, format: .dateTime.weekday().day().month().hour().minute())
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 14)
        .frame(height: 30)
        .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
    }
}

/// A card over a desktop with a couple of windows, blurred the way the card blurs the real one.
private struct CardDesk<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            ZStack(alignment: .topLeading) {
                Wallpaper()
                fakeWindow.frame(width: 560, height: 420).offset(x: 70, y: 60)
                fakeWindow.frame(width: 520, height: 380).offset(x: 520, y: 200)
            }
            .blur(radius: 18)
            Color.black.opacity(0.28)
            content
        }
        .frame(width: 1160, height: 720)
        .clipped()
    }

    private var fakeWindow: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Color(nsColor: .windowBackgroundColor))
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 7) {
                        Circle().fill(.red).frame(width: 12, height: 12)
                        Circle().fill(.yellow).frame(width: 12, height: 12)
                        Circle().fill(.green).frame(width: 12, height: 12)
                    }
                    ForEach(0..<7) { line in
                        Capsule().fill(.primary.opacity(0.12)).frame(width: CGFloat(140 + (line * 53) % 220), height: 10)
                    }
                }
                .padding(18)
            }
    }
}

/// A window's title bar around `content`, on the desktop.
private struct WindowFrame<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Circle().fill(Color(red: 1, green: 0.37, blue: 0.34)).frame(width: 12, height: 12)
                    Circle().fill(Color(red: 1, green: 0.74, blue: 0.18)).frame(width: 12, height: 12)
                    Circle().fill(Color(red: 0.16, green: 0.78, blue: 0.25)).frame(width: 12, height: 12)
                    Spacer()
                }
                .padding(.leading, 14)
            }
            .frame(height: 38)
            .background(.bar)
            Divider()
            content
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.3), radius: 22, y: 10)
        .padding(40)
        .background(Wallpaper())
    }
}

/// A night-sky desktop picture, like the app's icon.
private struct Wallpaper: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(
            colors: colorScheme == .dark
                ? [Color(red: 0.10, green: 0.10, blue: 0.30), Color(red: 0.25, green: 0.13, blue: 0.38)]
                : [Color(red: 0.72, green: 0.74, blue: 0.95), Color(red: 0.93, green: 0.78, blue: 0.86)],
            startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
