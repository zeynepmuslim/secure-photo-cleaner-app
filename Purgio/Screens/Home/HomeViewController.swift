//
//  HomeViewController.swift
//  Purgio
//
//  Created by ZeynepMüslim on 24.01.2026.
//

import Photos
import UIKit

// MARK: - Strings

private enum Strings {
    static let navTitle = NSLocalizedString("home.navTitle", comment: "Home tab title")
    static let photosTitle = NSLocalizedString("home.photosTitle", comment: "Photos section title")
    static let videosTitle = NSLocalizedString("home.videosTitle", comment: "Videos section title")
    static let luckyItem = NSLocalizedString("home.luckyItem", comment: "Lucky bar item title (random month and filter)")
}

enum HomeLayout {
    /// Between Home's cards and groups (also the fold gap when fully open).
    static let cardSpacing: CGFloat = 16
    /// The dashboard never gets shorter than this (its regular layout's minimum)
    static let dashboardMinimumHeight: CGFloat = 150
}

final class HomeViewController: UIViewController {

    let contentStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = HomeLayout.cardSpacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    private let storageAnalysisView: StorageAnalysisLiteView = {
        let view = StorageAnalysisLiteView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.setContentHuggingPriority(.defaultHigh, for: .vertical)
        view.setContentCompressionResistancePriority(.required, for: .vertical)
        return view
    }()

    let dashboardCard: DashboardCard = {
        let card = DashboardCard()
        card.setContentHuggingPriority(.defaultLow, for: .vertical)
        card.setContentCompressionResistancePriority(.required, for: .vertical)
        return card
    }()

    let quickAccessStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 12
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setContentHuggingPriority(.defaultLow, for: .vertical)
        stack.setContentCompressionResistancePriority(UILayoutPriority(200), for: .vertical)
        return stack
    }()

    private let quickPhotosCard: FilterCard = {
        let card = FilterCard()
        card.configure(
            icon: "photo.fill",
            title: Strings.photosTitle,
            tintColor: .photo100
        )
        card.allowsTallVariant = true
        return card
    }()

    private let quickVideosCard: FilterCard = {
        let card = FilterCard()
        card.configure(
            icon: "video.fill",
            title: Strings.videosTitle,
            tintColor: .video100
        )
        card.allowsTallVariant = true
        return card
    }()

    /// Continue Where You Left Off: in-progress months and sparse years (`+Resume.swift`)
    let resumeSection: HomeResumeSectionView = {
        let section = HomeResumeSectionView()
        section.isHidden = true
        return section
    }()

    /// Feeling Lucky as a row, only while Home is split at the iPhone Duo's fold
    private let luckyRow = HomeLuckyRowView()

    let photoLibraryService = PhotoLibraryService.shared
    private let statsStore = StatsStore.shared
    private let storageManager = StorageAnalysisManager.shared
    private let cardManager = DashboardCardManager.shared

    #if DEBUG
    /// What a preview shows instead of the managers' and PhotoKit's data
    struct PreviewContent {
        var storage: StorageAnalysisState
        var dashboard: DashboardCardContent
        var resumeItems: [HomeResumeItem]
    }

    private var previewContent: PreviewContent?

    /// Previews only: Home with fixed content, no startup flow (onboarding, permission), no PhotoKit, no scan
    convenience init(preview: PreviewContent) {
        self.init(nibName: nil, bundle: nil)
        previewContent = preview
    }

    /// A preview's Home: it loads nothing and presents nothing
    var isPreview: Bool { previewContent != nil }

    /// The rows a preview shows in place of the loaded ones
    var previewResumeItems: [HomeResumeItem] { previewContent?.resumeItems ?? [] }
    #endif

    private var totalPhotosCount: Int = 0
    private var isFirstLaunch: Bool = false
    private var hasNavigatedAway: Bool = false   // to prevent show direct response from async
    private var dashboardRefreshTask: Task<Void, Never>?
    private var hasRunStartupFlow = false
    private var contentLeadingConstraint: NSLayoutConstraint?
    private var contentTrailingConstraint: NSLayoutConstraint?
    private var contentBottomConstraint: NSLayoutConstraint?
    private var contentBottomToViewConstraint: NSLayoutConstraint?
    private var quickAccessMaxHeightConstraint: NSLayoutConstraint?
    /// Single column only: the tiles keep their natural height and the dashboard takes the rest
    private var quickAccessCompactConstraint: NSLayoutConstraint?
    var resumeLoadTask: Task<Void, Never>?
    var resumeItems: [HomeResumeItem] = []
    /// Rows last shown; nil after new items arrive, so the next layout pass fits them again
    var appliedResumeRowCount: Int?

    // iPhone Duo inner display: two groups sit on either side of the fold (see
    // `rebuildContent`). Home's own padding and margins stay the same.
    private let overviewStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = HomeLayout.cardSpacing
        return stack
    }()
    private let secondaryStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = HomeLayout.cardSpacing
        return stack
    }()
    private var overviewEdgeToFoldConstraint: NSLayoutConstraint?
    /// Axis the content is split along at the fold; nil means the single column.
    private(set) var foldSplitAxis: NSLayoutConstraint.Axis?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .mainBackground
        navigationItem.title = "Purgio"
        tabBarItem.title = Strings.navTitle
        setupUI()
        setupConstraint()
        setupNotifications()
        loadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.prefersLargeTitles = false
        navigationItem.largeTitleDisplayMode = .never

        updateStorageAnalysisView()
        refreshDashboardCard()
        loadResumeItems()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        #if DEBUG
        if isPreview { return }
        #endif
        guard !hasRunStartupFlow else { return }
        hasRunStartupFlow = true
        runStartupFlow()
    }

    private func runStartupFlow() {
        guard presentedViewController == nil else { return }

        if !OnboardingStore.shared.hasCompletedOnboarding {
            let onboarding = OnboardingViewController()
            onboarding.onDismiss = { [weak self] in
                self?.runStartupFlow()
            }
            present(onboarding, animated: true)
            return
        }

        if photoLibraryService.authorizationStatus() == .notDetermined {
            let permission = AskPermissionBoardingViewController()
            permission.isModalInPresentation = true
            present(permission, animated: true)
            return
        }

        presentCrashReportPromptIfNeeded()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        hasNavigatedAway = true
        resumeLoadTask?.cancel()
    }

    deinit {
        dashboardRefreshTask?.cancel()
        resumeLoadTask?.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Notifications
    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(photoAuthorizationGranted),
            name: .photoAuthorizationGranted,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(crashReportAvailable),
            name: .crashReportAvailable,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(storageAnalysisDidStart),
            name: .storageAnalysisDidStart,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(storageAnalysisDidFetchBasicInfo),
            name: .storageAnalysisDidFetchBasicInfo,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(storageAnalysisDidComplete),
            name: .storageAnalysisDidComplete,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(storageAnalysisDidFail),
            name: .storageAnalysisDidFail,
            object: nil
        )
    }

    /// The permission sheet's dismissal doesn't bring `viewWillAppear`, so load what access just opened
    @objc private func photoAuthorizationGranted() {
        DispatchQueue.main.async { [weak self] in
            self?.loadData(appliesFreshDashboard: true)
        }
    }

    /// MetricKit delivers a crash after launch; offer it now if Home is up and the startup flow is done
    @objc private func crashReportAvailable() {
        guard hasRunStartupFlow else { return }
        presentCrashReportPromptIfNeeded()
    }

    @objc private func storageAnalysisDidStart() {
        DispatchQueue.main.async { [weak self] in
            self?.updateStorageAnalysisView()
        }
    }

    @objc private func storageAnalysisDidFetchBasicInfo() {
        DispatchQueue.main.async { [weak self] in
            self?.updateStorageAnalysisView()
        }
    }

    @objc private func storageAnalysisDidComplete(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.updateStorageAnalysisView()
            if let data = notification.userInfo?["data"] as? StorageAnalysisData {
                self.updateCardsFromAnalysis(data)
            }

            self.cardManager.invalidateContext()
            self.refreshDashboardCard()
        }
    }

    @objc private func storageAnalysisDidFail() {
        DispatchQueue.main.async { [weak self] in
            self?.updateStorageAnalysisView()
        }
    }

    private func setupUI() {

        // Titled standard items (not customViews), so on iPhone Duo they move into the
        // vertical bar with the other screens' items
        navigationItem.rightBarButtonItem = .helpItem(target: self, action: #selector(handleHelpTap))
        navigationItem.leftBarButtonItem = .luckyItem(
            title: Strings.luckyItem, target: self, action: #selector(handleLuckyTap))

        quickAccessStack.addArrangedSubview(quickPhotosCard)
        quickAccessStack.addArrangedSubview(quickVideosCard)

        contentStack.addArrangedSubview(storageAnalysisView)
        contentStack.addArrangedSubview(quickAccessStack)
        contentStack.addArrangedSubview(resumeSection)
        contentStack.addArrangedSubview(dashboardCard)

        view.addSubview(contentStack)

        resumeSection.onSelect = { [weak self] item in
            self?.handleResumeSelection(item)
        }
        luckyRow.onTap = { [weak self] in
            self?.handleLuckyTap()
        }

        storageAnalysisView.onRefreshTapped = { [weak self] in
            #if DEBUG
            if self?.isPreview == true { return }
            #endif
            self?.storageManager.startAnalysis()
        }

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleStorageAnalysisTap))
        tapGesture.delegate = self
        storageAnalysisView.addGestureRecognizer(tapGesture)

        quickPhotosCard.addTarget(self, action: #selector(handleQuickPhotosTap), for: .touchUpInside)
        quickVideosCard.addTarget(self, action: #selector(handleQuickVideosTap), for: .touchUpInside)


        isFirstLaunch = !cardManager.hasEverGeneratedContent
        var initialContent = cardManager.getCachedOrDefaultContent()
        #if DEBUG
        if let previewContent { initialContent = previewContent.dashboard }
        #endif
        dashboardCard.configure(with: initialContent) { [weak self] action in
            self?.handleCardAction(action)
        }

        updateStorageAnalysisView()
    }

    private func setupConstraint() {
        let leading = contentStack.leadingAnchor.constraint(
            equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: GeneralConstants.EdgePadding.content)
        let trailing = contentStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor)
        let bottom = contentStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        let bottomToView = contentStack.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        contentLeadingConstraint = leading
        contentTrailingConstraint = trailing
        contentBottomConstraint = bottom
        contentBottomToViewConstraint = bottomToView

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            leading,
            trailing,
            bottom,

            storageAnalysisView.heightAnchor.constraint(greaterThanOrEqualToConstant: 110),
            dashboardCard.heightAnchor.constraint(greaterThanOrEqualToConstant: HomeLayout.dashboardMinimumHeight),

            quickAccessStack.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
        ])

        let quickAccessMaxHeight = quickAccessStack.heightAnchor.constraint(lessThanOrEqualToConstant: 100)
        quickAccessMaxHeight.isActive = true
        quickAccessMaxHeightConstraint = quickAccessMaxHeight

        let quickAccessCompact = quickAccessStack.heightAnchor.constraint(equalToConstant: 0)
        quickAccessCompact.priority = UILayoutPriority(UILayoutPriority.defaultLow.rawValue + 1)
        quickAccessCompact.isActive = true
        quickAccessCompactConstraint = quickAccessCompact

        updateOuterPaddingForTabBarShape()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateFoldSplit()
        updateOuterPaddingForTabBarShape()
        updateResumeRowCount()
        updateLuckyItemTint()
    }

    /// On either iPhone Duo display the Lucky bar item is blue, like the inner display's Lucky row.
    /// (`.blue100` is the brand green despite its name, so this is `.systemBlue`.)
    private func updateLuckyItemTint() {
        guard let item = navigationItem.leftBarButtonItem else { return }
        let tint: UIColor = DuoLayout.isDuoDisplay(view.window) ? .systemBlue : .textPrimary
        if item.tintColor != tint { item.tintColor = tint }
    }

    /// Splits Home at the fold when one crosses the view (inactive included, so the
    /// columns don't jump when the device folds). A vertical fold puts the two groups
    /// side by side; a horizontal one stacks them above and below it.
    private func updateFoldSplit() {
        let fold = FoldRegion.splittingFold(in: view)
        let axis: NSLayoutConstraint.Axis? = fold.map { $0.height > $0.width ? .horizontal : .vertical }
        if axis != foldSplitAxis {
            rebuildContent(splitAlong: axis)
        }

        guard let fold = fold, let axis = axis else { return }
        let foldStart = axis == .horizontal ? fold.minX : fold.minY
        let foldLength = axis == .horizontal ? fold.width : fold.height
        let foldCenter = foldStart + foldLength / 2
        // Fully open, the groups keep the regular 16pt card spacing, centered on the fold
        // line. Folded, they clear the whole region (its frame already includes the
        // margins content keeps from the fold), never less than the card spacing.
        let isFolded = FoldRegion.activeFold(in: view) != nil
        let spacing = isFolded ? max(HomeLayout.cardSpacing, foldLength) : HomeLayout.cardSpacing
        let overviewEdge = foldCenter - spacing / 2
        if overviewEdgeToFoldConstraint?.constant != overviewEdge {
            overviewEdgeToFoldConstraint?.constant = overviewEdge
        }
        if contentStack.spacing != spacing {
            contentStack.spacing = spacing
        }
    }

    /// Single column: storage, tiles, Continue Where You Left Off, dashboard.
    /// Split at the fold (sideways and upright): storage, the tiles and the rows | the dashboard
    /// over Lucky. The tiles take the height the rows leave.
    private func rebuildContent(splitAlong axis: NSLayoutConstraint.Axis?) {
        let wasSplit = foldSplitAxis != nil
        foldSplitAxis = axis
        appliedResumeRowCount = nil
        overviewEdgeToFoldConstraint?.isActive = false
        overviewEdgeToFoldConstraint = nil
        (contentStack.arrangedSubviews + overviewStack.arrangedSubviews + secondaryStack.arrangedSubviews)
            .forEach { $0.removeFromSuperview() }

        // Lucky is a row on Home only while it's split; otherwise it's the bar item
        if wasSplit != (axis != nil) {
            navigationItem.leftBarButtonItem = axis == nil
                ? .luckyItem(title: Strings.luckyItem, target: self, action: #selector(handleLuckyTap))
                : nil
        }

        guard let axis = axis else {
            contentStack.axis = .vertical
            contentStack.spacing = HomeLayout.cardSpacing
            quickAccessMaxHeightConstraint?.isActive = true
            quickAccessCompactConstraint?.isActive = true
            contentStack.addArrangedSubview(storageAnalysisView)
            contentStack.addArrangedSubview(quickAccessStack)
            contentStack.addArrangedSubview(resumeSection)
            contentStack.addArrangedSubview(dashboardCard)
            return
        }

        // Tiles grow to fill their group instead of capping at 100pt
        quickAccessMaxHeightConstraint?.isActive = false
        quickAccessCompactConstraint?.isActive = false
        overviewStack.addArrangedSubview(storageAnalysisView)
        overviewStack.addArrangedSubview(quickAccessStack)
        overviewStack.addArrangedSubview(resumeSection)
        secondaryStack.addArrangedSubview(dashboardCard)
        secondaryStack.addArrangedSubview(luckyRow)
        contentStack.axis = axis
        contentStack.addArrangedSubview(overviewStack)
        contentStack.addArrangedSubview(secondaryStack)

        let edgeToFold = axis == .horizontal
            ? overviewStack.trailingAnchor.constraint(equalTo: view.leadingAnchor)
            : overviewStack.bottomAnchor.constraint(equalTo: view.topAnchor)
        edgeToFold.isActive = true
        overviewEdgeToFoldConstraint = edgeToFold
    }

    private func updateOuterPaddingForTabBarShape() {
        guard let railSide = DuoLayout.railSide(tabBarController, in: view) else {
            contentBottomToViewConstraint?.isActive = false
            contentBottomConstraint?.isActive = true
            contentLeadingConstraint?.constant = GeneralConstants.EdgePadding.content
            contentTrailingConstraint?.constant = -GeneralConstants.EdgePadding.content
            contentBottomConstraint?.constant = -16
            updateCardCorners(isVerticalRail: false)
            return
        }

        // The rail is on the app's outer edge: trailing on the full display, leading in
        // Split View on the left half. Content keeps 6pt from the rail either way.
        let isLeftToRight = view.effectiveUserInterfaceLayoutDirection == .leftToRight
        let railIsLeading = (railSide == .left) == isLeftToRight
        // Rail leading (Split View on the left half): the 6pt gap moves next to the rail
        // and the far edge gets the standard content padding.
        let nextToRail = DuoLayout.RailPadding.nextToRail
        let content = GeneralConstants.EdgePadding.content
        contentLeadingConstraint?.constant = railIsLeading ? nextToRail : content
        contentTrailingConstraint?.constant = railIsLeading ? -content : -nextToRail

        contentBottomConstraint?.isActive = false
        contentBottomToViewConstraint?.constant = -DuoLayout.RailPadding.bottom
        contentBottomToViewConstraint?.isActive = true

        updateCardCorners(isVerticalRail: true)
    }

    /// On the vertical rail the card in the device's bottom corner follows its curve: whichever
    /// card ends a column (the dashboard, the rows' card, the Lucky row or a tile).
    private func updateCardCorners(isVerticalRail: Bool) {
        // The cards' frames are only final once the stacks are laid out
        if isVerticalRail { contentStack.layoutIfNeeded() }
        [dashboardCard, quickPhotosCard, quickVideosCard, luckyRow, resumeSection.cardView].forEach {
            $0.updateCardCorners(followingDeviceCorner: isVerticalRail)
        }
    }

    private func updateStorageAnalysisView() {
        #if DEBUG
        if let previewContent {
            // Nothing saved: the card would otherwise read the simulator's real `StatsStore.shared`
            storageAnalysisView.setDebugSavedBytesOverride(0)
            storageAnalysisView.update(with: previewContent.storage)
            return
        }
        #endif
        storageAnalysisView.update(with: storageManager.currentState)
    }

    private func updateCardsFromAnalysis(_ data: StorageAnalysisData) {
        totalPhotosCount = data.photosCount
    }

    @objc private func handleHelpTap() {
        let onboardingVC = OnboardingViewController(isHelp: true)

        HapticFeedbackManager.shared.impact(intensity: .medium)
        present(onboardingVC, animated: true)
    }

    @objc private func handleLuckyTap() {
        let luckyVC = LuckyPickerSheetViewController()

        luckyVC.onSelect = { [weak self] mediaType, monthKey, filterContext in
            self?.dismiss(animated: true) {
                self?.navigateToLuckyTarget(mediaType: mediaType, monthKey: monthKey, filterContext: filterContext)
            }
        }

        // The sheet sizes itself to its content (LuckyPickerSheetViewController.configureSheet)
        HapticFeedbackManager.shared.impact(intensity: .medium)
        present(luckyVC, animated: true)
    }

    @objc private func handleStorageAnalysisTap() {
        if storageManager.iCloudPhotosSyncOn {
            return
        }

        HapticFeedbackManager.shared.impact(intensity: .medium)

        DispatchQueue.main.async { [weak self] in   // to prevent freeze
            let sheetVC = StorageAnalysisBottomSheet()
            self?.present(sheetVC, animated: true)
        }
    }

    /// `appliesImmediately` shows the new card even before the user has left Home once (after the
    /// permission grant the cached card was made without access)
    private func refreshDashboardCard(appliesImmediately: Bool = false) {
        #if DEBUG
        if isPreview { return }
        #endif
        if photoLibraryService.authorizationStatus() == .notDetermined {
            return
        }
        dashboardRefreshTask?.cancel()
        dashboardRefreshTask = Task { [weak self] in
            guard let self else { return }
            let content = await cardManager.generateSmartCard()
            guard !Task.isCancelled else { return }

            if hasNavigatedAway || appliesImmediately {
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    dashboardCard.updateContent(content) { [weak self] action in
                        self?.handleCardAction(action)
                    }
                }
            }
        }
    }

    // MARK: - Data Loading
    private func loadData(appliesFreshDashboard: Bool = false) {
        #if DEBUG
        if isPreview {
            loadResumeItems()
            return
        }
        #endif
        if photoLibraryService.authorizationStatus() == .notDetermined {
            return
        }

        if let cachedData = storageManager.cachedData {
            updateCardsFromAnalysis(cachedData)
        }

        updateStorageAnalysisView()
        storageManager.refreshIfNeeded()
        refreshDashboardCard(appliesImmediately: appliesFreshDashboard)
        loadResumeItems()
    }

    // MARK: - Card Action Handling
    private func handleCardAction(_ action: DashboardCardAction) {
        HapticFeedbackManager.shared.impact(intensity: .light)

        switch action {
        case .viewLargestVideos(let monthKey):
            navigateToLargeFiles(monthKey: monthKey, mediaType: .video)

        case .viewSimilarPhotos(let monthKey):
            navigateToSimilarPhotos(monthKey: monthKey)

        case .viewScreenshots(let monthKey):
            navigateToScreenshots(monthKey: monthKey)

        case .viewOldestYear(let year):
            navigateToOldestYear(year)

        case .resumeMonth(let monthKey, let mediaType):
            navigateToMonthReview(monthKey: monthKey, mediaType: mediaType)

        case .browsePhotos:
            navigateToPhotos()

        case .browseVideos:
            navigateToVideos()

        case .none:
            navigateToPhotos()
        }
    }

    // MARK: - Navigation
    func navigateOnTab(index: Int, pushing viewController: UIViewController) {
        tabBarController?.selectedIndex = index
        guard let nav = tabBarController?.viewControllers?[index] as? UINavigationController else { return }
        nav.popToRootViewController(animated: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            nav.pushViewController(viewController, animated: true)
        }
    }

    private func navigateToSimilarPhotos(monthKey: String?) {
        let monthTitle = monthKey.flatMap { cardManager.formatMonthKey($0) }
        let vc = SimilarPhotosViewController.makeScan(
            monthTitle: monthTitle, monthKey: monthKey, mediaType: .image, navigationSource: .dashboard)
        navigateOnTab(index: 1, pushing: vc)
    }

    private func navigateToLargeFiles(monthKey: String?, mediaType: PHAssetMediaType) {
        if let monthKey = monthKey {
            let monthTitle = cardManager.formatMonthKey(monthKey)
            // Through the filter loading screen, so the deck comes sorted largest first
            let vc = MonthFilterStatusStore.FilterType.largeFiles.makeViewController(
                monthTitle: monthTitle, monthKey: monthKey, mediaType: mediaType, navigationSource: .dashboard)
            let tabIndex = mediaType == .video ? 2 : 1
            navigateOnTab(index: tabIndex, pushing: vc)
        } else {
            navigateToVideos()
        }
    }

    private func navigateToScreenshots(monthKey: String?) {
        if let monthKey = monthKey {
            let monthTitle = cardManager.formatMonthKey(monthKey)
            let vc = MonthReviewViewController(
                monthTitle: monthTitle,
                monthKey: monthKey,
                mediaType: .image,
                filterContext: .screenshots
            )
            vc.navigationSource = .dashboard
            navigateOnTab(index: 1, pushing: vc)
        } else {
            navigateToPhotos()
        }
    }

    private func navigateToOldestYear(_ year: String) {
        tabBarController?.selectedIndex = 1
        if let nav = tabBarController?.viewControllers?[1] as? UINavigationController {
            nav.popToRootViewController(animated: false)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            NotificationCenter.default.post(
                name: .filterByYear,
                object: nil,
                userInfo: ["year": year]
            )
        }
    }

    private func navigateToMonthReview(monthKey: String, mediaType: PHAssetMediaType) {
        let monthTitle = cardManager.formatMonthKey(monthKey)
        MonthsListViewController.openHub(
            in: tabBarController, mediaType: mediaType, title: monthTitle, key: monthKey)
    }

    private func navigateToLuckyTarget(mediaType: PHAssetMediaType, monthKey: String, filterContext: FilterContext) {
        // A sparse year's session ("year-2009") is titled with the year, as its hub is
        let monthTitle = DateFormatterManager.year(fromYearKey: monthKey) ?? cardManager.formatMonthKey(monthKey)
        // The shared filter route: Eyes Closed and Largest First scan on the loading screen first
        let vc = MonthFilterStatusStore.FilterType(filterContext: filterContext).makeViewController(
            monthTitle: monthTitle, monthKey: monthKey, mediaType: mediaType, navigationSource: .luckyPicker)
        let tabIndex = mediaType == .video ? 2 : 1
        navigateOnTab(index: tabIndex, pushing: vc)
    }

    private func navigateToPhotos() {
        tabBarController?.selectedIndex = 1
        if let nav = tabBarController?.viewControllers?[1] as? UINavigationController {
            nav.popToRootViewController(animated: false)
        }
    }

    private func navigateToVideos() {
        tabBarController?.selectedIndex = 2
        if let nav = tabBarController?.viewControllers?[2] as? UINavigationController {
            nav.popToRootViewController(animated: false)
        }
    }

    @objc private func handleQuickPhotosTap() {
        navigateToPhotos()
    }

    @objc private func handleQuickVideosTap() {
        navigateToVideos()
    }
}

// MARK: - UIGestureRecognizerDelegate

extension HomeViewController: UIGestureRecognizerDelegate {   // tp prevent overlap taps
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        return !(touch.view is UIControl)
    }
}

#if DEBUG
@available(iOS 17.0, *)
#Preview("Fresh") {
    PreviewCatalog.home.make("Fresh")
}

@available(iOS 17.0, *)
#Preview("In progress") {
    PreviewCatalog.home.make("In progress")
}

@available(iOS 17.0, *)
#Preview("Scanning") {
    PreviewCatalog.home.make("Scanning")
}
#endif
