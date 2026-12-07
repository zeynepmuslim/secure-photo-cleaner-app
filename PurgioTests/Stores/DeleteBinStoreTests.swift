//
//  DeleteBinStoreTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@MainActor
@Suite("Delete bin store", .serialized)
struct DeleteBinStoreTests {

    /// Counts `.deleteBinCountDidChange` posts while `body` runs; the posts must land before `body` returns.
    private func countPosts(_ body: () -> Void) -> Int {
        var posts = 0
        let token = NotificationCenter.default.addObserver(
            forName: .deleteBinCountDidChange, object: nil, queue: nil
        ) { _ in
            #expect(Thread.isMainThread)
            posts += 1
        }
        body()
        NotificationCenter.default.removeObserver(token)
        return posts
    }

    @Test func everyChangePostsTheCountSynchronously() {
        let directory = TemporaryDirectory()
        let store = DeleteBinStore(directory: directory.url)
        let posts = countPosts {
            store.addAssetId("a")
            store.addAssetIds(["b", "c"])
            store.removeAssetId("a")
            store.removeAssetIds(["b"])
            store.saveAssetIds(["x", "y"])
            store.clearAll()
        }
        #expect(posts == 6)
    }

    @Test func noOpsDoNotPost() {
        let directory = TemporaryDirectory()
        let store = DeleteBinStore(directory: directory.url)
        store.addAssetId("a")
        let posts = countPosts {
            store.addAssetId("a")
            store.addAssetIds(["a"])
            store.removeAssetId("missing")
            store.removeAssetIds(["missing"])
        }
        #expect(posts == 0)
    }

    @Test func saveAssetIdsDropsDuplicates() {
        let directory = TemporaryDirectory()
        let store = DeleteBinStore(directory: directory.url)
        store.saveAssetIds(["a", "b", "a", "c"])
        #expect(store.loadAssetIds() == ["a", "b", "c"])
    }

    @Test func writesOnlyAfterTheDebounce() async throws {
        let directory = TemporaryDirectory()
        let file = directory.file("deleteBin.json")
        let store = DeleteBinStore(directory: directory.url)
        store.addAssetId("a")
        #expect(!FileManager.default.fileExists(atPath: file.path))

        try await Task.sleep(nanoseconds: 800_000_000)
        let data = try Data(contentsOf: file)
        #expect(try JSONDecoder().decode([String].self, from: data) == ["a"])
    }
}
