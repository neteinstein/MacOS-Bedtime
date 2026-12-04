import AppKit
import WindDownCore
import Foundation

/// Checks GitHub for a newer version once a day, and on demand. A Homebrew install compares
/// with the version the tap serves, which is what `brew upgrade` installs; any other copy with
/// the newest release, or the version on the main branch before there's a release.
@MainActor
final class UpdateChecker: ObservableObject {
    static let repoPage = URL(string: "https://github.com/neteinstein/MacOS-Wind-down")!
    /// Where About's Support button, the menu's heart and its ask for a donation lead.
    static let donatePage = URL(string: "https://www.pedrovicente.pt/donate")!
    static let downloadDMG = URL(string: "https://github.com/neteinstein/MacOS-Wind-down/releases/latest/download/Wind-down.dmg")!
    private static let releaseAPI = URL(string: "https://api.github.com/repos/neteinstein/MacOS-Wind-down/releases/latest")!
    private static let mainInfoPlist = URL(string: "https://raw.githubusercontent.com/neteinstein/MacOS-Wind-down/main/Support/Info.plist")!
    private static let tapFormula = URL(string: "https://raw.githubusercontent.com/neteinstein/homebrew-tap/main/Formula/wind-down.rb")!

    static let isHomebrew = UpdateCheck.isHomebrewBundle(Bundle.main.bundleURL.resolvingSymlinksInPath())

    @Published private(set) var available: UpdateCheck.Latest?
    @Published private(set) var isChecking = false
    @Published private(set) var lastChecked: Date?
    @Published private(set) var lastCheckFailed = false

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    private let defaults: UserDefaults
    private var timer: Timer?
    private let checks: Bool

    private enum Keys {
        static let lastChecked = "updateCheck.lastChecked"
        static let latestVersion = "updateCheck.latestVersion"
        static let latestURL = "updateCheck.latestURL"
    }

    /// `checks` is off in the demo, which reaches no server.
    init(defaults: UserDefaults = .standard, checks: Bool = true) {
        self.defaults = defaults
        self.checks = checks
        lastChecked = defaults.object(forKey: Keys.lastChecked) as? Date
        if let version = defaults.string(forKey: Keys.latestVersion), UpdateCheck.isNewer(version, than: currentVersion) {
            available = UpdateCheck.Latest(version: version, url: defaults.url(forKey: Keys.latestURL))
        }
        guard checks else { return }
        // Ticks every hour and checks once the last check is a day old, so the day counts across
        // sleep and relaunches, and a check that failed is tried again within the hour.
        let timer = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                Task { await self.checkIfDue() }
            }
        }
        timer.tolerance = 600
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        Task { await checkIfDue() }
    }

    func checkIfDue() async {
        guard UpdateCheck.isDue(lastChecked: lastChecked, now: Date()) else { return }
        await check()
    }

    func check() async {
        guard checks, !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        guard let latest = await fetchLatest() else {
            lastCheckFailed = true
            return
        }
        let now = Date()
        lastCheckFailed = false
        lastChecked = now
        available = UpdateCheck.isNewer(latest.version, than: currentVersion) ? latest : nil
        defaults.set(now, forKey: Keys.lastChecked)
        defaults.set(latest.version, forKey: Keys.latestVersion)
        defaults.set(latest.url, forKey: Keys.latestURL)
    }

    private func fetchLatest() async -> UpdateCheck.Latest? {
        if Self.isHomebrew {
            guard let data = await fetch(Self.tapFormula),
                  let version = UpdateCheck.version(fromFormula: String(decoding: data, as: UTF8.self))
            else { return nil }
            return UpdateCheck.Latest(version: version, url: Self.repoPage)
        }
        if let data = await fetch(Self.releaseAPI), let release = UpdateCheck.latest(fromReleaseJSON: data) {
            return release
        }
        if let data = await fetch(Self.mainInfoPlist), let version = UpdateCheck.version(fromInfoPlist: data) {
            return UpdateCheck.Latest(version: version, url: Self.repoPage)
        }
        return nil
    }

    private func fetch(_ url: URL) async -> Data? {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return data
    }

    /// How to get the new version: the Homebrew commands, or the disk image.
    static var howToUpdate: String {
        isHomebrew
            ? "In Terminal: brew update && brew upgrade wind-down, then brew services restart wind-down (or open Wind-down again). If Homebrew belongs to another account, Update in Terminal… asks for that account's password."
            : "Download Wind-down.dmg, quit Wind-down, and drag the new one into Applications, replacing the old one. Your rules are kept."
    }

    /// Opens what updates this copy: Terminal with the Homebrew commands, or the disk image download.
    static func update() {
        guard isHomebrew else {
            NSWorkspace.shared.open(downloadDMG)
            return
        }
        let bundle = Bundle.main.bundleURL.resolvingSymlinksInPath()
        let prefix = UpdateCheck.homebrewPrefix(ofBundle: bundle)?.path ?? "/opt/homebrew"
        let script = UpdateCheck.homebrewUpdateScript(prefix: prefix)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Update Wind-down.command")
        do {
            try script.write(to: url, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
            NSWorkspace.shared.open(url)
        } catch {
            AppLog.write("Couldn't write the update script: \(error.localizedDescription)")
        }
    }
}

/// Donations: the donate page, and what the menu's occasional ask for one remembers.
@MainActor
enum Support {
    /// When this copy first ran, so it waits a while before the first ask.
    static let firstRunKey = "supportFirstRun"
    /// When "Later" was last chosen on the ask.
    static let putAwayKey = "supportNudgePutAway"
    /// Set for good after a donation (the donate page opened from anywhere in the app) or
    /// "Don't Ask Again"; cleared by the checkbox in Settings › About.
    static let stoppedKey = "supportNudgeStopped"

    /// Off for the README's screenshots.
    static var showsNudge = true

    /// Opens the donate page, and stops the ask: whoever opened it has donated or chose not to.
    static func donate() {
        UserDefaults.standard.set(true, forKey: stoppedKey)
        NSWorkspace.shared.open(UpdateChecker.donatePage)
    }

    /// Notes the first run, at launch.
    static func recordFirstRun(_ defaults: UserDefaults = .standard, now: Date = Date()) {
        if defaults.object(forKey: firstRunKey) == nil {
            defaults.set(now.timeIntervalSince1970, forKey: firstRunKey)
        }
    }

    static func nudgeIsDue(now: Date, firstRun: Double, putAway: Double, stopped: Bool) -> Bool {
        guard showsNudge, firstRun > 0 else { return false }
        return SupportNudge.isDue(now: now,
                                  firstRun: Date(timeIntervalSince1970: firstRun),
                                  lastPutAway: putAway > 0 ? Date(timeIntervalSince1970: putAway) : nil,
                                  stopped: stopped)
    }
}
