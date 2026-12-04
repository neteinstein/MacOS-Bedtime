import Foundation

/// Wind-down was called Bedtime up to 1.0.2, with another bundle identifier, so its settings and
/// its saved state live under the old name. The first Wind-down to run takes them over.
public enum Rename {
    /// The bundle identifier the app had as Bedtime: its UserDefaults domain, its folder in
    /// Application Support, and what a copy of it still running reports.
    public static let oldBundleID = "org.neteinstein.bedtime"

    /// The settings to carry over from Bedtime's defaults domain: all of them, as long as this
    /// copy has no rules of its own yet (it has never run, or never saved anything). Keys this
    /// copy already has keep their value.
    public static func settingsToCarryOver(old: [String: Any]?, current: [String: Any]) -> [String: Any] {
        guard let old, !old.isEmpty, current["rules"] == nil else { return [:] }
        return old.filter { current[$0.key] == nil }
    }
}
