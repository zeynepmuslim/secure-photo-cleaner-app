//
//  PreviewCatalogTests.swift
//  PurgioTests
//
//  Every catalog state builds and lays out, and names are unique, so the snapshot tests can loop over the catalog.
//  No images are compared here (that's SnapshotTests).
//

import UIKit
import Testing
@testable import Purgio

@MainActor
@Suite("Preview catalog")
struct PreviewCatalogTests {

    @Test func groupNamesAreUnique() {
        let names = PreviewCatalog.screens.map(\.name) + PreviewCatalog.views.map(\.name)
        let duplicates = Dictionary(grouping: names, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
        #expect(duplicates.isEmpty, "Duplicate group names: \(duplicates)")
    }

    @Test func stateNamesAreUniqueInEachGroup() {
        let groups = PreviewCatalog.screens.map { ($0.name, $0.states.map(\.name)) }
            + PreviewCatalog.views.map { ($0.name, $0.states.map(\.name)) }
        for (group, states) in groups {
            #expect(!states.isEmpty, "\(group) has no states")
            #expect(Set(states).count == states.count, "\(group) repeats a state name: \(states)")
        }
    }

    @Test func everyViewStateBuildsAtItsSize() {
        for group in PreviewCatalog.views {
            for state in group.states {
                #expect(state.size.width > 0 && state.size.height > 0, "\(group.name)/\(state.name) has no size")
                let view = state.make()
                view.layOut(at: state.size)
                #expect(view.bounds.size == state.size, "\(group.name)/\(state.name) laid out at \(view.bounds.size)")
            }
        }
    }

    @Test func everyScreenStateBuildsAndLoads() {
        let screenSize = CGSize(width: 402, height: 874)
        for group in PreviewCatalog.screens {
            for state in group.states {
                let controller = state.make()
                controller.loadViewIfNeeded()
                controller.view.frame = CGRect(origin: .zero, size: screenSize)
                controller.view.layoutIfNeeded()
                if let navigation = controller as? UINavigationController {
                    #expect(navigation.topViewController?.isViewLoaded == true,
                            "\(group.name)/\(state.name) didn't load its screen")
                }
                #expect(controller.view.bounds.size == screenSize, "\(group.name)/\(state.name)")
            }
        }
    }

    @Test func groupsMakeTheirStatesByName() {
        // `make(_:)` is what the `#Preview`s call
        let card = PreviewCatalog.dashboardCard.make("Motivation")
        #expect(card.descendants(of: DashboardCard.self).count == 1)
        let tipJar = PreviewCatalog.tipJar.make("Normal")
        #expect(tipJar is TipJarViewController)
    }
}

@MainActor
@Suite("Preview stores")
struct PreviewStoresTests {

    @Test func freshStoresAreEmpty() {
        let stores = PreviewStores(.fresh)
        #expect(stores.stats.totalReviewed == 0)
        #expect(stores.stats.spaceSavedBytes == 0)
        #expect(stores.stored.count == 0)
        #expect(stores.progress.getAllProgress().isEmpty)
    }

    @Test func activeStoresHoldTheSampleData() {
        let stores = PreviewStores(.active)
        #expect(stores.stats.totalReviewed == 134)
        #expect(stores.stats.totalDeleted == 43)
        #expect(stores.stats.spaceSavedBytes == 38 * 4_200_000 + 5 * 180_000_000)
        #expect(stores.stored.count == 9)
        #expect(stores.progress.counts(forMonthKey: PreviewStores.monthInProgress).reviewed == 21)
        #expect(stores.progress.isComplete(monthKey: PreviewStores.monthDone))
    }

    @Test func eachInstanceHasItsOwnStores() {
        let first = PreviewStores(.active)
        let second = PreviewStores(.fresh)
        #expect(first.stats !== second.stats)
        #expect(second.stats.totalReviewed == 0)
        #expect(first.stats !== StatsStore.shared)
        #expect(first.progress !== ReviewProgressStore.shared)
    }
}
