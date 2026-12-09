//
//  EyeBlinkCacheTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@Suite("Eye blink cache")
struct EyeBlinkCacheTests {

    /// The file's entry shape, decoded independently of the detector's private type.
    private struct SavedEntry: Decodable {
        let id: String
        let isClosed: Bool
    }

    @Test func resultsSurviveAFreshInstance() async {
        let directory = TemporaryDirectory()
        let detector = EyeBlinkDetector(cacheDirectory: directory.url)
        await detector.cacheResult(for: "closed", isClosed: true)
        await detector.cacheResult(for: "open", isClosed: false)
        await detector.flush()

        let reloaded = EyeBlinkDetector(cacheDirectory: directory.url)
        #expect(await reloaded.getCachedResult(for: "closed") == true)
        #expect(await reloaded.getCachedResult(for: "open") == false)
        #expect(await reloaded.getCachedResult(for: "unknown") == nil)
    }

    @Test func overwritingAnIdKeepsOneEntry() async {
        let directory = TemporaryDirectory()
        let detector = EyeBlinkDetector(cacheDirectory: directory.url)
        await detector.cacheResult(for: "a", isClosed: false)
        await detector.cacheResult(for: "a", isClosed: true)
        #expect(await detector.getCachedResult(for: "a") == true)
    }

    @Test func capsAtFiveThousandAndEvictsTheOldest() async {
        let directory = TemporaryDirectory()
        let detector = EyeBlinkDetector(cacheDirectory: directory.url)
        for index in 0...5_000 {
            await detector.cacheResult(for: "asset-\(index)", isClosed: index.isMultiple(of: 2))
        }
        #expect(await detector.getCachedResult(for: "asset-0") == nil)
        #expect(await detector.getCachedResult(for: "asset-1") == false)
        #expect(await detector.getCachedResult(for: "asset-5000") == true)

        await detector.flush()
        let data = try? Data(contentsOf: directory.file("eyeBlinkCache.json"))
        let saved = data.flatMap { try? JSONDecoder().decode([SavedEntry].self, from: $0) }
        #expect(saved?.count == 5_000)
        #expect(saved?.first?.id == "asset-1")
        #expect(saved?.last?.id == "asset-5000")
    }

    @Test func evictionOrderSurvivesAFreshInstance() async {
        let directory = TemporaryDirectory()
        let detector = EyeBlinkDetector(cacheDirectory: directory.url)
        for index in 0..<5_000 {
            await detector.cacheResult(for: "asset-\(index)", isClosed: false)
        }
        await detector.flush()

        // After a relaunch the next new id still evicts the first one cached, not a random one.
        let reloaded = EyeBlinkDetector(cacheDirectory: directory.url)
        await reloaded.cacheResult(for: "new", isClosed: true)
        #expect(await reloaded.getCachedResult(for: "asset-0") == nil)
        #expect(await reloaded.getCachedResult(for: "asset-1") == false)
        #expect(await reloaded.getCachedResult(for: "asset-4999") == false)
        #expect(await reloaded.getCachedResult(for: "new") == true)
    }

    @Test func legacyDictionaryFileStillLoads() async throws {
        let directory = TemporaryDirectory()
        try JSONEncoder().encode(["closed": true, "open": false])
            .write(to: directory.file("eyeBlinkCache.json"))

        let detector = EyeBlinkDetector(cacheDirectory: directory.url)
        #expect(await detector.getCachedResult(for: "closed") == true)
        #expect(await detector.getCachedResult(for: "open") == false)

        // The next write moves it to the ordered format.
        await detector.flush()
        let data = try Data(contentsOf: directory.file("eyeBlinkCache.json"))
        let saved = try JSONDecoder().decode([SavedEntry].self, from: data)
        #expect(Set(saved.map(\.id)) == ["closed", "open"])
    }

    @Test func corruptFileLoadsEmpty() async throws {
        let directory = TemporaryDirectory()
        try Data("{\"a\": 1".utf8).write(to: directory.file("eyeBlinkCache.json"))
        let detector = EyeBlinkDetector(cacheDirectory: directory.url)
        #expect(await detector.getCachedResult(for: "a") == nil)
    }
}
