import AppKit
import WindDownCore
import CoreGraphics
import Foundation

/// Dims and warms every display by scaling its gamma table: works on built-in and external
/// displays alike, needs no permission, and macOS puts the tables back by itself when Wind-down
/// quits or crashes, so a screen can't be left dark.
@MainActor
final class ScreenTint {
    private struct Table {
        var red: [CGGammaValue]
        var green: [CGGammaValue]
        var blue: [CGGammaValue]
    }

    /// Each display's own table, read before Wind-down changed it.
    private var originals: [CGDirectDisplayID: Table] = [:]
    /// What's applied now, nil when the displays are as they were.
    private(set) var applied: ScreenMath.Channels?

    /// Applies `dim` and `warmth`; none of either puts the displays back.
    func apply(dim: Double, warmth: Double) {
        let channels = ScreenMath.channels(dim: dim, warmth: warmth)
        guard channels != .identity else {
            restore()
            return
        }
        for display in Self.onlineDisplays() {
            let table: Table
            if let original = originals[display] {
                table = original
            } else {
                // A display Wind-down hasn't changed yet (none before the first apply, or one just
                // plugged in): its table now is its own.
                table = Self.read(display)
                originals[display] = table
            }
            let red = ScreenMath.scaled(table.red, by: channels.red)
            let green = ScreenMath.scaled(table.green, by: channels.green)
            let blue = ScreenMath.scaled(table.blue, by: channels.blue)
            let result = CGSetDisplayTransferByTable(display, UInt32(red.count), red, green, blue)
            if result != .success, applied != channels {
                AppLog.write("Couldn't change the colours of display \(display): error \(result.rawValue)")
            }
        }
        applied = channels
    }

    /// Puts every display back as it was.
    func restore() {
        guard applied != nil else { return }
        CGDisplayRestoreColorSyncSettings()
        applied = nil
        originals.removeAll()
    }

    /// Displays were added, removed or rearranged: their own tables are read again before the
    /// tint goes back on, since a display that went away and came back may have a new one.
    func displaysChanged() {
        guard let channels = applied else {
            originals.removeAll()
            return
        }
        CGDisplayRestoreColorSyncSettings()
        originals.removeAll()
        applied = nil
        for display in Self.onlineDisplays() { originals[display] = Self.read(display) }
        applied = channels
    }

    private static func onlineDisplays() -> [CGDirectDisplayID] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count = UInt32(0)
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }

    private static func read(_ display: CGDirectDisplayID) -> Table {
        let capacity = CGDisplayGammaTableCapacity(display)
        var red = [CGGammaValue](repeating: 0, count: Int(capacity))
        var green = red
        var blue = red
        var count = UInt32(0)
        if capacity > 1, CGGetDisplayTransferByTable(display, capacity, &red, &green, &blue, &count) == .success, count > 1 {
            let n = Int(count)
            return Table(red: Array(red.prefix(n)), green: Array(green.prefix(n)), blue: Array(blue.prefix(n)))
        }
        let identity = ScreenMath.identityTable(count: 256)
        return Table(red: identity, green: identity, blue: identity)
    }
}

/// Grayscale, through a call Core Graphics doesn't publish (the one behind Accessibility's
/// colour filters). Looked up when needed, so a macOS without it just has no grayscale.
@MainActor
enum Grayscale {
    private typealias Setter = @convention(c) (Bool) -> Void
    private typealias Getter = @convention(c) () -> Bool

    private static let setter: Setter? = symbol(["CGDisplayForceToGray", "SLDisplayForceToGray"])
    private static let getter: Getter? = symbol(["CGDisplayUsesForceToGray", "SLDisplayUsesForceToGray"])

    static var isAvailable: Bool { setter != nil }

    static var isOn: Bool { getter?() ?? false }

    static func set(_ on: Bool) {
        guard let setter else {
            AppLog.write("Grayscale isn't available on this version of macOS.")
            return
        }
        setter(on)
    }

    private static func symbol<T>(_ names: [String]) -> T? {
        for path in ["/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics",
                     "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"] {
            guard let handle = dlopen(path, RTLD_LAZY) else { continue }
            for name in names {
                if let pointer = dlsym(handle, name) { return unsafeBitCast(pointer, to: T.self) }
            }
        }
        return nil
    }
}
