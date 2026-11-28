import Foundation

/// `bedtime://` links, for Shortcuts ("Open URL"), scripts (`open bedtime://skip`) and other apps.
public enum BedtimeLink: Equatable, Sendable {
    /// `bedtime://snooze?minutes=30`: pushes bedtime back (15 minutes when not given).
    case snooze(minutes: Int)
    /// `bedtime://skip`: skips tonight.
    case skipTonight
    /// `bedtime://pause`: turns every rule off until resumed.
    case pause
    /// `bedtime://resume`: undoes a pause, a snooze and a skip.
    case resume
    /// `bedtime://settings`: opens Settings.
    case settings

    public static let scheme = "bedtime"

    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        // bedtime://snooze and bedtime:snooze both work. Apple's URL has no path for the second,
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
        case .snooze(let minutes): URL(string: "bedtime://snooze?minutes=\(minutes)")!
        case .skipTonight: URL(string: "bedtime://skip")!
        case .pause: URL(string: "bedtime://pause")!
        case .resume: URL(string: "bedtime://resume")!
        case .settings: URL(string: "bedtime://settings")!
        }
    }
}
