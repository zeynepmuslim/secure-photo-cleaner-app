//
//  MonthListModels.swift
//  Purgio
//
//  Created by ZeynepMüslim on 27.01.2026.
//

import Foundation

import Photos

struct MonthItem {
    let title: String
    let key: String
    let currentPhotoCount: Int
    let reviewedCount: Int
    let keptCount: Int
    let deletedCount: Int
    let storedCount: Int
    let originalTotalCount: Int
    let mediaType: PHAssetMediaType
}

struct YearSection {
    let year: String
    let months: [MonthItem]

    var totalItemCount: Int {
        months.reduce(0) { $0 + $1.currentPhotoCount }
    }
}

struct YearItem {
    let year: String
    let key: String
    let months: [MonthItem]
    let currentTotalCount: Int
    let reviewedCount: Int
    let deletedCount: Int
    let keptCount: Int
    let storedCount: Int
    let originalTotalCount: Int
    let mediaType: PHAssetMediaType
}

enum FilterStatus: CaseIterable {
    case all
    case completed
    case inProgress
    case notStarted

    /// The months list's status menu title.
    var title: String {
        switch self {
        case .all: return Strings.statusAll
        case .completed: return Strings.statusCompleted
        case .inProgress: return Strings.statusInProgress
        case .notStarted: return Strings.statusNotStarted
        }
    }
}

// MARK: - Strings

private enum Strings {
    static let statusAll = NSLocalizedString("monthsList.statusAll", comment: "Status filter menu: every month")
    static let statusCompleted = NSLocalizedString("monthsList.statusCompleted", comment: "Status filter menu: finished months")
    static let statusInProgress = NSLocalizedString("monthsList.statusInProgress", comment: "Status filter menu: months in progress")
    static let statusNotStarted = NSLocalizedString("monthsList.statusNotStarted", comment: "Status filter menu: months not started")
}
