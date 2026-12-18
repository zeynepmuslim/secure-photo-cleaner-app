//
//  DiagnosticsTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@Suite("Diagnostics log and crash reporter")
struct DiagnosticsTests {

    /// A clock that moves one second per read, so archived launch files get distinct names.
    private final class Clock {
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        func next() -> Date {
            date = date.addingTimeInterval(1)
            return date
        }
    }

    private func makeLog(_ directory: TemporaryDirectory, clock: Clock = Clock()) -> DiagnosticsLog {
        DiagnosticsLog(directory: directory.url, now: clock.next)
    }

    private func currentLines(_ log: DiagnosticsLog) throws -> [String] {
        try String(contentsOf: log.currentSessionURL, encoding: .utf8).split(separator: "\n").map(String.init)
    }

    @Test func writesNothingToDiskBeforeTheSessionStarts() {
        let directory = TemporaryDirectory()
        let log = makeLog(directory)
        log.append(category: "test", message: "early")
        log.flush()

        #expect(!FileManager.default.fileExists(atPath: log.currentSessionURL.path))
        #expect(log.recentLines().count == 1)
    }

    @Test func sessionFileStartsWithTheHeaderAndEarlierLines() throws {
        let directory = TemporaryDirectory()
        let log = makeLog(directory)
        log.append(category: "app", message: "before start")
        log.startSession(header: "Launch A")
        log.append(category: "review", message: "swipe left")
        log.flush()

        let lines = try currentLines(log)
        #expect(lines.first == "=== Launch A")
        #expect(lines.contains { $0.hasSuffix("[app] before start") })
        #expect(lines.last?.hasSuffix("[review] swipe left") == true)
    }

    @Test func keepsOnlyTheNewestPreviousLaunches() {
        let directory = TemporaryDirectory()
        let clock = Clock()
        for launch in 1...(DiagnosticsLog.keptSessionCount + 2) {
            let log = makeLog(directory, clock: clock)
            log.startSession(header: "Launch \(launch)")
            log.flush()
        }

        let log = makeLog(directory, clock: clock)
        let previous = log.previousSessionURLs()
        #expect(previous.count == DiagnosticsLog.keptSessionCount)
        let newest = previous.first.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        #expect(newest?.hasPrefix("=== Launch \(DiagnosticsLog.keptSessionCount + 1)") == true)
    }

    @Test func recentLinesAreCapped() {
        let directory = TemporaryDirectory()
        let log = makeLog(directory)
        for index in 0..<(DiagnosticsLog.recentLineLimit + 25) {
            log.append(category: "test", message: "line \(index)")
        }

        let recent = log.recentLines()
        #expect(recent.count == DiagnosticsLog.recentLineLimit)
        #expect(recent.last?.hasSuffix("line \(DiagnosticsLog.recentLineLimit + 24)") == true)
    }

    @Test func sessionFileIsTrimmedPastItsLimit() throws {
        let directory = TemporaryDirectory()
        let log = makeLog(directory)
        log.startSession(header: "Launch")
        for index in 0..<(DiagnosticsLog.sessionLineLimit + 10) {
            log.append(category: "test", message: "line \(index)")
        }
        log.flush()

        let lines = try currentLines(log)
        #expect(lines.count <= DiagnosticsLog.sessionLineLimit)
        #expect(lines.first == "=== Launch")
        #expect(lines.last?.hasSuffix("line \(DiagnosticsLog.sessionLineLimit + 9)") == true)
    }

    @Test func exceptionBecomesAPendingReportUntilDiscarded() throws {
        let directory = TemporaryDirectory()
        let log = makeLog(directory)
        log.startSession(header: "Launch")
        log.append(category: "deleteBin", message: "remove selected: 3 of 5")
        let reporter = CrashReporter(pendingDirectory: directory.file("Pending"), log: log)
        try FileManager.default.createDirectory(at: reporter.pendingDirectory, withIntermediateDirectories: true)

        #expect(reporter.pendingReport() == nil)

        reporter.record(exception: NSException(
            name: .internalInconsistencyException, reason: "Invalid batch updates", userInfo: nil))

        let report = try #require(reporter.pendingReport())
        #expect(report.summary.contains("Reason: Invalid batch updates"))
        #expect(report.summary.contains("NSInternalInconsistencyException"))
        let exceptionFile = try #require(report.attachments.first { $0.fileName.hasPrefix("exception-") })
        let text = String(decoding: exceptionFile.data, as: UTF8.self)
        #expect(text.contains("[deleteBin] remove selected: 3 of 5"))

        reporter.discardPendingReport()
        #expect(!reporter.hasPendingReport)
    }

    @Test func metricKitDeliveryWithoutCrashesSavesNothing() throws {
        let directory = TemporaryDirectory()
        let reporter = CrashReporter(pendingDirectory: directory.file("Pending"), log: makeLog(directory))
        try FileManager.default.createDirectory(at: reporter.pendingDirectory, withIntermediateDirectories: true)

        reporter.record(diagnostics: [(json: Data("{}".utf8), crashes: [], begin: Date(), end: Date())])
        #expect(!reporter.hasPendingReport)

        reporter.record(diagnostics: [(json: Data("{}".utf8), crashes: ["Signal: 5"], begin: Date(), end: Date())])
        let report = try #require(reporter.pendingReport())
        #expect(report.attachments.contains { $0.fileName.hasSuffix(".json") })
        #expect(report.summary.contains("Signal: 5"))
    }
}
