//
//  PHAsset+Metadata.swift
//  Purgio
//
//  Created by ZeynepMüslim on 16.03.2026.
//

import Photos

extension PHAsset {
    /// File size in bytes returns 0 if unavailable.
    var fileSize: Int64 {
        resourceMetadata().fileSize
    }

    /// True if asset requires network download (all resources are iCloud-only).
    var isCloudOnly: Bool {
        resourceMetadata().isCloudOnly
    }

    /// Fetches PHAssetResource list once and extracts both fileSize and isCloudOnly.
    /// Call this instead of accessing fileSize and isCloudOnly separately to avoid
    /// two PHAssetResource.assetResources calls per asset.
    func resourceMetadata() -> (fileSize: Int64, isCloudOnly: Bool) {
        let resources = PHAssetResource.assetResources(for: self)

        let size: Int64
        if let resource = resources.first, resource.responds(to: Selector(("fileSize"))) {
            size = resource.value(forKey: "fileSize") as? Int64 ?? 0
        } else {
            size = 0
        }

        let cloudOnly: Bool
        if resources.isEmpty {
            cloudOnly = false
        } else {
            cloudOnly = resources.allSatisfy { resource in
                guard resource.responds(to: Selector(("locallyAvailable"))),
                      let locallyAvailable = resource.value(forKey: "locallyAvailable") as? Bool
                else { return false }
                return !locallyAvailable
            }
        }

        #if DEBUG
        if ScreenshotMode.isActive {
            // Real-phone sizes: 2.1…5.9 MB photos, 38…140 MB videos, stable per asset.
            let seed = Int64(localIdentifier.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % 1000)
            let fake = mediaType == .video ? 38_000_000 + seed * 102_000 : 2_100_000 + seed * 3_800
            return (fileSize: fake, isCloudOnly: false)
        }
        #endif
        return (fileSize: size, isCloudOnly: cloudOnly)
    }
}
