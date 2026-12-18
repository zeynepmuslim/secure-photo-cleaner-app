//
//  MonthsListViewController+Hub.swift
//  Purgio
//
//  Created by ZeynepMüslim on 21.11.2026.
//

import Photos
import UIKit

// MARK: - Opening a Month's Hub

extension MonthsListViewController {
    /// The one route to a month's hub from another screen. It opens the media type's tab (Photos 1,
    /// Videos 2) on its months list. While the list splits at the fold (the iPhone Duo inner
    /// display), the month becomes the selected row and the detail beside it. Otherwise its hub
    /// is pushed over the list, as Home's `navigateOnTab` does.
    static func openHub(
        in tabBarController: UITabBarController?,
        mediaType: PHAssetMediaType,
        title: String,
        key: String,
        yearSection: YearSection? = nil
    ) {
        let index = mediaType == .video ? 2 : 1
        guard let tabBarController,
              let destination = tabBarController.viewControllers?[index] as? UINavigationController,
              let list = destination.viewControllers.first as? MonthsListViewController else { return }

        // Setting the index doesn't run the tab bar's own reset of the bin
        if let binController = tabBarController as? FloatingBinButtonController {
            binController.setBinButtonPlacement(.standard)
            binController.setBinButtonSuppressed(false)
        }
        tabBarController.selectedIndex = index
        destination.popToRootViewController(animated: false)

        list.selectDetail(key: key)
        // Lays the list out at the current size, so it decides the split before choosing
        destination.view.layoutIfNeeded()
        if list.isShowingDetail(forKey: key) { return }

        let hub = MonthFilterCardsViewController(
            monthTitle: title, monthKey: key, mediaType: mediaType, yearSection: yearSection)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            destination.pushViewController(hub, animated: true)
        }
    }

    /// A sparse year's section as the months list builds it (its months with their own records),
    /// for opening the year's hub from another screen; nil when the year has no buckets or isn't
    /// sparse (it's reviewed month by month then).
    static func sparseYearSection(
        year: String,
        mediaType: PHAssetMediaType,
        buckets: [PhotoLibraryService.MonthBucket]
    ) -> YearSection? {
        let progressStore = ReviewProgressStore.shared
        let months = buckets.filter { $0.key.hasPrefix(year + "-") }.map { bucket -> MonthItem in
            let progress = progressStore.getProgress(forMonthKey: bucket.key, mediaType: mediaType)
            return MonthItem(
                title: bucket.title,
                key: bucket.key,
                currentPhotoCount: bucket.totalCount,
                reviewedCount: progress.reviewedCount,
                keptCount: progress.keptCount,
                deletedCount: progress.deletedCount,
                storedCount: progress.storedCount,
                originalTotalCount: progress.originalTotalCount,
                mediaType: mediaType)
        }
        guard !months.isEmpty else { return nil }
        let section = YearSection(year: year, months: months)
        return section.isSparse ? section : nil
    }
}
