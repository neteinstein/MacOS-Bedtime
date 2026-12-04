import AppKit
import WindDownCore
import Foundation
import os
import SwiftUI

/// Wind-down's log. Every line goes to the system log (Console.app, `log show`); with debug
/// logging on, also to Settings › Logs and to `~/Library/Logs/Wind-down/debug.log`, which keeps
/// earlier launches too, so feedback can carry what happened.
@MainActor
final class AppLog: ObservableObject {
    static let shared = AppLog()
    static let enabledKey = "debugLogging"

    @Published private(set) var log = DebugLog()

    nonisolated private static let logger = Logger(subsystem: "org.neteinstein.winddown", category: "app")

    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: enabledKey) }

    static var file: URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs/Wind-down/debug.log")
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    static var system: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    /// Logs `message`, from any thread.
    nonisolated static func write(_ message: String) {
        logger.info("\(message, privacy: .public)")
        let date = Date()
        Task { @MainActor in shared.append(message, at: date) }
    }

    private func append(_ message: String, at date: Date) {
        guard Self.isEnabled else { return }
        log.append(message, at: date)
        Self.appendToFile(DebugLog.line(log.entries[log.entries.count - 1]) + "\n")
    }

    func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
        if enabled {
            Self.write("Debug logging on. Wind-down \(Self.version), \(Self.system)")
        } else {
            log.clear()
            try? FileManager.default.removeItem(at: Self.file)
        }
        objectWillChange.send()
    }

    func clear() {
        log.clear()
        try? FileManager.default.removeItem(at: Self.file)
    }

    func revealFile() {
        if FileManager.default.fileExists(atPath: Self.file.path) {
            NSWorkspace.shared.activateFileViewerSelecting([Self.file])
        } else {
            NSWorkspace.shared.open(Self.file.deletingLastPathComponent())
        }
    }

    /// Opens a new GitHub issue with the newest lines of the log in it, and copies the whole log
    /// to the clipboard, since a link can only carry so much.
    func sendFeedback(openURL: OpenURLAction) {
        guard Self.isEnabled else {
            let body = DebugLog.feedbackBody(version: Self.version, system: Self.system, log: "")
            openURL(DebugLog.newIssueURL(repo: UpdateChecker.repoPage, body: body))
            return
        }
        let saved = (try? String(contentsOf: Self.file, encoding: .utf8)) ?? ""
        let text = saved.isEmpty ? log.text() : saved
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        let body = DebugLog.feedbackBody(version: Self.version, system: Self.system, log: text)
        openURL(DebugLog.newIssueURL(repo: UpdateChecker.repoPage, body: body))
    }

    /// Appends to the log file, keeping it under a megabyte by dropping its older half.
    private static func appendToFile(_ line: String) {
        let url = file
        let manager = FileManager.default
        try? manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let size = (try? manager.attributesOfItem(atPath: url.path))?[.size] as? Int, size > 1_000_000,
           let text = try? String(contentsOf: url, encoding: .utf8) {
            try? String(text.suffix(text.count / 2)).write(to: url, atomically: true, encoding: .utf8)
        }
        guard let data = line.data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url, options: .atomic)
        }
    }
}
