//
//  SimilarUndoStoreTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@MainActor
@Suite("Similar undo store")
struct SimilarUndoStoreTests {

    private func action(_ signature: String, deleted: [String] = [], kept: [String] = [],
                        stored: [String] = [], daysAgo: Int = 0) -> PersistedUndoAction {
        PersistedUndoAction(
            groupSignature: signature,
            deletedIds: deleted,
            keptIds: kept,
            storedIds: stored,
            timestamp: Date().addingTimeInterval(-Double(daysAgo) * 86_400))
    }

    @Test func saveReplacesTheSameSignature() {
        let directory = TemporaryDirectory()
        let store = SimilarUndoStore(directory: directory.url)
        store.saveAction(action("a|b", deleted: ["a"], kept: ["b"]))
        store.saveAction(action("a|b", deleted: ["b"], kept: ["a"]))
        #expect(store.getAction(forGroupSignature: "a|b")?.deletedIds == ["b"])
        #expect(store.getAllInvolvedAssetIds() == ["a", "b"])
    }

    @Test func removeForgetsTheSet() {
        let directory = TemporaryDirectory()
        let store = SimilarUndoStore(directory: directory.url)
        store.saveAction(action("a|b", deleted: ["a"], kept: ["b"]))
        store.saveAction(action("c|d", kept: ["c"], stored: ["d"]))
        store.removeAction(forGroupSignature: "a|b")
        #expect(store.getAction(forGroupSignature: "a|b") == nil)
        #expect(store.getAllInvolvedAssetIds() == ["c", "d"])
    }

    @Test func actionsSurviveAFreshInstance() {
        let directory = TemporaryDirectory()
        let store = SimilarUndoStore(directory: directory.url)
        store.saveAction(action("a|b|c", deleted: ["a", "b"], kept: ["c"]))
        store.flush()

        let reloaded = SimilarUndoStore(directory: directory.url)
        let restored = reloaded.getAction(forGroupSignature: "a|b|c")
        #expect(restored?.deletedIds == ["a", "b"])
        #expect(restored?.keptIds == ["c"])
    }

    @Test func entriesOlderThanThirtyDaysArePrunedAtInit() async throws {
        let directory = TemporaryDirectory()
        let file = directory.file("similarUndo.json")
        let saved = [action("old", kept: ["o"], daysAgo: 31), action("recent", kept: ["r"], daysAgo: 1)]
        try JSONEncoder().encode(saved).write(to: file)

        let store = SimilarUndoStore(directory: directory.url)
        #expect(store.getAction(forGroupSignature: "old") == nil)
        #expect(store.getAction(forGroupSignature: "recent") != nil)

        // The prune is written back after the store's debounce.
        try await Task.sleep(nanoseconds: 800_000_000)
        let onDisk = try JSONDecoder().decode([PersistedUndoAction].self, from: Data(contentsOf: file))
        #expect(onDisk.map(\.groupSignature) == ["recent"])
    }

    @Test func corruptFileLoadsEmpty() throws {
        let directory = TemporaryDirectory()
        try Data("nope".utf8).write(to: directory.file("similarUndo.json"))
        let store = SimilarUndoStore(directory: directory.url)
        #expect(store.getAllInvolvedAssetIds().isEmpty)
    }
}
