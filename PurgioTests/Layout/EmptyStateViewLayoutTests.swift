//
//  EmptyStateViewLayoutTests.swift
//  PurgioTests
//
//  EmptyStateView's layout mode for each fold, and its short column.
//

import UIKit
import Testing
@testable import Purgio

@Suite("Empty state layout mode")
struct EmptyStateViewModeTests {

    private let vertical = CGRect(x: 463, y: 0, width: 25, height: 669)
    private let horizontal = CGRect(x: 0, y: 463, width: 669, height: 25)

    @Test func noSplittingFoldIsOneColumn() {
        for sizeClass in [UIUserInterfaceSizeClass.compact, .regular, .unspecified] {
            #expect(EmptyStateView.mode(splittingFold: nil, isFolded: false, horizontalSizeClass: sizeClass) == .column)
            #expect(EmptyStateView.mode(splittingFold: nil, isFolded: true, horizontalSizeClass: sizeClass) == .column)
        }
    }

    @Test func aVerticalFoldIsSidewaysOrBook() {
        #expect(EmptyStateView.mode(splittingFold: vertical, isFolded: false, horizontalSizeClass: .regular)
            == .openSideways)
        #expect(EmptyStateView.mode(splittingFold: vertical, isFolded: true, horizontalSizeClass: .regular) == .book)
    }

    @Test func aHorizontalFoldIsUprightOrTableOnTheInnerDisplay() {
        #expect(EmptyStateView.mode(splittingFold: horizontal, isFolded: false, horizontalSizeClass: .regular)
            == .openUpright)
        #expect(EmptyStateView.mode(splittingFold: horizontal, isFolded: true, horizontalSizeClass: .regular) == .table)
    }

    @Test func aHorizontalFoldInCompactWidthStaysOneColumn() {
        #expect(EmptyStateView.mode(splittingFold: horizontal, isFolded: false, horizontalSizeClass: .compact)
            == .column)
        #expect(EmptyStateView.mode(splittingFold: horizontal, isFolded: true, horizontalSizeClass: .compact)
            == .column)
    }

    @Test func foldAxesMatchTheModes() {
        #expect(EmptyStateView.LayoutMode.column.foldAxis == nil)
        #expect(EmptyStateView.LayoutMode.openSideways.foldAxis == .vertical)
        #expect(EmptyStateView.LayoutMode.book.foldAxis == .vertical)
        #expect(EmptyStateView.LayoutMode.openUpright.foldAxis == .horizontal)
        #expect(EmptyStateView.LayoutMode.table.foldAxis == .horizontal)
    }
}

@MainActor
@Suite("Empty state short column")
struct EmptyStateShortColumnTests {

    /// A board state with a stamp hero and a primary action, laid out in a host of `height`.
    private func stampSize(inHeight height: CGFloat) -> CGSize? {
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 375, height: height))
        let emptyState = EmptyStateView()
        emptyState.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(emptyState)
        NSLayoutConstraint.activate([
            emptyState.leadingAnchor.constraint(equalTo: host.safeAreaLayoutGuide.leadingAnchor),
            emptyState.trailingAnchor.constraint(equalTo: host.safeAreaLayoutGuide.trailingAnchor),
            emptyState.topAnchor.constraint(equalTo: host.topAnchor),
            emptyState.bottomAnchor.constraint(equalTo: host.bottomAnchor),
        ])
        emptyState.configure(
            hero: .stamp, title: "August is done", message: "Every photo has a place.",
            actionTitle: "Continue", onAction: {})
        for _ in 0..<3 {
            host.setNeedsLayout()
            host.layoutIfNeeded()
        }
        return emptyState.descendants(of: ReviewStampView.self).first?.frame.size
    }

    @Test func aTallColumnKeepsTheRegularHero() {
        #expect(stampSize(inHeight: 900) == CGSize(width: 40, height: 120))
    }

    @Test func aShortColumnShrinksTheHero() {
        // Under 280pt of room for the message group (iPhone SE, the cover display)
        #expect(stampSize(inHeight: 360) == CGSize(width: 32, height: 96))
    }
}
