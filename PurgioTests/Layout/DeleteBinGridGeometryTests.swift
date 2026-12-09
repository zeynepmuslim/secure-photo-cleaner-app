//
//  DeleteBinGridGeometryTests.swift
//  PurgioTests
//
//  DeleteBin's grid splits at a vertical fold with its gap centered on the fold line, and the flow
//  layout shifts the right half by the extra gap.
//

import UIKit
import Testing
@testable import Purgio

@Suite("Delete Bin grid geometry")
struct DeleteBinGridGeometryTests {

    /// The inner display held sideways: 951pt wide, the fold band centered at 475.5.
    private let width: CGFloat = 951
    private let foldMidX: CGFloat = 475.5
    private let insets: (left: CGFloat, right: CGFloat) = (2, 2)

    private func geometry(
        columns: Int = 6, foldMidX: CGFloat? = 475.5, activeFoldWidth: CGFloat? = nil, isRegular: Bool = true
    ) -> DeleteBinGridGeometry {
        DeleteBinGridGeometry.make(
            columns: columns, width: width, insets: insets, verticalFoldMidX: foldMidX,
            activeFoldWidth: activeFoldWidth, safeLeft: 0, isRegularWidth: isRegular)
    }

    /// Gap edges at the fold in view coordinates: the end of the left half and the start of the right.
    private func gapEdges(_ grid: DeleteBinGridGeometry) -> (leftEnd: CGFloat, rightStart: CGFloat) {
        let half = CGFloat(grid.columns / 2)
        let leftEnd = grid.leftInset + half * grid.side + (half - 1) * DeleteBinGridGeometry.spacing
        return (leftEnd, leftEnd + DeleteBinGridGeometry.spacing + grid.extraGap)
    }

    @Test func noFoldIsTheRegularGrid() {
        let grid = geometry(foldMidX: nil)
        #expect(grid.splitX == nil)
        #expect(grid.extraGap == 0)
        #expect(grid.leftInset == 2)
        #expect(grid.rightInset == 2)
        #expect(grid.side == floor((951 - 4 - 5 * 2) / 6))
    }

    @Test func oddColumnsAndCompactWidthDontSplit() {
        #expect(geometry(columns: 3).splitX == nil)
        #expect(geometry(isRegular: false).splitX == nil)
    }

    @Test(arguments: [4, 6])
    func fullyOpenCentersTheRegularGapOnTheFold(columns: Int) {
        let grid = geometry(columns: columns)
        #expect(grid.extraGap == 0)
        let edges = gapEdges(grid)
        #expect(edges.rightStart - edges.leftEnd == DeleteBinGridGeometry.spacing)
        #expect((edges.leftEnd + edges.rightStart) / 2 == foldMidX)
    }

    @Test(arguments: [4, 6])
    func partlyFoldedClearsTheWholeFoldRegion(columns: Int) {
        let grid = geometry(columns: columns, activeFoldWidth: 25)
        #expect(grid.extraGap == 23)
        let edges = gapEdges(grid)
        #expect(edges.leftEnd == foldMidX - 12.5)
        #expect(edges.rightStart == foldMidX + 12.5)
        #expect(grid.splitX == edges.leftEnd + DeleteBinGridGeometry.spacing / 2)
        // The right half fits: its last cell ends inside the right inset
        let rightEnd = edges.rightStart + CGFloat(columns / 2) * grid.side + CGFloat(columns / 2 - 1) * 2
        #expect(rightEnd <= width - insets.right)
    }

    @Test func theSafeAreaShiftsOnlyTheSplitX() {
        let grid = DeleteBinGridGeometry.make(
            columns: 6, width: 867, insets: insets, verticalFoldMidX: 475.5, activeFoldWidth: nil,
            safeLeft: 84, isRegularWidth: true)
        let edges = gapEdges(grid)
        // Grid coordinates start at the safe area: the fold sits at 475.5 − 84
        #expect((edges.leftEnd + edges.rightStart) / 2 == 475.5 - 84)
        #expect(grid.splitX == 84 + edges.leftEnd + 1)
    }
}

@MainActor
@Suite("Fold split flow layout")
struct FoldSplitFlowLayoutTests {

    private final class DataSource: NSObject, UICollectionViewDataSource {
        func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { 12 }
        func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath)
            -> UICollectionViewCell {
            collectionView.dequeueReusableCell(withReuseIdentifier: "cell", for: indexPath)
        }
    }

    @Test func cellsFromTheSplitShiftByTheExtraGap() throws {
        let layout = FoldSplitFlowLayout()
        layout.minimumInteritemSpacing = 2
        layout.minimumLineSpacing = 2
        layout.itemSize = CGSize(width: 100, height: 100)
        layout.sectionInset = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 23)
        // Four columns in 429pt: 4 × 100 + 3 × 2 + 23
        let collectionView = UICollectionView(
            frame: CGRect(x: 0, y: 0, width: 429, height: 400), collectionViewLayout: layout)
        collectionView.register(UICollectionViewCell.self, forCellWithReuseIdentifier: "cell")
        let dataSource = DataSource()
        collectionView.dataSource = dataSource
        layout.splitX = 203
        layout.extraGap = 23
        collectionView.layoutIfNeeded()

        let xs = (0..<4).compactMap { layout.layoutAttributesForItem(at: IndexPath(item: $0, section: 0))?.frame.minX }
        #expect(xs == [0, 102, 227, 329])
        let inRect = try #require(layout.layoutAttributesForElements(in: CGRect(x: 0, y: 0, width: 429, height: 100)))
        #expect(Set(inRect.map(\.frame.minX)) == [0, 102, 227, 329])
    }

    @Test func noSplitLeavesTheFlowLayoutAlone() {
        let layout = FoldSplitFlowLayout()
        layout.minimumInteritemSpacing = 2
        layout.itemSize = CGSize(width: 100, height: 100)
        let collectionView = UICollectionView(
            frame: CGRect(x: 0, y: 0, width: 406, height: 400), collectionViewLayout: layout)
        collectionView.register(UICollectionViewCell.self, forCellWithReuseIdentifier: "cell")
        let dataSource = DataSource()
        collectionView.dataSource = dataSource
        collectionView.layoutIfNeeded()
        #expect(layout.layoutAttributesForItem(at: IndexPath(item: 2, section: 0))?.frame.minX == 204)
    }
}
