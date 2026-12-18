//
//  PhotoSimilarityService.swift
//  Purgio
//
//  Created by ZeynepMüslim on 11.01.2026.
//

import Foundation
import Photos
import Vision
import UIKit

class PhotoSimilarityService {
    
    static let shared = PhotoSimilarityService()
    private init() {}
    
    private let timeIntervalThreshold: TimeInterval = 120 // 2 minutes window for grouping
    /// Revision 1 feature prints (iOS 15/16) are unnormalized; their distances run up to ~40.
    private let revision1DistanceThreshold: Float = 10.0
    /// Revision 2 feature prints (iOS 17+) are normalized; their distances fall in about 0…2, so the
    /// revision 1 threshold let every pair through and grouped unrelated photos.
    private let revision2DistanceThreshold: Float = 0.45
    /// Two photos taken this far apart (meters) are never one scene, whatever their timestamps say
    /// (photos imported together can share one creation date).
    private let maximumLocationDistance: CLLocationDistance = 1000
    /// The longest side, in pixels, of the image each feature print is made from.
    private let analysisPixelSide: CGFloat = 256
    
    /// Groups the assets (every photo in the library when nil) into sets of similar photos.
    /// `progress` is called on main as photos are checked (at most every 0.1 s, and once at the
    /// end): how many are checked, out of how many, and how many sit in a set so far.
    /// `isCancelled` is asked between batches; once it says yes the scan stops and `completion`
    /// never runs.
    func findSimilarPhotos(
        assets: [PHAsset]? = nil,
        progress: ((_ checked: Int, _ total: Int, _ found: Int) -> Void)? = nil,
        isCancelled: (() -> Bool)? = nil,
        completion: @escaping ([SimilarAssetGroup]) -> Void
    ) {
        #if DEBUG
//        print("SIMILAR PHOTOS DETECTION STARTED")
        #endif

        DispatchQueue.global(qos: .userInitiated).async {
//            let scanStart = CFAbsoluteTimeGetCurrent()
            var assetsToProcess: [PHAsset] = []

            if let inputAssets = assets {
                assetsToProcess = inputAssets.sorted {
                    ($0.creationDate ?? Date.distantPast) < ($1.creationDate ?? Date.distantPast)
                }
            } else {
                let fetchOptions = PHFetchOptions()
                fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
                fetchOptions.predicate = NSPredicate(format: "mediaType = %d", PHAssetMediaType.image.rawValue)

                let allAssets = PHAsset.fetchAssets(with: .image, options: fetchOptions)
                allAssets.enumerateObjects { asset, _, _ in
                    assetsToProcess.append(asset)
                }
            }

            let tracker = ScanProgressTracker(total: assetsToProcess.count, handler: progress)

            guard !assetsToProcess.isEmpty else {
                DispatchQueue.main.async {
                    tracker.finish()
                    completion([])
                }
                return
            }

            let clusters = self.clusterAssetsByDate(assets: assetsToProcess)

            // A photo with no neighbor in time has nothing to compare with: it's checked already
            let loneCount = clusters.reduce(0) { $0 + ($1.count < 2 ? $1.count : 0) }
            tracker.add(checked: loneCount)

            var similarGroups: [SimilarAssetGroup] = []

            for cluster in clusters where cluster.count >= 2 {
                if isCancelled?() == true { return }
                let groups = self.processClusterInBatches(
                    cluster, tracker: tracker, isCancelled: isCancelled)
                if isCancelled?() == true { return }
                similarGroups.append(contentsOf: groups)
                tracker.add(found: groups.reduce(0) { $0 + $1.assets.count })
            }

            #if DEBUG
//            print("[PhotoSimilarity] total scan took \(Int((CFAbsoluteTimeGetCurrent() - scanStart) * 1000))ms for \(assetsToProcess.count) assets → \(similarGroups.count) groups")
            #endif

            DispatchQueue.main.async {
                guard isCancelled?() != true else { return }
                tracker.finish()
                completion(similarGroups)
            }
        }
    }

    // MARK: - Step 1: Clustering
    
    /// Groups assets that are close in time
    private func clusterAssetsByDate(assets: [PHAsset]) -> [[PHAsset]] {
        var clusters: [[PHAsset]] = []
        var currentCluster: [PHAsset] = []
        
        for asset in assets {
            guard let currentDate = asset.creationDate else { continue }
            
            if let lastAsset = currentCluster.last,
               let lastDate = lastAsset.creationDate {
                
                if currentDate.timeIntervalSince(lastDate) <= timeIntervalThreshold {
                    currentCluster.append(asset)
                } else {
                    clusters.append(currentCluster) // gap to large new cluster
                    currentCluster = [asset]
                }
            } else {
                currentCluster.append(asset)
            }
        }
        
        if !currentCluster.isEmpty {
            clusters.append(currentCluster)
        }
        
        return clusters
    }
    
    // MARK: - Step 2: Vision Processing
    private func processClusterInBatches(
        _ assets: [PHAsset], tracker: ScanProgressTracker, isCancelled: (() -> Bool)?
    ) -> [SimilarAssetGroup] {
        let batchSize = 5

        var observations: [String: VNFeaturePrintObservation] = [:]
        let observationsQueue = DispatchQueue(label: "com.purgio.observations", attributes: .concurrent)

        // One full-quality image per photo, never the degraded preview PhotoKit sends first
        // (about 120 px), which the feature prints used to be made from.
        let analysisQueue = DispatchQueue.global(qos: .userInitiated)
        let allowNetworkAccess = SettingsStore.shared.allowInternetAccess

        #if DEBUG
//        print("PhotoSimilarity: Processing \(assets.count) assets in batches of \(batchSize), target size: \(analysisPixelSide)")
        #endif

        for batchStart in stride(from: 0, to: assets.count, by: batchSize) {
            if isCancelled?() == true { return [] }
            let batchEnd = min(batchStart + batchSize, assets.count)
            let batch = Array(assets[batchStart..<batchEnd])
            // Its own group, so a late reply from a timed-out batch can't release the next one early
            let group = DispatchGroup()

            autoreleasepool {
                for asset in batch {
                    group.enter()
                    let assetId = asset.localIdentifier

                    ImageCacheService.shared.requestAnalysisImage(
                        for: asset,
                        maxPixelSide: analysisPixelSide,
                        allowNetworkAccess: allowNetworkAccess,
                        fallsBackToLocalThumbnail: true,
                        queue: analysisQueue
                    ) { image in
                        defer {
                            tracker.add(checked: 1)
                            group.leave()
                        }
                        guard let cgImage = image?.cgImage else { return }

                        autoreleasepool {
                            let request = VNGenerateImageFeaturePrintRequest()
                            // Pinned, so the threshold matches the revision on every OS
                            if #available(iOS 17.0, *) {
                                request.revision = VNGenerateImageFeaturePrintRequestRevision2
                            } else {
                                request.revision = VNGenerateImageFeaturePrintRequestRevision1
                            }
                            #if targetEnvironment(simulator)
                            request.usesCPUOnly = true
                            #endif

                            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                            do {
                                try handler.perform([request])
                                if let observation = request.results?.first as? VNFeaturePrintObservation {
                                    observationsQueue.async(flags: .barrier) {
                                        observations[assetId] = observation
                                    }
                                }
                            } catch {
                                #if DEBUG
                                print("[PhotoSimilarity] Vision failed: \(error)")
                                #endif
                            }
                        }
                    }
                }

                let waitResult = group.wait(timeout: .now() + 30)
                if waitResult == .timedOut {
                    print("[PhotoSimilarity] Warning: Batch timed out, continuing with available results")
                }
            }
        }
        
        // batches processed -> compare observations
        var observationsCopy: [String: VNFeaturePrintObservation] = [:]
        observationsQueue.sync {
            observationsCopy = observations
        }
        
        let groups = findSimilarGroupsFromObservations(assets: assets, observations: observationsCopy)
        
        let obsCount = observationsCopy.count
        observationsCopy.removeAll()
        observations.removeAll()
        #if DEBUG
//        print("PhotoSimilarity: Released \(obsCount) observations, found \(groups.count) similar groups")
        #endif
        
        return groups
    }
    
    // MARK: - Step 3: Comparison
    private func findSimilarGroupsFromObservations(assets: [PHAsset], observations: [String: VNFeaturePrintObservation]) -> [SimilarAssetGroup] {
        var visited = Set<String>()
        var groups: [SimilarAssetGroup] = []
        
        for i in 0..<assets.count {
            let assetA = assets[i]
            if visited.contains(assetA.localIdentifier) { continue }
            
            guard observations[assetA.localIdentifier] != nil else { continue }
            
            var currentGroupAssets: [PHAsset] = [assetA]
            visited.insert(assetA.localIdentifier)
            
            for j in (i+1)..<assets.count {
                let assetB = assets[j]
                if visited.contains(assetB.localIdentifier) { continue }
                
                guard let obsB = observations[assetB.localIdentifier] else { continue }
                
                do {
                    var isSimilarToAll = true
                    for existingAsset in currentGroupAssets {
                        guard let existingObs = observations[existingAsset.localIdentifier],
                              existingObs.requestRevision == obsB.requestRevision,
                              !areFarApart(existingAsset, assetB) else {
                            isSimilarToAll = false
                            break
                        }
                        var distance: Float = 0
                        try existingObs.computeDistance(&distance, to: obsB)
                        if distance >= distanceThreshold(forRevision: obsB.requestRevision) {
                            isSimilarToAll = false
                            break
                        }
                    }

                    if isSimilarToAll {
                        currentGroupAssets.append(assetB)
                        visited.insert(assetB.localIdentifier)
                    }
                } catch {
                    print("Distance computation failed: \(error)")
                }
            }
            
            if currentGroupAssets.count > 1 {
                let best = currentGroupAssets.first(where: { $0.isFavorite }) ?? currentGroupAssets.first
                
                groups.append(SimilarAssetGroup(assets: currentGroupAssets, bestAsset: best))
            }
        }
        
        return groups
    }

    private func distanceThreshold(forRevision revision: Int) -> Float {
        if #available(iOS 17.0, *), revision == VNGenerateImageFeaturePrintRequestRevision2 {
            return revision2DistanceThreshold
        }
        return revision1DistanceThreshold
    }

    /// True only when both photos have a location and they are too far apart to be one scene.
    private func areFarApart(_ a: PHAsset, _ b: PHAsset) -> Bool {
        guard let locationA = a.location, let locationB = b.location else { return false }
        return locationA.distance(from: locationB) > maximumLocationDistance
    }
}

// MARK: - Scan progress

/// Counts what a scan has checked and found, and hands it to the caller on main, at most every
/// `minimumGap` seconds (a meter update per photo kept the loading screen busy).
private final class ScanProgressTracker {
    private let total: Int
    private let handler: ((_ checked: Int, _ total: Int, _ found: Int) -> Void)?
    private let minimumGap: TimeInterval = 0.1
    private let lock = NSLock()
    private var checked = 0
    private var found = 0
    private var lastSent: TimeInterval = 0

    init(total: Int, handler: ((_ checked: Int, _ total: Int, _ found: Int) -> Void)?) {
        self.total = total
        self.handler = handler
    }

    func add(checked newlyChecked: Int = 0, found newlyFound: Int = 0) {
        guard let handler else { return }
        lock.lock()
        checked = min(total, checked + newlyChecked)
        found += newlyFound
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastSent >= minimumGap else {
            lock.unlock()
            return
        }
        lastSent = now
        let snapshot = (checked, total, found)
        lock.unlock()
        DispatchQueue.main.async { handler(snapshot.0, snapshot.1, snapshot.2) }
    }

    /// The last report: everything checked. Called on main.
    func finish() {
        guard let handler else { return }
        lock.lock()
        let found = self.found
        lock.unlock()
        handler(total, total, found)
    }
}
