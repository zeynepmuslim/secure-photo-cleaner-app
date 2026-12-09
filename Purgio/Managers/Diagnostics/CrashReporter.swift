//
//  CrashReporter.swift
//  Purgio
//
//  Created by ZeynepMüslim on 9.12.2026.
//

import Foundation
import MachO
import MetricKit
import UIKit

extension Notification.Name {
    /// Posted on main when a crash report is saved after launch (MetricKit delivers a crash some time after the
    /// next launch). Home offers to send it.
    static let crashReportAvailable = Notification.Name("crashReportAvailable")
}

/// Records crashes on the device so the next launch can offer to send them to the developer by Mail.
///
/// Two sources, both local: an uncaught Objective-C exception (UIKit's "invalid batch updates", AVFoundation's
/// "removeTimeObserver" …) is written by the exception handler with its reason, stack and the breadcrumbs at that
/// moment; every other crash (a Swift trap, a bad access, a watchdog kill) comes from MetricKit's diagnostic
/// payload, delivered on a later launch. Nothing leaves the device unless the user sends the Mail.
final class CrashReporter: NSObject {

    static let shared = CrashReporter()

    /// What a report holds: a readable summary for the Mail body and the files to attach.
    struct Report {
        struct Attachment {
            let fileName: String
            let mimeType: String
            let data: Data
        }
        let summary: String
        let attachments: [Attachment]
    }

    let pendingDirectory: URL
    private let log: DiagnosticsLog
    private let queue = DispatchQueue(label: "com.purgio.CrashReporter.storage")
    private var isStarted = false

    private convenience override init() {
        self.init(
            pendingDirectory: StoragePaths.purgio.appendingPathComponent("Diagnostics/Pending", isDirectory: true),
            log: .shared)
    }

    init(pendingDirectory: URL, log: DiagnosticsLog) {
        self.pendingDirectory = pendingDirectory
        self.log = log
        super.init()
    }

    // MARK: - Start

    /// Starts this launch's breadcrumb file and installs both recorders. Called first thing at launch.
    func start() {
        guard !isStarted else { return }
        isStarted = true

        log.startSession(header: "Launch \(Self.environmentLine())")
        try? FileManager.default.createDirectory(at: pendingDirectory, withIntermediateDirectories: true)

        CrashReporter.previousExceptionHandler = NSGetUncaughtExceptionHandler()
        NSSetUncaughtExceptionHandler { exception in
            CrashReporter.shared.record(exception: exception)
            CrashReporter.previousExceptionHandler?(exception)
        }

        MXMetricManager.shared.add(self)
        observeLifecycle()
    }

    private static var previousExceptionHandler: (@convention(c) (NSException) -> Void)?

    private func observeLifecycle() {
        let center = NotificationCenter.default
        let events: [(Notification.Name, String)] = [
            (UIApplication.didEnterBackgroundNotification, "entered background"),
            (UIApplication.willEnterForegroundNotification, "entering foreground"),
            (UIApplication.didReceiveMemoryWarningNotification, "memory warning"),
            (UIApplication.willTerminateNotification, "will terminate"),
        ]
        for (name, message) in events {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                AppLog.breadcrumb(.app, message)
            }
        }
    }

    // MARK: - Recording

    /// Writes the exception synchronously: the process ends right after this returns.
    func record(exception: NSException) {
        let lines = [
            "Exception crash at \(Self.timestamp(Date()))",
            Self.environmentLine(),
            Self.binaryImageLine(),
            "",
            "Name  : \(exception.name.rawValue)",
            "Reason: \(exception.reason ?? "-")",
            "",
            "Stack:",
        ] + exception.callStackSymbols + [
            "",
            "Last actions (oldest first):",
        ] + log.recentLines()

        let url = pendingDirectory.appendingPathComponent("exception-\(Self.fileStamp()).txt")
        try? lines.joined(separator: "\n").data(using: .utf8)?.write(to: url, options: .atomic)
    }

    /// Saves the crashes in a MetricKit delivery: a readable summary and the raw JSON (its call stacks carry the
    /// binary UUID and offsets, so they symbolicate with the build's dSYM).
    func record(diagnostics payloads: [(json: Data, crashes: [String], begin: Date, end: Date)]) {
        var saved = false
        for payload in payloads where !payload.crashes.isEmpty {
            let stamp = Self.fileStamp()
            let summary = [
                "MetricKit crash, reported for \(Self.timestamp(payload.begin)) – \(Self.timestamp(payload.end))",
                "(the launch files attached show the steps before it)",
                "",
            ] + payload.crashes
            try? summary.joined(separator: "\n").data(using: .utf8)?
                .write(to: pendingDirectory.appendingPathComponent("metrickit-\(stamp).txt"), options: .atomic)
            try? payload.json.write(to: pendingDirectory.appendingPathComponent("metrickit-\(stamp).json"), options: .atomic)
            saved = true
        }
        guard saved else { return }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .crashReportAvailable, object: nil)
        }
    }

    // MARK: - Pending report

    var hasPendingReport: Bool {
        !pendingFileURLs().isEmpty
    }

    /// Everything saved since the last send or discard, plus the earlier launches' breadcrumb files; nil when nothing
    /// is waiting.
    func pendingReport() -> Report? {
        let pending = pendingFileURLs()
        guard !pending.isEmpty else { return nil }

        var sections = ["Purgio crash report", Self.environmentLine(), Self.binaryImageLine(), ""]
        var attachments: [Report.Attachment] = []
        for url in pending {
            guard let data = try? Data(contentsOf: url) else { continue }
            let isJSON = url.pathExtension == "json"
            attachments.append(.init(
                fileName: url.lastPathComponent, mimeType: isJSON ? "application/json" : "text/plain", data: data))
            if !isJSON, let text = String(data: data, encoding: .utf8) {
                // The body gets the top of each crash; the attachment has all of it
                sections.append(text.split(separator: "\n", omittingEmptySubsequences: false).prefix(40)
                    .joined(separator: "\n"))
                sections.append("")
            }
        }
        for url in log.previousSessionURLs() {
            guard let data = try? Data(contentsOf: url) else { continue }
            attachments.append(.init(fileName: url.lastPathComponent, mimeType: "text/plain", data: data))
        }
        return Report(summary: sections.joined(separator: "\n"), attachments: attachments)
    }

    /// Drops the saved crashes (after a send, or when the user declines). The launch files stay; they rotate out.
    func discardPendingReport() {
        for url in pendingFileURLs() {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func pendingFileURLs() -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: pendingDirectory.path)) ?? []
        return names.sorted().map { pendingDirectory.appendingPathComponent($0) }
    }

    // MARK: - Environment

    static func environmentLine() -> String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "-"
        let build = info?["CFBundleVersion"] as? String ?? "-"
        let language = Bundle.main.preferredLocalizations.first ?? "-"
        return "Purgio \(version) (\(build)) · iOS \(UIDevice.current.systemVersion) · \(hardwareModel()) · \(language)"
    }

    /// e.g. "iPhone17,1" (the simulator reports the model it simulates).
    static func hardwareModel() -> String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated + " (Simulator)"
        }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    /// The app binary's UUID and load address, what `atos` needs to symbolicate the exception stack:
    /// `atos -arch arm64 -o Purgio.app.dSYM/Contents/Resources/DWARF/Purgio -l <load address> <addresses>`.
    static func binaryImageLine() -> String {
        for index in 0..<_dyld_image_count() {
            guard let header = _dyld_get_image_header(index),
                  header.pointee.filetype == UInt32(MH_EXECUTE) else { continue }
            let address = String(format: "0x%lx", UInt(bitPattern: header))
            return "Binary: \(machOUUID(header) ?? "-") loaded at \(address)"
        }
        return "Binary: -"
    }

    private static func machOUUID(_ header: UnsafePointer<mach_header>) -> String? {
        var command = UnsafeRawPointer(header).advanced(by: MemoryLayout<mach_header_64>.size)
        for _ in 0..<header.pointee.ncmds {
            let load = command.assumingMemoryBound(to: load_command.self).pointee
            if load.cmd == UInt32(LC_UUID) {
                let uuid = command.assumingMemoryBound(to: uuid_command.self).pointee.uuid
                return UUID(uuid: uuid).uuidString
            }
            command = command.advanced(by: Int(load.cmdsize))
        }
        return nil
    }

    private static func timestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    private static func fileStamp() -> String {
        String(Int(Date().timeIntervalSince1970 * 1000))
    }
}

// MARK: - MXMetricManagerSubscriber
extension CrashReporter: MXMetricManagerSubscriber {
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let saved = payloads.map { payload in
            (
                json: payload.jsonRepresentation(),
                crashes: (payload.crashDiagnostics ?? []).map(Self.describe),
                begin: payload.timeStampBegin,
                end: payload.timeStampEnd
            )
        }
        queue.async { [weak self] in self?.record(diagnostics: saved) }
    }

    private static func describe(_ crash: MXCrashDiagnostic) -> String {
        var lines = [
            "App version : \(crash.applicationVersion)",
            "OS          : \(crash.metaData.osVersion)",
            "Device      : \(crash.metaData.deviceType)",
            "Exception   : type \(crash.exceptionType?.stringValue ?? "-"), code \(crash.exceptionCode?.stringValue ?? "-")",
            "Signal      : \(crash.signal?.stringValue ?? "-")",
            "Termination : \(crash.terminationReason ?? "-")",
            "Memory      : \(crash.virtualMemoryRegionInfo ?? "-")",
        ]
        if #available(iOS 17.0, *), let reason = crash.exceptionReason {
            lines.append("Reason      : \(reason.exceptionName): \(reason.composedMessage)")
        }
        lines.append("")
        return lines.joined(separator: "\n")
    }
}
