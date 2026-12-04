import Foundation

/// `winddown://` links, for Shortcuts ("Open URL"), scripts (`open winddown://skip`) and other apps.
public enum WindDownLink: Equatable, Sendable {
    /// `winddown://snooze?minutes=30`: pushes bedtime back (15 minutes when not given).
    case snooze(minutes: Int)
    /// `winddown://skip`: skips tonight.
    case skipTonight
    /// `winddown://pause`: turns every rule off until resumed.
    case pause
    /// `winddown://resume`: undoes a pause, a snooze and a skip.
    case resume
    /// `winddown://settings`: opens Settings.
    case settings

    public static let scheme = "winddown"
    /// The app's scheme from before it was renamed from Bedtime, still opened so that shortcuts
    /// and scripts made for it keep working.
    public static let legacyScheme = "bedtime"

    public init?(url: URL) {
        guard let scheme = url.scheme?.lowercased(), scheme == Self.scheme || scheme == Self.legacyScheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        // winddown://snooze and winddown:snooze both work. Apple's URL has no path for the second,
        // so it's read from the components.
        let host = components.host ?? ""
        let command = (host.isEmpty ? components.path : host)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        let query = components.queryItems ?? []
        switch command {
        case "snooze":
            let minutes = query.first { $0.name == "minutes" }?.value.flatMap(Int.init) ?? 15
            guard (1...12 * 60).contains(minutes) else { return nil }
            self = .snooze(minutes: minutes)
        case "skip", "skip-tonight", "skiptonight": self = .skipTonight
        case "pause": self = .pause
        case "resume": self = .resume
        case "settings", "preferences": self = .settings
        default: return nil
        }
    }

    public var url: URL {
        switch self {
        case .snooze(let minutes): URL(string: "winddown://snooze?minutes=\(minutes)")!
        case .skipTonight: URL(string: "winddown://skip")!
        case .pause: URL(string: "winddown://pause")!
        case .resume: URL(string: "winddown://resume")!
        case .settings: URL(string: "winddown://settings")!
        }
    }
}
