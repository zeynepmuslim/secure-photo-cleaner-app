//
//  DeleteBinGridGeometry.swift
//  Purgio
//
//  Created by ZeynepMüslim on 07.12.2026.
//

import UIKit

/// DeleteBin's grid: its columns, cell side and section insets, and where it splits at a
/// vertical iPhone Duo fold.
struct DeleteBinGridGeometry: Equatable {
    static let spacing: CGFloat = 2

    var columns: Int
    var side: CGFloat
    var leftInset: CGFloat
    var rightInset: CGFloat
    /// Collection view x where the right half starts, when the grid splits at a fold.
    var splitX: CGFloat?
    /// Space added to the gap at `splitX` (0 while the device is fully open).
    var extraGap: CGFloat = 0

    /// The regular grid inside `insets`. With a vertical fold across it (regular width, even
    /// column count), the two halves sit on either side of the fold line instead: the regular
    /// 2pt gap centered on it while fully open, the whole fold region while folded, so no
    /// thumbnail sits on the fold.
    /// - Parameters:
    ///   - width: the grid's content width (from the safe area's left edge).
    ///   - verticalFoldMidX: the splitting fold's center line in the view, when it's vertical.
    ///   - activeFoldWidth: the fold region's width while the device is partly folded.
    ///   - safeLeft: the view's left safe-area inset (grid x 0 in view coordinates).
    static func make(
        columns: Int, width: CGFloat, insets base: (left: CGFloat, right: CGFloat),
        verticalFoldMidX: CGFloat?, activeFoldWidth: CGFloat?, safeLeft: CGFloat, isRegularWidth: Bool
    ) -> DeleteBinGridGeometry {
        let regularSide = floor((width - base.left - base.right - CGFloat(columns - 1) * spacing) / CGFloat(columns))
        let regular = DeleteBinGridGeometry(
            columns: columns, side: regularSide, leftInset: base.left, rightInset: base.right)

        guard columns.isMultiple(of: 2), isRegularWidth, let foldMidX = verticalFoldMidX else { return regular }

        let gap = activeFoldWidth.map { max(spacing, $0) } ?? spacing
        // Grid coordinates: from the safe area's left edge (`sectionInsetReference = .fromSafeArea`)
        let foldCenter = foldMidX - safeLeft
        let halfColumns = CGFloat(columns / 2)
        let halfRoom = min(foldCenter - gap / 2 - base.left, width - base.right - (foldCenter + gap / 2))
        let side = floor((halfRoom - (halfColumns - 1) * spacing) / halfColumns)
        guard side > 0 else { return regular }

        let halfWidth = halfColumns * side + (halfColumns - 1) * spacing
        let leftInset = foldCenter - gap / 2 - halfWidth
        let extraGap = gap - spacing
        // The flow layout sees the regular spacing everywhere; the right inset leaves room
        // for the right half's shift
        let rightInset = width - leftInset - CGFloat(columns) * side - CGFloat(columns - 1) * spacing - extraGap
        return DeleteBinGridGeometry(
            columns: columns, side: side, leftInset: leftInset, rightInset: rightInset,
            splitX: safeLeft + leftInset + halfWidth + spacing / 2, extraGap: extraGap)
    }
}
