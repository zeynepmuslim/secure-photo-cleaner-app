//
//  Fixtures.swift
//  PurgioUITests
//
//  What Scripts/seed-simulator-photos.sh puts in the library (PurgioUITests/Fixtures/Media).
//

import XCTest

enum Fixtures {

    struct Month {
        let key: String
        let englishTitle: String
        let turkishTitle: String
        let photoCount: Int
    }

    /// 4 photos: the month-complete flow.
    static let december = Month(key: "2025-12", englishTitle: "December 2025", turkishTitle: "Aralık 2025",
                                photoCount: 4)
    /// 20 photos and 2 screenshot PNGs (imported as plain photos): swipe, undo and hub flows.
    static let november = Month(key: "2025-11", englishTitle: "November 2025", turkishTitle: "Kasım 2025",
                                photoCount: 22)
    /// 40 photos: Delete All removes one per run.
    static let october = Month(key: "2025-10", englishTitle: "October 2025", turkishTitle: "Ekim 2025",
                               photoCount: 40)

    static let reseedHint = """
        The seeded 2025 months aren't listed. Run Scripts/seed-simulator-photos.sh <udid> (or with --fodder once \
        Delete All has used up October: a year under 50 photos collapses into one row).
        """
}
