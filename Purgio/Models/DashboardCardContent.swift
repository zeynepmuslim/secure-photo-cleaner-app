//
//  DashboardCardContent.swift
//  Purgio
//
//  Created by ZeynepMüslim on 23.01.2026.
//

import Photos
import UIKit

// MARK: - Strings

private enum Strings {
    // Dashboard button titles
    static let viewLargeVideos = NSLocalizedString("dashboard.viewLargeVideos", comment: "View large videos button")
    static let browseSimilarPhotos = NSLocalizedString("dashboard.browseSimilarPhotos", comment: "Browse similar photos button")
    static let reviewScreenshots = NSLocalizedString("dashboard.reviewScreenshots", comment: "Review screenshots button")
    static func startFromYear(_ year: String) -> String {
        String(format: NSLocalizedString("dashboard.startFromYear", comment: "Start from year button, e.g. 'Start from 2020'"), year)
    }
    static func continueMonth(_ month: String) -> String {
        String(format: NSLocalizedString("dashboard.continueMonth", comment: "Continue month button, e.g. 'Continue January'"), month)
    }
    static let browsePhotos = NSLocalizedString("dashboard.browsePhotos", comment: "Browse photos button")
    static let browseVideos = NSLocalizedString("dashboard.browseVideos", comment: "Browse videos button")
    static let getStarted = NSLocalizedString("dashboard.getStarted", comment: "Get started button")
    static func resumeProgress(month: String, percent: String, reviewed: Int, total: Int) -> String {
        String(format: NSLocalizedString(
            "dashboard.resumeProgress",
            comment: "Resume card: the month, the percent reviewed, then reviewed / total, e.g. 'You left August at 40% (8/20 reviewed)'"),
            month, percent, reviewed, total)
    }

    // Motivation messages
    static let motivationMessages = [
        NSLocalizedString("motivation.catVideos", comment: "Motivation: make room for cat videos"),
        NSLocalizedString("motivation.newMemories", comment: "Motivation: make space for new memories"),
        NSLocalizedString("motivation.noSpace", comment: "Motivation: no space for next video"),
        NSLocalizedString("motivation.readyForCaptures", comment: "Motivation: storage ready for captures"),
        NSLocalizedString("motivation.perfectMoment", comment: "Motivation: space for perfect moment"),
        NSLocalizedString("motivation.memoriesOnTheWay", comment: "Motivation: new memories on the way"),
        NSLocalizedString("motivation.littleRoom", comment: "Motivation: make a little room"),
        NSLocalizedString("motivation.nextTrip", comment: "Motivation: before your next trip"),
        NSLocalizedString("motivation.storageFull", comment: "Motivation: avoid storage full"),
        NSLocalizedString("motivation.memoriesPileUp", comment: "Motivation: memories pile up"),
        NSLocalizedString("motivation.organizeGallery", comment: "Motivation: organize gallery"),
    ]

    // Action suggestions
    static let suggestionLargestVideos = NSLocalizedString("suggestion.largestVideos", comment: "Suggestion: see largest videos")
    static let suggestionSimilarPhotos = NSLocalizedString("suggestion.similarPhotos", comment: "Suggestion: clean up similar photos")
    static let suggestionScreenshots = NSLocalizedString("suggestion.screenshots", comment: "Suggestion: review screenshots")
    static let suggestionOldestFiles = NSLocalizedString("suggestion.oldestFiles", comment: "Suggestion: start with oldest files")
    static let suggestionDuplicateShots = NSLocalizedString("suggestion.duplicateShots", comment: "Suggestion: clean up duplicates")
    static let suggestionPickMonth = NSLocalizedString("suggestion.pickMonth", comment: "Default dashboard card subtitle, above the Browse Photos button")

    // Analytics
    static func freedUpSoFar(saved: String) -> String {
        String(format: NSLocalizedString("analytics.freedUpSoFar", comment: "Analytics: freed up space so far"), saved)
    }
    static func photosCount(_ count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("analytics.photosCount", comment: "Photo count for analytics"), count)
    }
    static func videosCount(_ count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("analytics.videosCount", comment: "Video count for analytics"), count)
    }
    static func totalCleanup(photos: String, videos: String, saved: String) -> String {
        String(format: NSLocalizedString(
            "analytics.totalCleanup", comment: "Analytics: total cleanup summary: '3 photos', '1 video', then the size saved"),
            photos, videos, saved)
    }
    static func photosAndVideos(photos: String, videos: String) -> String {
        String(format: NSLocalizedString(
            "analytics.photosAndVideos", comment: "Analytics: '3 photos' and '2 videos' joined, e.g. '3 photos and 2 videos'"),
            photos, videos)
    }
    static func cleanedSaving(items: String, saved: String) -> String {
        String(format: NSLocalizedString("analytics.cleanedSaving", comment: "Analytics: cleaned items, saving space"), items, saved)
    }
    static func itemsCleaned(count: Int, saved: String) -> String {
        String.localizedStringWithFormat(NSLocalizedString("analytics.itemsCleaned", comment: "Analytics: items cleaned and space saved"), count, saved)
    }
    static func biggestSpaceHogs(saved: String) -> String {
        String(format: NSLocalizedString("analytics.biggestSpaceHogs", comment: "Analytics: videos are biggest space hogs"), saved)
    }
    static func reviewedAndFreed(count: Int, saved: String) -> String {
        String.localizedStringWithFormat(NSLocalizedString("analytics.reviewedAndFreed", comment: "Analytics: reviewed items and freed space"), count, saved)
    }
}

enum DashboardCardType {
    case motivation
    case analytics
}

enum DashboardCardAction {
    case viewLargestVideos(monthKey: String?)
    case viewSimilarPhotos(monthKey: String?)
    case viewScreenshots(monthKey: String?)
    case viewOldestYear(year: String)
    case resumeMonth(monthKey: String, mediaType: PHAssetMediaType)
    case browsePhotos
    case browseVideos
    case none

    var buttonTitle: String {
        switch self {
        case .viewLargestVideos:
            return Strings.viewLargeVideos
        case .viewSimilarPhotos:
            return Strings.browseSimilarPhotos
        case .viewScreenshots:
            return Strings.reviewScreenshots
        case .viewOldestYear(let year):
            return Strings.startFromYear(year)
        case .resumeMonth(let monthKey, _):
            return Strings.continueMonth(Self.formatMonthKey(monthKey))
        case .browsePhotos:
            return Strings.browsePhotos
        case .browseVideos:
            return Strings.browseVideos
        case .none:
            return Strings.getStarted
        }
    }

    private static func formatMonthKey(_ monthKey: String) -> String {
        return DateFormatterManager.shared.displayMonth(fromMonthKey: monthKey)
    }
}

struct DashboardCardContent {
    let type: DashboardCardType
    let icon: String
    let iconColor: UIColor
    let title: String
    let subtitle: String
    let action: DashboardCardAction

    static var defaultContent: DashboardCardContent {
        let title = MotivationMessages.random()
        // Before any analysis the card always leads to the Photos tab, so its subtitle says that
        // instead of a random suggestion the button wouldn't follow
        return DashboardCardContent(
            type: .motivation,
            icon: "sparkles",
            iconColor: .systemBlue,
            title: title,
            subtitle: Strings.suggestionPickMonth,
            action: .browsePhotos
        )
    }

    static func motivation(
        title: String,
        subtitle: String,
        action: DashboardCardAction
    ) -> DashboardCardContent {
        return DashboardCardContent(
            type: .motivation,
            icon: iconForAction(action),
            iconColor: colorForAction(action),
            title: title,
            subtitle: subtitle,
            action: action
        )
    }

    static func analytics(
        title: String,
        subtitle: String,
        action: DashboardCardAction = .browsePhotos
    ) -> DashboardCardContent {
        return DashboardCardContent(
            type: .analytics,
            icon: "chart.bar.fill",
            iconColor: .systemGreen,
            title: title,
            subtitle: subtitle,
            action: action
        )
    }

    private static func iconForAction(_ action: DashboardCardAction) -> String {
        switch action {
        case .viewLargestVideos:
            return "film.fill"
        case .viewSimilarPhotos:
            return "square.stack.3d.up.fill"
        case .viewScreenshots:
            return "rectangle.on.rectangle"
        case .viewOldestYear:
            return "clock.arrow.circlepath"
        case .resumeMonth:
            return "play.fill"
        case .browsePhotos:
            return "photo.fill"
        case .browseVideos:
            return "video.fill"
        case .none:
            return "sparkles"
        }
    }

    private static func colorForAction(_ action: DashboardCardAction) -> UIColor {
        switch action {
        case .viewLargestVideos:
            return .systemPurple
        case .viewSimilarPhotos:
            return .systemIndigo
        case .viewScreenshots:
            return .systemTeal
        case .viewOldestYear:
            return .systemOrange
        case .resumeMonth(_, let mediaType):
            return mediaType == .video ? .video100 : .photo100
        case .browsePhotos:
            return .photo100
        case .browseVideos:
            return .video100
        case .none:
            return .systemBlue
        }
    }
}

struct MotivationMessages {
    static let messages: [String] = Strings.motivationMessages

    static func random() -> String {
        messages.randomElement() ?? messages[0]
    }
}

struct ActionSuggestion {
    let message: String
    let actionFactory: (DashboardCardManager.GalleryContext) -> DashboardCardAction

    static let suggestions: [ActionSuggestion] = [
        ActionSuggestion(
            message: Strings.suggestionLargestVideos,
            actionFactory: { context in
                .viewLargestVideos(monthKey: context.lastMonth)
            }
        ),
        ActionSuggestion(
            message: Strings.suggestionSimilarPhotos,
            actionFactory: { context in
                .viewSimilarPhotos(monthKey: context.randomRecentMonth)
            }
        ),
        ActionSuggestion(
            message: Strings.suggestionScreenshots,
            actionFactory: { context in
                .viewScreenshots(monthKey: context.randomMonth)
            }
        ),
        ActionSuggestion(
            message: Strings.suggestionOldestFiles,
            actionFactory: { context in
                .viewOldestYear(year: context.oldestUnfinishedYear ?? context.oldestYear ?? "2017")
            }
        ),
        ActionSuggestion(
            message: Strings.suggestionDuplicateShots,
            actionFactory: { context in
                .viewSimilarPhotos(monthKey: context.randomMonth)
            }
        )
    ]
}

struct AnalyticsTemplate {
    let messageFactory: (DashboardCardManager.AnalyticsData) -> String?

    static let templates: [AnalyticsTemplate] = [
        AnalyticsTemplate { data in
            guard data.totalSavedBytes > 0 else { return nil }
            return Strings.freedUpSoFar(saved: data.formattedTotalSaved)
        },
        AnalyticsTemplate { data in
            guard data.photosDeleted > 0 || data.videosDeleted > 0 else { return nil }
            return Strings.totalCleanup(
                photos: Strings.photosCount(data.photosDeleted), videos: Strings.videosCount(data.videosDeleted),
                saved: data.formattedTotalSaved)
        },
        AnalyticsTemplate { data in
            guard data.totalSavedBytes > 0 else { return nil }
            let videosText = data.videosDeleted > 0
                ? Strings.videosCount(data.videosDeleted)
                : ""
            let photosText = data.photosDeleted > 0
                ? Strings.photosCount(data.photosDeleted)
                : ""
            let combined = photosText.isEmpty || videosText.isEmpty
                ? photosText + videosText
                : Strings.photosAndVideos(photos: photosText, videos: videosText)
            guard !combined.isEmpty else { return nil }
            return Strings.cleanedSaving(items: combined, saved: data.formattedTotalSaved)
        },
        AnalyticsTemplate { data in
            guard data.totalDeleted > 0 else { return nil }
            return Strings.itemsCleaned(count: data.totalDeleted, saved: data.formattedTotalSaved)
        },
        AnalyticsTemplate { data in
            guard data.videosDeleted > data.photosDeleted else { return nil }
            return Strings.biggestSpaceHogs(saved: data.formattedTotalSaved)
        },
        AnalyticsTemplate { data in
            guard data.totalReviewed > 0 else { return nil }
            return Strings.reviewedAndFreed(count: data.totalReviewed, saved: data.formattedTotalSaved)
        }
    ]

    static func generate(from data: DashboardCardManager.AnalyticsData) -> String? {
        let minDeletedCountForAnalytics = 20
        let minSavedBytesForAnalytics: Int64 = 50 * 1_048_576

        guard data.totalDeleted >= minDeletedCountForAnalytics || data.totalSavedBytes >= minSavedBytesForAnalytics
        else {
            return nil
        }

        let shuffled = templates.shuffled()
        for template in shuffled {
            if let message = template.messageFactory(data) {
                return message
            }
        }
        return nil
    }
}

struct InProgressMonthInfo {
    let monthKey: String
    let mediaType: PHAssetMediaType
    let reviewedCount: Int
    let totalCount: Int
    let percentComplete: Int

    var formattedMonth: String {
        return DateFormatterManager.shared.displayMonth(fromMonthKey: monthKey)
    }

    var formattedProgress: String {
        let percent = Self.percentFormatter.string(from: NSNumber(value: Double(percentComplete) / 100))
            ?? "\(percentComplete)%"
        return Strings.resumeProgress(month: formattedMonth, percent: percent, reviewed: reviewedCount, total: totalCount)
    }

    private static let percentFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 0
        return formatter
    }()
}
