//
//  DiagnosticsLog.swift
//  Purgio
//
//  Created by ZeynepMüslim on 9.12.2026.
//

import Foundation

/// The breadcrumb trail behind `AppLog`: the last lines in memory (for the exception handler) and one file per launch
/// in `Documents/Purgio/Diagnostics/`, so a crash that kills the process outright (a Swift trap, a bad access) still
/// leaves the steps before it for the next launch's report. Each launch's file is kept for the next few launches.
final class DiagnosticsLog {

    static let shared = DiagnosticsLog()

    /// Lines kept in memory, what an exception report embeds.
    static let recentLineLimit = 200
    /// A launch's file is cut back to its newest half when it grows past this many lines.
    static let sessionLineLimit = 800
    /// Earlier launches' files kept beside the current one.
    static let keptSessionCount = 3

    static let currentSessionFileName = "session-current.log"
    private static let previousSessionPrefix = "session-"

    let directory: URL

    private let queue = DispatchQueue(label: "com.purgio.DiagnosticsLog.storage")
    private let lock = NSLock()
    private var recent: [String] = []
    private let now: () -> Date
    /// Only on `queue`. Nothing is written to disk before `startSession(header:)`.
    private var isSessionStarted = false
    private var linesInFile = 0

    private let timestampFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        formatter.timeZone = .current
        return formatter
    }()

    private convenience init() {
        self.init(directory: StoragePaths.purgio.appendingPathComponent("Diagnostics", isDirectory: true))
    }

    init(directory: URL, now: @escaping () -> Date = Date.init) {
        self.directory = directory
        self.now = now
    }

    var currentSessionURL: URL {
        directory.appendingPathComponent(Self.currentSessionFileName)
    }

    // MARK: - Sessions

    /// Moves the previous launch's file aside (keeping the newest `keptSessionCount`) and starts this launch's file
    /// with `header`. Called once, at launch.
    func startSession(header: String) {
        queue.sync {
            let fileManager = FileManager.default
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

            if fileManager.fileExists(atPath: currentSessionURL.path) {
                let stamp = Int(now().timeIntervalSince1970 * 1000)
                let archived = directory.appendingPathComponent("\(Self.previousSessionPrefix)\(stamp).log")
                try? fileManager.moveItem(at: currentSessionURL, to: archived)
            }
            for stale in previousSessionURLsOnQueue().dropFirst(Self.keptSessionCount) {
                try? fileManager.removeItem(at: stale)
            }

            let lines = ["=== " + header] + lock.locked { recent }
            try? (lines.joined(separator: "\n") + "\n").data(using: .utf8)?.write(to: currentSessionURL, options: .atomic)
            linesInFile = lines.count
            isSessionStarted = true
        }
    }

    /// Earlier launches' files, newest first.
    func previousSessionURLs() -> [URL] {
        queue.sync { previousSessionURLsOnQueue() }
    }

    private func previousSessionURLsOnQueue() -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names
            .filter { $0.hasPrefix(Self.previousSessionPrefix) && $0 != Self.currentSessionFileName }
            .sorted { stamp(of: $0) > stamp(of: $1) }
            .map { directory.appendingPathComponent($0) }
    }

    private func stamp(of fileName: String) -> Int {
        Int(fileName.dropFirst(Self.previousSessionPrefix.count).dropLast(".log".count)) ?? 0
    }

    // MARK: - Lines

    func append(category: String, message: String) {
        let line = "\(timestampFormatter.string(from: now())) [\(category)] \(message)"
        lock.locked {
            recent.append(line)
            if recent.count > Self.recentLineLimit {
                recent.removeFirst(recent.count - Self.recentLineLimit)
            }
        }
        queue.async { [weak self] in self?.write(line) }
    }

    /// The newest lines, oldest first. Safe to call from the uncaught-exception handler: when the crash happened
    /// while another thread held the lock it returns nothing instead of waiting forever.
    func recentLines() -> [String] {
        guard lock.try() else { return [] }
        defer { lock.unlock() }
        return recent
    }

    private func write(_ line: String) {
        guard isSessionStarted, let data = (line + "\n").data(using: .utf8) else { return }

        if linesInFile >= Self.sessionLineLimit {
            trimCurrentSession()
        }
        if let handle = try? FileHandle(forWritingTo: currentSessionURL) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
            linesInFile += 1
        } else {
            try? data.write(to: currentSessionURL, options: .atomic)
            linesInFile = 1
        }
    }

    /// Keeps the header and the newest half of the lines.
    private func trimCurrentSession() {
        guard let text = try? String(contentsOf: currentSessionURL, encoding: .utf8) else { return }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        let kept = Array(lines.prefix(1)) + ["… earlier lines of this launch dropped"] + lines.suffix(Self.sessionLineLimit / 2)
        try? (kept.joined(separator: "\n") + "\n").data(using: .utf8)?.write(to: currentSessionURL, options: .atomic)
        linesInFile = kept.count
    }

    #if DEBUG
    /// Tests only: waits for the pending writes.
    func flush() {
        queue.sync {}
    }
    #endif
}

private extension NSLock {
    func locked<T>(_ body: () -> T) -> T {
        lock()
        defer { unlock() }
        return body()
    }
}
