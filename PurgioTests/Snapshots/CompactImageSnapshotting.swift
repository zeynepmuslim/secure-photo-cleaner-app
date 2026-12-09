//
//  CompactImageSnapshotting.swift
//  PurgioTests
//
//  JPEG snapshot references, for the iPhone Duo's screens: many times smaller than PNGs, so a second device's
//  references barely grow the repository, and GitHub still previews them. Adapted from Photolift.
//

import UIKit
import SnapshotTesting

extension Snapshotting where Value == UIImage, Format == UIImage {

    /// Stores JPEGs at `quality`. The fresh render goes through the same JPEG round trip before it's compared with
    /// the library's image diffing, so compression artifacts sit on both sides and don't fail a run.
    static func compactImage(precision: Float, perceptualPrecision: Float, quality: CGFloat = 0.7) -> Snapshotting {
        let encode: (UIImage) -> Data = { $0.jpegData(compressionQuality: quality) ?? Data() }
        let decode: (Data) -> UIImage = { UIImage(data: $0, scale: 1) ?? UIImage() }
        let base = Diffing<UIImage>.image(precision: precision, perceptualPrecision: perceptualPrecision, scale: 1)
        let diffing = Diffing<UIImage>(
            toData: encode,
            fromData: decode,
            diff: { reference, fresh in base.diff(reference, decode(encode(fresh))) }
        )
        return Snapshotting(pathExtension: "jpg", diffing: diffing)
    }
}
