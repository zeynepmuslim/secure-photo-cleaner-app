//
//  DashboardCardManager.swift
//  Purgio
//
//  Created by ZeynepMüslim on 27.01.2026.
//

import Photos
import UIKit

// MARK: - Strings

private enum Strings {
    static let continueWhereLeftOff = NSLocalizedString("dashboard.continueWhereLeftOff", comment: "Continue where you left off card title")
    static let yourImpact = NSLocalizedString("dashboard.yourImpact", comment: "Your impact card title")
    static let startReviewingImpact = NSLocalizedString("dashboard.startReviewingImpact", comment: "Empty impact card subtitle")
    static func cleanedUpFallback(count: Int, saved: String) -> String {
        String.localizedStringWithFormat(NSLocalizedString("dashboard.cleanedUpFallback", comment: "Fallback analytics subtitle, e.g. 'You cleaned up 120 items, freeing 3.2 GB of space.'"), count, saved)
    }
}

final class DashboardCardManager {
    static let shared = DashboardCardManager()

    private let statsStore: StatsStore
    private let progressStore: ReviewProgressStore
    private let photoLibraryService = PhotoLibraryService.shared
    private let storageManager = StorageAnalysisManager.shared

    private var cachedGalleryContext: GalleryContext?
    private var lastContextRefresh: Date?
    private let contextCacheDuration: TimeInterval = 300   // 5 minutes

    private let cardContentCacheKey = "cachedDashboardCardContent"
    private(set) var cachedCardContent: DashboardCardContent?

    private let hasGeneratedCardKey = "hasGeneratedDashboardCard"
    private let defaults: UserDefaults

    var hasEverGeneratedContent: Bool {
        #if DEBUG
            let value = defaults.bool(forKey: hasGeneratedCardKey)
//            print("[DashboardCardManager] hasEverGeneratedContent: \(value)")
            return value
        #else
            return defaults.bool(forKey: hasGeneratedCardKey)
        #endif
    }

    private var lastMotivationIndex: Int?
    private var lastActionIndex: Int?
    private var lastAnalyticsIndex: Int?

    private convenience init() {
        self.init(defaults: .standard)
    }

    /// Test seam: a manager whose dashboard flag lives in `defaults`, reading the given stores.
    /// Production uses `.shared`.
    init(defaults: UserDefaults,
         statsStore: StatsStore = .shared,
         progressStore: ReviewProgressStore = .shared) {
        self.defaults = defaults
        self.statsStore = statsStore
        self.progressStore = progressStore
    }

    // MARK: - Card pick

    /// The kinds of smart card, and how often each comes up against the others offered.
    enum CardKind: Equatable {
        case motivation
        case resume
        case analytics

        var weight: Int {
            switch self {
            case .motivation: return 60
            case .resume: return 25
            case .analytics: return 25
            }
        }
    }

    /// A weighted pick among the kinds on offer: motivation always, resume while a month is in
    /// progress, analytics once anything has been reviewed.
    static func pickCardKind<G: RandomNumberGenerator>(hasResume: Bool, hasActivity: Bool,
                                                       using generator: inout G) -> CardKind {
        var options: [CardKind] = [.motivation]
        if hasResume { options.append(.resume) }
        if hasActivity { options.append(.analytics) }

        let totalWeight = options.reduce(0) { $0 + $1.weight }
        let randomValue = Int.random(in: 0 ..< totalWeight, using: &generator)
        var cumulative = 0
        for option in options {
            cumulative += option.weight
            if randomValue < cumulative { return option }
        }
        return .motivation
    }

    static let minDeletedCountForAnalytics = 20
    static let minSavedBytesForAnalytics: Int64 = 50 * 1_048_576

    /// The analytics card shows its numbers only after 20 deletions or 50 MB saved; before that
    /// it gives way to a motivation card.
    static func qualifiesForAnalytics(_ data: AnalyticsData) -> Bool {
        data.totalDeleted >= minDeletedCountForAnalytics || data.totalSavedBytes >= minSavedBytesForAnalytics
    }

    struct GalleryContext {
        let oldestYear: String?
        let oldestUnfinishedYear: String?
        let newestYear: String?
        let lastMonth: String?
        let randomMonth: String?
        let randomRecentMonth: String?
        let totalPhotosCount: Int
        let totalVideosCount: Int
        let monthBuckets: [String]

        static let empty = GalleryContext(
            oldestYear: nil,
            oldestUnfinishedYear: nil,
            newestYear: nil,
            lastMonth: nil,
            randomMonth: nil,
            randomRecentMonth: nil,
            totalPhotosCount: 0,
            totalVideosCount: 0,
            monthBuckets: []
        )
    }

    struct AnalyticsData {
        let photosReviewed: Int
        let photosDeleted: Int
        let videosReviewed: Int
        let videosDeleted: Int
        let totalSavedBytes: Int64

        var totalReviewed: Int { photosReviewed + videosReviewed }
        var totalDeleted: Int { photosDeleted + videosDeleted }

        var formattedTotalSaved: String {
            totalSavedBytes.formattedBytes()
        }

        static let empty = AnalyticsData(
            photosReviewed: 0,
            photosDeleted: 0,
            videosReviewed: 0,
            videosDeleted: 0,
            totalSavedBytes: 0
        )
    }

    func getCachedOrDefaultContent() -> DashboardCardContent {
        if let cached = cachedCardContent {
            return cached
        }
        
        return .defaultContent
    }

    func getAnalyticsData() -> AnalyticsData {
        return AnalyticsData(
            photosReviewed: statsStore.photosReviewed,
            photosDeleted: statsStore.photosDeleted,
            videosReviewed: statsStore.videosReviewed,
            videosDeleted: statsStore.videosDeleted,
            totalSavedBytes: statsStore.spaceSavedBytes
        )
    }

    func invalidateContext() {
        cachedGalleryContext = nil
        lastContextRefresh = nil
    }

    func getInProgressMonths() -> [InProgressMonthInfo] {
        inProgressEntries(includingYearKeys: false)
    }

    /// Records with reviewed > 0 and < total, plain months only, or also sparse-year sessions
    /// ("year-YYYY"), newest first.
    private func inProgressEntries(includingYearKeys: Bool) -> [InProgressMonthInfo] {
        let allProgress = progressStore.getAllProgress()
        var inProgress: [InProgressMonthInfo] = []

        for (key, progress) in allProgress {
            guard progress.originalTotalCount > 0,
                progress.reviewedCount > 0,
                progress.reviewedCount < progress.originalTotalCount
            else {
                continue
            }

            let mediaType: PHAssetMediaType
            let monthKey: String
            if key.hasPrefix("video_") {
                mediaType = .video
                monthKey = String(key.dropFirst("video_".count))
            } else if key.hasPrefix("photo_") {
                mediaType = .image
                monthKey = String(key.dropFirst("photo_".count))
            } else {
                mediaType = .image
                monthKey = key
            }

            guard isPlainMonthKey(monthKey) || (includingYearKeys && isYearKey(monthKey)) else { continue }

            let percent = Int((Double(progress.reviewedCount) / Double(progress.originalTotalCount)) * 100)

            inProgress.append(
                InProgressMonthInfo(
                    monthKey: monthKey,
                    mediaType: mediaType,
                    reviewedCount: progress.reviewedCount,
                    totalCount: progress.originalTotalCount,
                    percentComplete: percent
                ))
        }

        return inProgress.sorted { sortKey($0.monthKey) > sortKey($1.monthKey) }
    }

    /// A year session sorts with the months by date, as its year's last month.
    private func sortKey(_ monthKey: String) -> String {
        DateFormatterManager.year(fromYearKey: monthKey).map { "\($0)-12" } ?? monthKey
    }

    /// The newest month in progress, of one media type or either. A record can outlive its
    /// month (the library changed since), so when the month buckets are known the month has to
    /// be one of them. The empty Delete Bin and the months list's empty state point at it.
    /// A sparse year's session ("year-YYYY") counts too, ordered by date with the months; it is
    /// present while any bucket of its year is.
    func newestInProgressMonth(mediaType: PHAssetMediaType? = nil) -> InProgressMonthInfo? {
        inProgressEntries(includingYearKeys: true).first { info in
            if let mediaType, info.mediaType != mediaType { return false }
            guard let buckets = PhotoLibraryService.shared.getCachedMonthBuckets(mediaType: info.mediaType) else {
                return true
            }
            if isYearKey(info.monthKey), let year = DateFormatterManager.year(fromYearKey: info.monthKey) {
                let prefix = "\(year)-"
                return buckets.contains { $0.key.hasPrefix(prefix) }
            }
            return buckets.contains { $0.key == info.monthKey }
        }
    }

    func generateResumeCard() -> DashboardCardContent? {
        let months = getInProgressMonths()
        #if DEBUG
        let screenshotPick = ScreenshotMode.isActive
            ? months.first { $0.monthKey == ScreenshotMode.heroMonthKey && $0.mediaType == .image } : nil
        #else
        let screenshotPick: InProgressMonthInfo? = nil
        #endif
        guard let inProgress = screenshotPick ?? months.randomElement() else {
            return nil
        }

        return DashboardCardContent.motivation(
            title: Strings.continueWhereLeftOff,
            subtitle: inProgress.formattedProgress,
            action: .resumeMonth(monthKey: inProgress.monthKey, mediaType: inProgress.mediaType)
        )
    }
    
    func generateSmartCard() async -> DashboardCardContent {
        let analytics = getAnalyticsData()
        let hasInProgress = !getInProgressMonths().isEmpty
        let hasActivity = analytics.totalReviewed > 0

        let resumeCard = hasInProgress ? generateResumeCard() : nil
        var generator = SystemRandomNumberGenerator()
        #if DEBUG
        let forcesResume = ScreenshotMode.isActive && resumeCard != nil
        #else
        let forcesResume = false
        #endif
        let kind = forcesResume
            ? .resume
            : Self.pickCardKind(hasResume: resumeCard != nil, hasActivity: hasActivity, using: &generator)

        let content: DashboardCardContent
        switch kind {
        case .resume:
            content = resumeCard ?? .defaultContent
        case .analytics:
            content = await generateAnalyticsCard()
        case .motivation:
            content = await generateMotivationCard()
        }

        cachedCardContent = content

        if !defaults.bool(forKey: hasGeneratedCardKey) {
            #if DEBUG
                print("[DashboardCardManager] Setting hasGeneratedCardKey to true")
            #endif
            defaults.set(true, forKey: hasGeneratedCardKey)
        }

        return content
    }

    func generateMotivationCard() async -> DashboardCardContent {
        let context = await getGalleryContext()

        let motivation = getNextMotivation()
        let suggestion = getNextActionSuggestion()

        return DashboardCardContent.motivation(
            title: motivation,
            subtitle: suggestion.message,
            action: suggestion.actionFactory(context)
        )
    }
    
    func generateAnalyticsCard() async -> DashboardCardContent {
        let data = getAnalyticsData()
        let context = await getGalleryContext()
        if data.totalReviewed == 0 {
            return DashboardCardContent.analytics(
                title: Strings.yourImpact,
                subtitle: Strings.startReviewingImpact,
                action: .browsePhotos
            )
        }

        if !Self.qualifiesForAnalytics(data) {
            return await generateMotivationCard()
        }

        let subtitle =
            AnalyticsTemplate.generate(from: data)
            ?? Strings.cleanedUpFallback(count: data.totalDeleted, saved: data.formattedTotalSaved)

        let action = suggestNextAction(from: context, analytics: data)

        return DashboardCardContent.analytics(
            title: Strings.yourImpact,
            subtitle: subtitle,
            action: action
        )
    }

    func getGalleryContext() async -> GalleryContext {
        if let cached = cachedGalleryContext,
            let lastRefresh = lastContextRefresh,
            Date().timeIntervalSince(lastRefresh) < contextCacheDuration
        {
            return cached
        }

        let context = await buildGalleryContext()
        cachedGalleryContext = context
        lastContextRefresh = Date()
        return context
    }

    private func buildGalleryContext() async -> GalleryContext {
        async let photos = photoLibraryService.loadMonthBuckets(mediaType: .image)
        async let videos = photoLibraryService.loadMonthBuckets(mediaType: .video)

        let photoBuckets = await photos
        let videoBuckets = await videos

        return buildContextFromBuckets(photoBuckets: photoBuckets, videoBuckets: videoBuckets)
    }

    private func buildContextFromBuckets(
        photoBuckets: [PhotoLibraryService.MonthBucket],
        videoBuckets: [PhotoLibraryService.MonthBucket]
    ) -> GalleryContext {
        let allMonthKeys = (photoBuckets.map { $0.key } + videoBuckets.map { $0.key })
            .sorted()
        let uniqueMonthKeys = Array(Set(allMonthKeys)).sorted()

        let years = Set(uniqueMonthKeys.compactMap { $0.components(separatedBy: "-").first })
            .sorted()

        let oldestYear = years.first
        let newestYear = years.last
        let oldestUnfinishedYear = findOldestUnfinishedYear(in: photoBuckets, mediaType: .image)

        let lastMonth = uniqueMonthKeys.last

        let unfinishedPhotoMonths = photoBuckets.compactMap { bucket -> String? in
            let progress = progressStore.getProgress(forMonthKey: bucket.key, mediaType: .image)
            let total = progress.originalTotalCount > 0 ? progress.originalTotalCount : bucket.totalCount
            guard total > 0 else { return nil }
            return progress.reviewedCount < total ? bucket.key : nil
        }
        let randomMonth = unfinishedPhotoMonths.randomElement() ?? uniqueMonthKeys.randomElement()

        let recentMonths = Array(uniqueMonthKeys.suffix(12))
        let randomRecentMonth = recentMonths.randomElement()

        let totalPhotos = photoBuckets.reduce(0) { $0 + $1.totalCount }
        let totalVideos = videoBuckets.reduce(0) { $0 + $1.totalCount }

        return GalleryContext(
            oldestYear: oldestYear,
            oldestUnfinishedYear: oldestUnfinishedYear,
            newestYear: newestYear,
            lastMonth: lastMonth,
            randomMonth: randomMonth,
            randomRecentMonth: randomRecentMonth,
            totalPhotosCount: totalPhotos,
            totalVideosCount: totalVideos,
            monthBuckets: uniqueMonthKeys
        )
    }

    private func findOldestUnfinishedYear(
        in buckets: [PhotoLibraryService.MonthBucket],
        mediaType: PHAssetMediaType
    ) -> String? {
        var unfinishedYears = Set<String>()

        for bucket in buckets {
            guard let year = bucket.key.components(separatedBy: "-").first else { continue }
            let progress = progressStore.getProgress(forMonthKey: bucket.key, mediaType: mediaType)
            let total = progress.originalTotalCount > 0 ? progress.originalTotalCount : bucket.totalCount
            guard total > 0 else { continue }
            let isComplete = progress.reviewedCount >= total
            if !isComplete {
                unfinishedYears.insert(year)
            }
        }

        return unfinishedYears.sorted().first
    }

    private func getNextMotivation() -> String {
        let messages = MotivationMessages.messages
        let candidates = messages.indices.filter { $0 != lastMotivationIndex }
        let index = candidates.randomElement() ?? 0
        lastMotivationIndex = index
        return messages[index]
    }

    private func getNextActionSuggestion() -> ActionSuggestion {
        let suggestions = ActionSuggestion.suggestions
        let candidates = suggestions.indices.filter { $0 != lastActionIndex }
        let index = candidates.randomElement() ?? 0
        lastActionIndex = index
        return suggestions[index]
    }

    private func suggestNextAction(from context: GalleryContext, analytics: AnalyticsData) -> DashboardCardAction {
        if analytics.videosDeleted > analytics.photosDeleted * 2 {
            return .browsePhotos
        } else if analytics.photosDeleted > analytics.videosDeleted * 2 {
            return .browseVideos
        }

        return .viewSimilarPhotos(monthKey: context.randomRecentMonth)
    }

    func formatMonthKey(_ monthKey: String) -> String {
        return DateFormatterManager.shared.displayMonth(fromMonthKey: monthKey)
    }

    func formatYear(_ year: String) -> String {
        return year
    }

    /// "year-2012": a sparse year reviewed as one session.
    private func isYearKey(_ monthKey: String) -> Bool {
        guard let year = DateFormatterManager.year(fromYearKey: monthKey) else { return false }
        return year.count == 4 && year.allSatisfy { $0.isNumber }
    }

    private func isPlainMonthKey(_ monthKey: String) -> Bool {
        let parts = monthKey.split(separator: "-")
        guard parts.count == 2,
            parts[0].count == 4,
            parts[1].count == 2,
            parts[0].allSatisfy({ $0.isNumber }),
            parts[1].allSatisfy({ $0.isNumber })
        else {
            return false
        }
        return true
    }
}
