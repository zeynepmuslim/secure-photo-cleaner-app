//
//  IdSetStoreTests.swift
//  PurgioTests
//
//  The three asset-id stores (Delete Bin, Kept, Will Be Stored) share one shape; every case runs against each.
//

import Foundation
import Testing
@testable import Purgio

/// The API the three asset-id stores share, so one suite covers them all.
protocol IdSetStore: AnyObject {
    var count: Int { get }
    func loadAssetIds() -> [String]
    func hasAssetId(_ id: String) -> Bool
    func addAssetId(_ id: String)
    func addAssetIds(_ ids: [String])
    func removeAssetId(_ id: String)
    func removeAssetIds(_ ids: [String])
    func clearAll()
    func flush()
}

extension DeleteBinStore: IdSetStore {}
extension KeptAssetsStore: IdSetStore {}
extension WillBeStoredStore: IdSetStore {}

enum IdStoreKind: CaseIterable, CustomTestStringConvertible {
    case deleteBin, kept, willBeStored

    var fileName: String {
        switch self {
        case .deleteBin: return "deleteBin.json"
        case .kept: return "keptAssets.json"
        case .willBeStored: return "willBeStored.json"
        }
    }

    var testDescription: String {
        switch self {
        case .deleteBin: return "DeleteBinStore"
        case .kept: return "KeptAssetsStore"
        case .willBeStored: return "WillBeStoredStore"
        }
    }

    func make(in directory: URL) -> IdSetStore {
        switch self {
        case .deleteBin: return DeleteBinStore(directory: directory)
        case .kept: return KeptAssetsStore(directory: directory)
        case .willBeStored: return WillBeStoredStore(directory: directory)
        }
    }
}

@MainActor
@Suite("Asset id stores")
struct IdSetStoreTests {

    @Test(arguments: IdStoreKind.allCases)
    func startsEmptyWithoutAFile(kind: IdStoreKind) {
        let directory = TemporaryDirectory()
        let store = kind.make(in: directory.url)
        #expect(store.count == 0)
        #expect(store.loadAssetIds().isEmpty)
    }

    @Test(arguments: IdStoreKind.allCases)
    func addKeepsOrderAndIgnoresDuplicates(kind: IdStoreKind) {
        let directory = TemporaryDirectory()
        let store = kind.make(in: directory.url)
        store.addAssetId("a")
        store.addAssetId("b")
        store.addAssetId("a")
        store.addAssetIds(["c", "b", "d", "d"])
        #expect(store.loadAssetIds() == ["a", "b", "c", "d"])
        #expect(store.count == 4)
        #expect(store.hasAssetId("c"))
        #expect(!store.hasAssetId("z"))
    }

    @Test(arguments: IdStoreKind.allCases)
    func removeTakesOutOnlyTheGivenIds(kind: IdStoreKind) {
        let directory = TemporaryDirectory()
        let store = kind.make(in: directory.url)
        store.addAssetIds(["a", "b", "c", "d"])
        store.removeAssetId("b")
        store.removeAssetId("missing")
        store.removeAssetIds(["d", "missing"])
        #expect(store.loadAssetIds() == ["a", "c"])
        #expect(!store.hasAssetId("b"))
    }

    @Test(arguments: IdStoreKind.allCases)
    func clearAllEmptiesTheStore(kind: IdStoreKind) {
        let directory = TemporaryDirectory()
        let store = kind.make(in: directory.url)
        store.addAssetIds(["a", "b"])
        store.clearAll()
        #expect(store.count == 0)
        #expect(!store.hasAssetId("a"))
    }

    @Test(arguments: IdStoreKind.allCases)
    func idsSurviveAFreshInstance(kind: IdStoreKind) {
        let directory = TemporaryDirectory()
        let store = kind.make(in: directory.url)
        store.addAssetIds(["a", "b", "c"])
        store.removeAssetId("b")
        store.flush()

        let reloaded = kind.make(in: directory.url)
        #expect(reloaded.loadAssetIds() == ["a", "c"])
        #expect(reloaded.hasAssetId("c"))
    }

    @Test(arguments: IdStoreKind.allCases)
    func clearAllSurvivesAFreshInstance(kind: IdStoreKind) {
        let directory = TemporaryDirectory()
        let store = kind.make(in: directory.url)
        store.addAssetIds(["a", "b"])
        store.clearAll()
        store.flush()
        #expect(kind.make(in: directory.url).count == 0)
    }

    @Test(arguments: IdStoreKind.allCases)
    func corruptFileLoadsEmpty(kind: IdStoreKind) throws {
        let directory = TemporaryDirectory()
        try Data("{not json".utf8).write(to: directory.file(kind.fileName))
        let store = kind.make(in: directory.url)
        #expect(store.count == 0)
        store.addAssetId("a")
        #expect(store.loadAssetIds() == ["a"])
    }

    @Test(arguments: IdStoreKind.allCases)
    func writesItsOwnFileName(kind: IdStoreKind) {
        let directory = TemporaryDirectory()
        let store = kind.make(in: directory.url)
        store.addAssetId("a")
        store.flush()
        #expect(FileManager.default.fileExists(atPath: directory.file(kind.fileName).path))
    }
}
