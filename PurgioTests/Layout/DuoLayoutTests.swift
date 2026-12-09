//
//  DuoLayoutTests.swift
//  PurgioTests
//
//  The vertical tab rail, its side and edge, the Duo display check, and the edge constraints that follow the rail.
//

import UIKit
import Testing
@testable import Purgio

@MainActor
@Suite("Duo layout")
struct DuoLayoutTests {

    // MARK: - Rail

    @Test func aRailIsTallerThanWide() {
        #expect(DuoLayout.isVerticalRail(tabBarSize: CGSize(width: 84, height: 669)))
        #expect(!DuoLayout.isVerticalRail(tabBarSize: CGSize(width: 402, height: 83)))
        #expect(!DuoLayout.isVerticalRail(tabBarSize: CGSize(width: 80, height: 80)))
        #expect(!DuoLayout.isVerticalRail(tabBarSize: .zero))
    }

    @Test func theRailSitsOnTheRightOfTheFullDisplay() {
        let bounds = CGRect(x: 0, y: 0, width: 951, height: 669)
        let rail = CGRect(x: 867, y: 0, width: 84, height: 669)
        #expect(DuoLayout.railSide(railFrame: rail, in: bounds) == .right)
    }

    @Test func splitViewOnTheLeftHalfPutsTheRailOnTheLeft() {
        let bounds = CGRect(x: 0, y: 0, width: 470, height: 669)
        let rail = CGRect(x: 0, y: 0, width: 84, height: 669)
        #expect(DuoLayout.railSide(railFrame: rail, in: bounds) == .left)
    }

    @Test(arguments: [
        (side: DuoLayout.RailSide.right, direction: UIUserInterfaceLayoutDirection.leftToRight,
         edge: DuoLayout.RailEdge.trailing),
        (side: .left, direction: .leftToRight, edge: .leading),
        (side: .right, direction: .rightToLeft, edge: .leading),
        (side: .left, direction: .rightToLeft, edge: .trailing),
    ])
    func railEdgeFollowsTheLayoutDirection(
        side: DuoLayout.RailSide, direction: UIUserInterfaceLayoutDirection, edge: DuoLayout.RailEdge
    ) {
        #expect(DuoLayout.railEdge(side: side, layoutDirection: direction) == edge)
    }

    @Test func noTabBarControllerMeansNoRail() {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        #expect(!DuoLayout.isVerticalRail(nil))
        #expect(DuoLayout.railSide(nil, in: view) == nil)
        #expect(DuoLayout.railEdge(nil, in: view) == nil)
    }

    // MARK: - Duo display

    @Test func theDuoIsReadFromTraitsAndSafeArea() {
        let camera = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 84)
        // Inner display
        #expect(DuoLayout.isDuoDisplay(horizontalSizeClass: .regular, safeAreaInsets: .zero))
        // Cover display: compact width with the camera strip
        #expect(DuoLayout.isDuoDisplay(horizontalSizeClass: .compact, safeAreaInsets: camera))
        #expect(DuoLayout.isDuoDisplay(
            horizontalSizeClass: .compact, safeAreaInsets: UIEdgeInsets(top: 0, left: 84, bottom: 0, right: 0)))
        // An iPhone: compact, only top and bottom insets
        #expect(!DuoLayout.isDuoDisplay(
            horizontalSizeClass: .compact, safeAreaInsets: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0)))
        #expect(!DuoLayout.isDuoDisplay(horizontalSizeClass: .unspecified, safeAreaInsets: camera))
        #expect(!DuoLayout.isDuoDisplay(nil))
    }
}

@MainActor
@Suite("Duo edge constraints")
struct DuoEdgeConstraintsTests {

    private let container = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
    private let item: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private func makeEdges(cornerClearance: CGFloat? = nil, bottom: CGFloat? = 24) -> DuoEdgeConstraints {
        container.addSubview(item)
        let edges = DuoEdgeConstraints(
            item: item, in: container,
            standardLeading: GeneralConstants.EdgePadding.content,
            standardTrailing: GeneralConstants.EdgePadding.content,
            railTrailingFarLeading: cornerClearance, standardBottom: bottom)
        NSLayoutConstraint.activate(edges.initialConstraints + [
            item.topAnchor.constraint(equalTo: container.topAnchor),
        ])
        return edges
    }

    /// Leading and trailing distances from the container's edges, and the bottom gap.
    private func insets() -> (leading: CGFloat, trailing: CGFloat, bottom: CGFloat) {
        container.setNeedsLayout()
        container.layoutIfNeeded()
        return (item.frame.minX, container.bounds.width - item.frame.maxX, container.bounds.height - item.frame.maxY)
    }

    @Test func standardPaddingWithoutARail() {
        let edges = makeEdges()
        edges.update(railEdge: nil)
        let result = insets()
        #expect(result.leading == 20)
        #expect(result.trailing == 20)
        #expect(result.bottom == 24)
    }

    @Test func aTrailingRailTakesHomesRailPadding() {
        let edges = makeEdges()
        edges.update(railEdge: .trailing)
        let result = insets()
        #expect(result.leading == 20)
        #expect(result.trailing == DuoLayout.RailPadding.nextToRail)
        #expect(result.bottom == DuoLayout.RailPadding.bottom)
    }

    @Test func cornerClearanceOnlyWhileTheRailIsTrailing() {
        let edges = makeEdges(cornerClearance: DuoLayout.RailPadding.cornerClearance)
        edges.update(railEdge: .trailing)
        #expect(insets().leading == DuoLayout.RailPadding.cornerClearance)
        edges.update(railEdge: .leading)
        let leading = insets()
        #expect(leading.leading == DuoLayout.RailPadding.nextToRail)
        #expect(leading.trailing == 20)
        edges.update(railEdge: nil)
        #expect(insets().leading == 20)
        #expect(insets().bottom == 24)
    }

    @Test func disablingHandsTheEdgesOver() {
        let edges = makeEdges()
        edges.update(railEdge: .trailing)
        edges.isEnabled = false
        #expect(container.constraints.filter { $0.isActive && ($0.firstItem === item || $0.secondItem === item) }
            .allSatisfy { $0.firstAttribute == .top })
        edges.isEnabled = true
        let result = insets()
        #expect(result.trailing == DuoLayout.RailPadding.nextToRail)
        #expect(result.bottom == DuoLayout.RailPadding.bottom)
    }
}
