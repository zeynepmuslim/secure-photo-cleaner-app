//
//  FoldRegion.swift
//  Purgio
//
//  Created by ZeynepMüslim on 06.10.2026.
//

import UIKit

/// The iPhone Duo fold (the "division" reserved region) as a layout hint.
/// Read it on each layout pass; use it to move controls clear of the fold,
/// never to enable or disable functionality.
enum FoldRegion {

    enum Pose {
        /// No active fold: closed, fully open, or a device without one.
        case flat
        /// Vertical fold band, halves side by side.
        case book
        /// Horizontal fold band, a raised half above a flat base.
        case table
    }

    /// A reserved region as the fold math sees it: its frame in the view and whether it's active.
    struct Candidate: Equatable {
        var frame: CGRect
        var isActive: Bool
    }

    /// Frame of the active fold in `view`'s coordinate space (margins included),
    /// or nil when there is none or it doesn't cross the view.
    static func activeFold(in view: UIView) -> CGRect? {
        fold(in: view, includeInactive: false)
    }

    /// With `includeInactive`, the fold is also returned while the device is fully open.
    /// Use that for high-level choices such as where columns split, so the layout
    /// doesn't jump when the device folds.
    static func fold(in view: UIView, includeInactive: Bool) -> CGRect? {
        guard #available(iOS 27.1, *) else { return nil }
        let options: UIView.ReservedRegion.QueryOptions = includeInactive ? [.includeInactive] : []
        let candidates = view.reservedRegions(kind: .division, options: options)
            .map { Candidate(frame: $0.frame, isActive: $0.isActive) }
        return fold(from: candidates, bounds: view.bounds, includeInactive: includeInactive)
    }

    /// The fold among `candidates` (the first active one, or the first one with `includeInactive`),
    /// or nil when it doesn't cross `bounds`.
    static func fold(from candidates: [Candidate], bounds: CGRect, includeInactive: Bool) -> CGRect? {
        guard let candidate = candidates.first(where: { includeInactive || $0.isActive }),
              candidate.frame.intersects(bounds) else { return nil }
        return candidate.frame
    }

    /// `activeFold(in:)` over reserved regions already read.
    static func activeFold(from candidates: [Candidate], bounds: CGRect) -> CGRect? {
        fold(from: candidates, bounds: bounds, includeInactive: false)
    }

    /// The fold (inactive included) only when it divides `view` into two usable panes:
    /// its center line is inside the view with at least a third of the view on each side.
    /// In Split View the app ends at the fold and its margin only overlaps the window
    /// edge; that's no reason to split the content into columns.
    static func splittingFold(in view: UIView) -> CGRect? {
        splittingFold(fold: fold(in: view, includeInactive: true), bounds: view.bounds)
    }

    /// `splittingFold(in:)` over reserved regions already read.
    static func splittingFold(from candidates: [Candidate], bounds: CGRect) -> CGRect? {
        splittingFold(fold: fold(from: candidates, bounds: bounds, includeInactive: true), bounds: bounds)
    }

    /// The one-third rule: `fold` when its center line leaves at least a third of `bounds` on each side.
    static func splittingFold(fold: CGRect?, bounds: CGRect) -> CGRect? {
        guard let fold = fold else { return nil }
        let isVertical = fold.height > fold.width
        let center = isVertical ? fold.midX : fold.midY
        let length = isVertical ? bounds.width : bounds.height
        let minimumPane = length / 3
        guard center >= minimumPane, center <= length - minimumPane else { return nil }
        return fold
    }

    static func pose(for fold: CGRect?) -> Pose {
        guard let fold = fold, !fold.isEmpty else { return .flat }
        return fold.height > fold.width ? .book : .table
    }
}
