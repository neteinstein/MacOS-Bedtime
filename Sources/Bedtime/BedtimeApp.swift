import AppKit
import BedtimeCore
import SwiftUI

@main
struct BedtimeApp: App {
    @StateObject private var settings: SettingsStore
    @StateObject private var controller: BedtimeController
    @StateObject private var updates: UpdateChecker
    @StateObject private var menuBarItem = MenuBarItem.shared
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        let demo = Demo.isRequested
        if !demo {
            Self.quitIfAlreadyRunning()
            AppLog.write("Bedtime \(AppLog.version) started")
        } else {
            Notifier.isEnabled = false
        }
        let settings = demo ? Demo.makeSettings() : SettingsStore()
        let controller = BedtimeController(settings: settings, demo: demo, clock: demo ? { Demo.now } : { Date() })
        let updates = UpdateChecker(defaults: demo ? Demo.defaults : .standard, checks: !demo)
        _settings = StateObject(wrappedValue: settings)
        _controller = StateObject(wrappedValue: controller)
        _updates = StateObject(wrappedValue: updates)
        AppDelegate.controller = controller
        if demo {
            Snapshots.context = Snapshots.Context(settings: settings, controller: controller, updates: updates)
            // Screenshots need no menu bar icon of their own.
            if Snapshots.folder != nil { MenuBarItem.shared.isInserted = false }
        }
    }

    /// Only one copy runs at a time: two would fight over the volume and the screen. A copy
    /// started after an update takes over from the older one still running; any other later
    /// copy quits, and asks the running one to put its menu bar icon back.
    private static func quitIfAlreadyRunning() {
        let mine = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .filter { $0.processIdentifier != getpid() }
        guard !others.isEmpty else { return }
        let older = others.filter { other in
            let version = other.bundleURL.flatMap { Bundle(url: $0) }?
                .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
            return UpdateCheck.isNewer(mine, than: version)
        }
        guard older.count == others.count else {
            AppLog.write("Bedtime is already running, so this copy quits")
            DistributedNotificationCenter.default().postNotificationName(
                AppDelegate.showMenuBarItem, object: nil, userInfo: nil, deliverImmediately: true)
            exit(0)
        }
        AppLog.write("Bedtime \(mine) takes over from the older copy that was running")
        older.forEach { $0.terminate() }
        let deadline = Date().addingTimeInterval(5)
        while older.contains(where: { !$0.isTerminated }), Date() < deadline { Thread.sleep(forTimeInterval: 0.1) }
        older.filter { !$0.isTerminated }.forEach { $0.forceTerminate() }
    }

    var body: some Scene {
        MenuBarExtra(isInserted: $menuBarItem.isInserted) {
            MenuView()
                .environmentObject(settings)
                .environmentObject(controller)
                .environmentObject(updates)
        } label: {
            MenuBarLabel(settings: settings, controller: controller)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(settings)
                .environmentObject(controller)
                .environmentObject(updates)
        }
    }
}

/// The moon in the menu bar: with the time left until bedtime when it's close (if that's on),
/// filled while a rule is on, and a pause sign while every rule is paused.
struct MenuBarLabel: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var controller: BedtimeController
    #if compiler(>=6.0)
    @Environment(\.openSettings) private var openSettings
    #endif

    var body: some View {
        let content = Self.content(plan: controller.plan, settings: settings, now: controller.minute)
        HStack(spacing: 3) {
            Image(systemName: content.symbol)
            if let text = content.text { Text(text) }
        }
        .onAppear {
            #if compiler(>=6.0)
            SettingsOpener.register(openSettings)
            #endif
        }
    }

    static func content(plan: Plan, settings: SettingsStore, now: Date) -> (symbol: String, text: String?) {
        if settings.overrides.paused { return ("moon.zzz", nil) }
        if let active = plan.active, active.isInWindow { return ("moon.stars.fill", nil) }
        if settings.showsCountdown, let next = plan.next,
           next.effectiveStart.timeIntervalSince(now) <= TimeInterval(settings.countdownHours * 3600) {
            return ("moon", Formatting.countdown(from: now, to: next.effectiveStart))
        }
        return ("moon", nil)
    }
}

/// Opens Settings from anywhere: the menu, a `bedtime://settings` link, a notification.
@MainActor
enum SettingsOpener {
    #if compiler(>=6.0)
    private static var action: OpenSettingsAction?

    static func register(_ action: OpenSettingsAction) {
        self.action = action
    }
    #endif

    static func open(at pane: SettingsPane? = nil) {
        if let pane { UserDefaults.standard.set(pane.rawValue, forKey: SettingsPane.defaultsKey) }
        NSApp.activate(ignoringOtherApps: true)
        #if compiler(>=6.0)
        if let action {
            action()
        } else {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
        #else
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        #endif
        // The window exists only after the action returns. A menu bar app isn't always let to
        // the front, so it's brought there by hand.
        DispatchQueue.main.async {
            guard let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "com_apple_SwiftUI_Settings_window" })
            else { return }
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
    }
}

/// Whether the menu bar icon is in the menu bar, as the `MenuBarExtra`'s binding. Without a
/// binding, SwiftUI quits the app when the icon is removed (⌘-dragged out, or hidden in System
/// Settings › Menu Bar), and the rules would stop. With it the app keeps running without the
/// icon, and opening the app again puts it back.
@MainActor
final class MenuBarItem: ObservableObject {
    static let shared = MenuBarItem()

    /// Publishes only real changes: SwiftUI writes the binding back while it updates the scene,
    /// and publishing every write re-renders the scene, which writes it again, without end.
    var isInserted: Bool {
        get { inserted }
        set {
            guard newValue != inserted else { return }
            objectWillChange.send()
            inserted = newValue
            AppLog.write(newValue ? "The menu bar icon is back" : "The menu bar icon was removed; open Bedtime again to bring it back")
        }
    }

    private var inserted = true
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static var controller: BedtimeController?

    /// Posted by a later copy as it quits, so opening the app again brings the icon back.
    nonisolated static let showMenuBarItem = Notification.Name("org.neteinstein.bedtime.showMenuBarItem")

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Snapshots.folder != nil {
            Snapshots.run()
            return
        }
        guard !Demo.isRequested else { return }
        Support.recordFirstRun()
        Self.controller?.start()
        DistributedNotificationCenter.default().addObserver(forName: Self.showMenuBarItem, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { MenuBarItem.shared.isInserted = true }
        }
    }

    /// `bedtime://` links: see `BedtimeLink`.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            if let link = BedtimeLink(url: url) {
                AppLog.write("Link: \(url.absoluteString)")
                Self.controller?.open(link)
            }
        }
    }

    /// Opening the app while it runs: Finder, Spotlight or `open`.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MenuBarItem.shared.isInserted = true
        return true
    }

    /// Grayscale outlives the app, unlike the dimming, so it goes off with it. The next launch
    /// turns it back on if a rule still wants it.
    func applicationWillTerminate(_ notification: Notification) {
        if Self.controller?.state.grayscaleOn == true, Grayscale.isAvailable { Grayscale.set(false) }
    }
}
