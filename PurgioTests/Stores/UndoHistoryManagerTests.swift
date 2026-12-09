//
//  UndoHistoryManagerTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@Suite("Undo history manager")
struct UndoHistoryManagerTests {

    private let august = SessionKey(monthKey: "2025-08", mediaType: "1")
    private let july = SessionKey(monthKey: "2025-07", mediaType: "1")

    @Test func nothingToUndoWithoutASession() {
        let directory = TemporaryDirectory()
        let manager = UndoHistoryManager(directory: directory.url)
        manager.recordAction(.delete, for: "a", at: 0)
        #expect(!manager.canUndo)
        #expect(manager.undoLastAction() == nil)
    }

    @Test func undoIsLastInFirstOut() throws {
        let directory = TemporaryDirectory()
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        manager.recordAction(.delete, for: "a", at: 0, assetSize: 100)
        manager.recordAction(.keep, for: "b", at: 1)
        manager.recordAction(.store, for: "c", at: 2)
        #expect(manager.undoCount == 3)

        let last = try #require(manager.undoLastAction())
        #expect(last.assetLocalIdentifier == "c")
        #expect(last.actionType == .store)
        #expect(manager.getCurrentSessionActions().map(\.assetLocalIdentifier) == ["a", "b"])
    }

    @Test func statisticsCountEachType() {
        let directory = TemporaryDirectory()
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        manager.recordAction(.delete, for: "a", at: 0)
        manager.recordAction(.delete, for: "b", at: 1)
        manager.recordAction(.keep, for: "c", at: 2)
        manager.recordAction(.store, for: "d", at: 3)
        let stats = manager.getStatistics()
        #expect(stats.deleted == 2)
        #expect(stats.kept == 1)
        #expect(stats.stored == 1)
    }

    @Test func updateActionChangesTypeInPlace() throws {
        let directory = TemporaryDirectory()
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        manager.recordAction(.delete, for: "a", at: 0)
        manager.recordAction(.keep, for: "b", at: 1)
        let original = manager.getCurrentSessionActions()

        // Reversed index 1 is the older action, "a".
        let updated = try #require(manager.updateAction(at: 1, newActionType: .store))
        #expect(updated.id == original[0].id)
        #expect(updated.index == 0)
        let actions = manager.getCurrentSessionActions()
        #expect(actions.map(\.assetLocalIdentifier) == ["a", "b"])
        #expect(actions.map(\.actionType) == [.store, .keep])
        #expect(manager.updateAction(at: 5, newActionType: .keep) == nil)
    }

    @Test func changeActionTypeFindsTheAssetAcrossSessions() {
        let directory = TemporaryDirectory()
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: july)
        manager.recordAction(.delete, for: "a", at: 0)
        manager.startSession(with: august)
        manager.recordAction(.delete, for: "b", at: 0)

        manager.changeActionType(assetLocalIdentifier: "a", in: [july, august], to: .keep)
        manager.changeActionType(assetLocalIdentifier: "missing", in: [july, august], to: .keep)

        #expect(manager.getCurrentSessionActions().map(\.actionType) == [.delete])
        manager.startSession(with: july)
        #expect(manager.getCurrentSessionActions().map(\.actionType) == [.keep])
    }

    @Test func removeActionsAndPopAll() {
        let directory = TemporaryDirectory()
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        manager.recordAction(.delete, for: "a", at: 0)
        manager.recordAction(.keep, for: "b", at: 1)
        manager.recordAction(.store, for: "c", at: 2)
        let bId = manager.getCurrentSessionActions()[1].id

        let removed = manager.removeActions(withIDs: [bId])
        #expect(removed.map(\.assetLocalIdentifier) == ["b"])
        #expect(manager.getCurrentSessionActions().map(\.assetLocalIdentifier) == ["a", "c"])

        #expect(manager.popAll().map(\.assetLocalIdentifier) == ["a", "c"])
        #expect(!manager.canUndo)
    }

    @Test func sessionsAreIsolated() {
        let directory = TemporaryDirectory()
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        manager.recordAction(.delete, for: "a", at: 0)
        manager.startSession(with: july)
        #expect(manager.undoCount == 0)
        manager.startSession(with: august)
        #expect(manager.undoCount == 1)
    }

    @Test func historySurvivesAFreshInstance() {
        let directory = TemporaryDirectory()
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        manager.recordAction(.delete, for: "a", at: 0, assetSize: 2_048)
        manager.recordAction(.store, for: "b", at: 1)
        manager.flush()
        #expect(FileManager.default.fileExists(atPath: directory.file("undoHistory.json").path))

        let reloaded = UndoHistoryManager(directory: directory.url)
        reloaded.startSession(with: august)
        let actions = reloaded.getCurrentSessionActions()
        #expect(actions.map(\.assetLocalIdentifier) == ["a", "b"])
        #expect(actions.first?.assetSize == 2_048)
    }

    @Test func loadingKeepsOnlyTheNewestSessions() throws {
        let directory = TemporaryDirectory()
        let limit = UndoHistoryManager.maxSessions
        try writeSessions(days: 0...limit, to: directory)

        let manager = UndoHistoryManager(directory: directory.url)
        // The newest sessions keep their history; the oldest one (day `limit`) is dropped.
        manager.startSession(with: SessionKey(monthKey: "month-0", mediaType: "1"))
        #expect(manager.undoCount == 1)
        manager.startSession(with: SessionKey(monthKey: "month-\(limit - 1)", mediaType: "1"))
        #expect(manager.undoCount == 1)

        manager.flush()
        let saved = try savedSessions(in: directory)
        #expect(saved.count == limit)
        #expect(saved[SessionKey(monthKey: "month-\(limit)", mediaType: "1").undoKeyString] == nil)
    }

    @Test func openingANewSessionDropsTheOldestBeyondTheLimit() throws {
        let directory = TemporaryDirectory()
        let limit = UndoHistoryManager.maxSessions
        try writeSessions(days: 0..<limit, to: directory)

        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        manager.recordAction(.keep, for: "new", at: 0)
        manager.flush()

        let saved = try savedSessions(in: directory)
        #expect(saved.count == limit)
        #expect(saved[august.undoKeyString]?.count == 1)
        #expect(saved[SessionKey(monthKey: "month-\(limit - 1)", mediaType: "1").undoKeyString] == nil)
    }

    @Test func emptySessionsAreDroppedBeforeAnyWithHistory() throws {
        let directory = TemporaryDirectory()
        let limit = UndoHistoryManager.maxSessions
        var sessions = try makeSessions(days: 0..<limit)
        for index in 0..<5 {
            sessions[SessionKey(monthKey: "empty-\(index)", mediaType: "1").undoKeyString] = []
        }
        try JSONEncoder().encode(sessions).write(to: directory.file("undoHistory.json"))

        let manager = UndoHistoryManager(directory: directory.url)
        // Every session with history is kept, the oldest included.
        for day in [0, limit / 2, limit - 1] {
            manager.startSession(with: SessionKey(monthKey: "month-\(day)", mediaType: "1"))
            #expect(manager.undoCount == 1, "month-\(day) lost its history")
        }

        manager.flush()
        let saved = try savedSessions(in: directory)
        #expect(saved.count == limit)
        #expect(saved.values.allSatisfy { !$0.isEmpty })
    }

    @Test func aSessionKeepsOnlyItsNewestActions() throws {
        let directory = TemporaryDirectory()
        let limit = UndoHistoryManager.maxActionsPerSession
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        for index in 0..<(limit + 5) {
            manager.recordAction(.keep, for: "asset-\(index)", at: index)
        }

        let actions = manager.getCurrentSessionActions()
        #expect(actions.count == limit)
        #expect(actions.first?.assetLocalIdentifier == "asset-5")
        #expect(actions.last?.assetLocalIdentifier == "asset-\(limit + 4)")
    }

    @Test func loadingTrimsAnOversizedSession() throws {
        let directory = TemporaryDirectory()
        let limit = UndoHistoryManager.maxActionsPerSession
        let now = Date()
        let actions = (0..<(limit * 3)).map { index in
            UndoAction(
                id: UUID(), actionType: .delete, assetLocalIdentifier: "asset-\(index)", index: index, assetSize: 0,
                timestamp: now.addingTimeInterval(Double(index)), sessionId: UUID())
        }
        try JSONEncoder().encode([august.undoKeyString: actions]).write(to: directory.file("undoHistory.json"))

        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        #expect(manager.undoCount == limit)
        #expect(manager.getCurrentSessionActions().last?.assetLocalIdentifier == "asset-\(limit * 3 - 1)")
    }

    private func makeSessions<S: Sequence>(days: S) throws -> [String: [UndoAction]] where S.Element == Int {
        let now = Date()
        var sessions: [String: [UndoAction]] = [:]
        for day in days {
            let key = SessionKey(monthKey: "month-\(day)", mediaType: "1")
            sessions[key.undoKeyString] = [UndoAction(
                id: UUID(), actionType: .keep, assetLocalIdentifier: "asset-\(day)", index: 0, assetSize: 0,
                timestamp: now.addingTimeInterval(-Double(day) * 86_400), sessionId: UUID())]
        }
        return sessions
    }

    private func writeSessions<S: Sequence>(days: S, to directory: TemporaryDirectory) throws where S.Element == Int {
        try JSONEncoder().encode(makeSessions(days: days)).write(to: directory.file("undoHistory.json"))
    }

    private func savedSessions(in directory: TemporaryDirectory) throws -> [String: [UndoAction]] {
        let data = try Data(contentsOf: directory.file("undoHistory.json"))
        return try JSONDecoder().decode([String: [UndoAction]].self, from: data)
    }

    @Test func corruptFileLoadsEmpty() throws {
        let directory = TemporaryDirectory()
        try Data("[]]".utf8).write(to: directory.file("undoHistory.json"))
        let manager = UndoHistoryManager(directory: directory.url)
        manager.startSession(with: august)
        #expect(manager.undoCount == 0)
    }
}
