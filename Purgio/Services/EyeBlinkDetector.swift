//
//  EyeBlinkDetector.swift
//  Purgio
//
//  Created by ZeynepMüslim on 11.01.2026.
//

import CoreImage
import Foundation
import Photos
import UIKit

actor EyeBlinkDetector {

    static let shared = EyeBlinkDetector()

    private let context = CIContext(options: [CIContextOption.useSoftwareRenderer: false])
    nonisolated private let storageQueue = DispatchQueue(label: "com.galary.EyeBlinkDetector.storage")
    /// Serial, so the reusable `CIDetector` is only ever used by one thread at a time.
    nonisolated private let detectionQueue = DispatchQueue(
        label: "com.purgio.EyeBlinkDetector.detection", qos: .userInitiated)
    nonisolated private let fileURL: URL

    private static let maxCacheSize = 5000
    private var resultsCache: [String: Bool] = [:]
    private var cacheInsertionOrder: [String] = []

    private var persistTask: Task<Void, Never>?

    /// One cached result. The file is an array of these, oldest first, so eviction order survives a relaunch.
    private struct CacheEntry: Codable {
        let id: String
        let isClosed: Bool
    }

    /// The results file. Results from before the 1024 px full-quality check came from ~120 px
    /// thumbnails; they lived in `legacyFileNames` and are deleted, never read.
    static let fileName = "eyeBlinkCache-v2.json"
    static let legacyFileNames = ["eyeBlinkCache.json"]

    /// `cacheDirectory` is a test seam: production uses `.shared`, whose cache is `Documents/Purgio/eyeBlinkCache-v2.json`.
    init(cacheDirectory: URL = StoragePaths.purgio) {
        fileURL = cacheDirectory.appendingPathComponent(Self.fileName)
        try? FileManager.default.createDirectory(
            at: cacheDirectory,
            withIntermediateDirectories: true)
        for legacyName in Self.legacyFileNames {
            try? FileManager.default.removeItem(at: cacheDirectory.appendingPathComponent(legacyName))
        }

        guard let fileData = try? Data(contentsOf: fileURL),
              let entries = try? JSONDecoder().decode([CacheEntry].self, from: fileData) else { return }
        for entry in entries where resultsCache[entry.id] == nil {
            cacheInsertionOrder.append(entry.id)
            resultsCache[entry.id] = entry.isClosed
        }
    }

    func createReusableDetector() -> CIDetector? {
        let options = [CIDetectorAccuracy: CIDetectorAccuracyHigh]
        return CIDetector(ofType: CIDetectorTypeFace, context: context, options: options)
    }
    
    func hasClosedEyes(asset: PHAsset, using passedDetector: CIDetector? = nil) async -> Bool {

        if let cachedResult = getCachedResult(for: asset.localIdentifier) {
            return cachedResult
        }

        let request = AnalysisRequest()
        return await withTaskGroup(of: Bool?.self) { group in
            group.addTask {
                return await self.performDetection(asset: asset, using: passedDetector, request: request)
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                return nil // nil = timeout
            }

            for await result in group {
                if let result = result {
                    group.cancelAll()
                    return result
                }
                // Timed out: stop PhotoKit's work; its cancelled reply ends the detection task
                request.cancel()
            }
            group.cancelAll()
            return false // timeout — don't cache
        }
    }

    func flushCache() {
        persistTask?.cancel()
        persistToDisk(snapshot: orderedSnapshot())
    }

    /// Remove cache entries for assets that no longer exist in the photo library
    func pruneDeletedAssets() {
        let cachedIds = Array(resultsCache.keys)
        guard !cachedIds.isEmpty else { return }

        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: cachedIds, options: nil)
        var existingIds = Set<String>()
        fetchResult.enumerateObjects { asset, _, _ in
            existingIds.insert(asset.localIdentifier)
        }

        let orphanIds = cachedIds.filter { !existingIds.contains($0) }
        for id in orphanIds {
            resultsCache.removeValue(forKey: id)
        }
        cacheInsertionOrder.removeAll { orphanIds.contains($0) }

        if !orphanIds.isEmpty {
            schedulePersist()
        }
    }

    // MARK: - Detection Logic

    /// The longest side, in pixels, of the image a face check runs on.
    private static let analysisPixelSide: CGFloat = 1024

    /// One PhotoKit request, shared between the detection and its timeout.
    private final class AnalysisRequest: @unchecked Sendable {
        private let lock = NSLock()
        private var requestID: PHImageRequestID?
        private var isCancelled = false

        func set(_ id: PHImageRequestID) {
            lock.lock()
            let cancelNow = isCancelled
            requestID = id
            lock.unlock()
            if cancelNow { ImageCacheService.shared.cancelRequest(id) }
        }

        func cancel() {
            lock.lock()
            isCancelled = true
            let id = requestID
            lock.unlock()
            if let id { ImageCacheService.shared.cancelRequest(id) }
        }
    }

    /// One full-quality image per photo, checked on `detectionQueue`: never on the main thread, never twice.
    private func performDetection(
        asset: PHAsset,
        using passedDetector: CIDetector?,
        request: AnalysisRequest
    ) async -> Bool {
        let detector = passedDetector ?? createReusableDetector()
        let queue = detectionQueue
        let identifier = asset.localIdentifier

        return await withCheckedContinuation { continuation in
            let requestID = ImageCacheService.shared.requestAnalysisImage(
                for: asset,
                maxPixelSide: Self.analysisPixelSide,
                allowNetworkAccess: SettingsStore.shared.allowInternetAccess,
                queue: queue
            ) { image in
                let result: Bool? = autoreleasepool {
                    guard let image, let detector else { return nil }
                    return Self.detectClosedEyes(in: image, using: detector)
                }
                continuation.resume(returning: result ?? false)
                // No image or no face: not cached, so a later scan tries again
                if let result {
                    Task.detached { await self.cacheResult(for: identifier, isClosed: result) }
                }
            }
            request.set(requestID)
        }
    }

    /// The largest face decides, so faces in the background of a selfie don't; closed means both eyes.
    /// nil when there's no face.
    nonisolated private static func detectClosedEyes(in image: UIImage, using detector: CIDetector) -> Bool? {
        guard let cgImage = image.cgImage else { return nil }
        var ciImage = CIImage(cgImage: cgImage)
        // .fast resizing can hand back more pixels than asked for; detection time grows with them
        let longestSide = max(ciImage.extent.width, ciImage.extent.height)
        if longestSide > analysisPixelSide * 1.5 {
            let scale = analysisPixelSide / longestSide
            ciImage = ciImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        }

        let features = detector.features(in: ciImage, options: [
            CIDetectorEyeBlink: true,
            CIDetectorImageOrientation: NSNumber(value: CGImagePropertyOrientation(image.imageOrientation).rawValue)
        ])
        let faces = features.compactMap { $0 as? CIFaceFeature }
        guard let mainFace = faces.max(by: {
            $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height
        }) else { return nil }
        return mainFace.leftEyeClosed && mainFace.rightEyeClosed
    }

    // Internal (not private) so the cache can be tested without Vision.
    func getCachedResult(for id: String) -> Bool? {
        return resultsCache[id]
    }

    func cacheResult(for id: String, isClosed: Bool) {
        if resultsCache[id] == nil {
            cacheInsertionOrder.append(id)
            if resultsCache.count >= Self.maxCacheSize {
                let evictCount = resultsCache.count - Self.maxCacheSize + 1
                let toEvict = Array(cacheInsertionOrder.prefix(evictCount))
                for evictId in toEvict {
                    resultsCache.removeValue(forKey: evictId)
                }
                cacheInsertionOrder.removeFirst(evictCount)
            }
        }
        resultsCache[id] = isClosed
        schedulePersist()
    }

    private func schedulePersist() {
        persistTask?.cancel()
        let snapshot = orderedSnapshot()
        persistTask = Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000) // debounce for 2 seconds
            guard !Task.isCancelled else { return }
            persistToDisk(snapshot: snapshot)
        }
    }

    #if DEBUG
    /// Tests only: writes the cache now instead of after the debounce.
    func flush() {
        persistTask?.cancel()
        persistTask = nil
        let snapshot = orderedSnapshot()
        let url = fileURL
        storageQueue.sync {
            Self.write(snapshot, to: url)
        }
    }
    #endif

    /// The cache as the file stores it: oldest first.
    private func orderedSnapshot() -> [CacheEntry] {
        cacheInsertionOrder.compactMap { id in
            resultsCache[id].map { CacheEntry(id: id, isClosed: $0) }
        }
    }

    nonisolated private static func write(_ snapshot: [CacheEntry], to url: URL) {
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: url, options: [.atomic])
        }
    }

    nonisolated private func persistToDisk(snapshot: [CacheEntry]) {
        let url = fileURL
        storageQueue.async {
            Self.write(snapshot, to: url)
        }
    }
}

// MARK: - Orientation

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
