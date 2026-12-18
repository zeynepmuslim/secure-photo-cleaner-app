//
//  EmptyStateView.swift
//  Purgio
//
//  Created by ZeynepMüslim on 13.01.2026.
//

import UIKit

/// The app's empty and finished states. Two shapes:
/// - `configure(icon:iconColor:title:message:…)`: a small centered stack (previews only today).
/// - `configure(hero:title:message:accessory:…)`: the board layout "Empty & finished states":
///   a hero (the done stamp, or a thin symbol), the title and the message centered above an
///   actions column that rests on Home's baseline: an optional accessory, the ink primary
///   button (with an optional slot beside it for the global bin) and a quiet secondary.
///   Hosts pin the view's sides to the safe area and its top and bottom to their view, and
///   pass the tab rail's edge on every layout pass (`update(railEdge:)`).
final class EmptyStateView: UIView {

    /// What sits above the title in the board layout.
    enum Hero: Equatable {
        /// The green done stamp, the same one the month hub shows (`ReviewCapsuleView`).
        case stamp
        /// A thin SF Symbol in gray, for states with nothing to finish.
        case symbol(String)
    }

    private enum Layout {
        static let stampSize = CGSize(width: 40, height: 120)
        static let compactStampSize = CGSize(width: 32, height: 96)
        /// The capsule is narrower than the stamp's box, which leaves room for the check
        static let stampCapsuleRatio: CGFloat = 10 / 12
        static let symbolPointSize: CGFloat = 96
        static let compactSymbolPointSize: CGFloat = 72
        static let titleSize: CGFloat = 26
        static let compactTitleSize: CGFloat = 22
        static let messageSize: CGFloat = 16
        static let secondarySize: CGFloat = 16
        static let heroToTitle: CGFloat = 22
        static let compactHeroToTitle: CGFloat = 12
        static let titleToMessage: CGFloat = 8
        static let compactTitleToMessage: CGFloat = 6
        /// The message group's side inset inside its column
        static let messageInset: CGFloat = 12
        static let messageMaximumWidth: CGFloat = 420
        /// Under this much room for the message group the hero and its gaps shrink (iPhone SE)
        static let regularMessageMinimumHeight: CGFloat = 280
        /// The hero group's least gap under the top of the room (the nav bar)
        static let heroTopClearance: CGFloat = GeneralConstants.EdgePadding.content
        /// The compact flip, then up to three sheds, in one layout pass
        static let maximumFitSteps = 4
        static let messageToActions: CGFloat = 16
        /// Fully open sideways: the hero group and the actions are one centered group
        static let groupMaximumWidth: CGFloat = 440
        static let groupSpacing: CGFloat = 28
        /// Fully open upright: the least room between the hero group and the actions
        static let uprightMessageToActions: CGFloat = 20
        static let modeSpringDuration: TimeInterval = 0.4
        static let modeSpringDamping: CGFloat = 0.75
        static let modeSpringVelocity: CGFloat = 0.8
        static let actionsSpacing: CGFloat = 12
        static let primaryToSlot: CGFloat = 10
        static let primaryFontSize: CGFloat = 16
        static let primaryIconSize: CGFloat = 14
    }

    /// How the board layout is arranged, picked on every layout pass from the iPhone Duo fold.
    enum LayoutMode {
        /// No splitting fold (phones, the cover display, Split View): the hero group centered
        /// above the actions on the baseline.
        case column
        /// Fully open at a vertical fold: one centered group, the hero group over the actions.
        /// The only layout that may cross the fold line, which isn't a gap there.
        case openSideways
        /// Fully open at a horizontal fold: the hero group centered on the whole height, the
        /// actions on the baseline.
        case openUpright
        /// Partly folded at a vertical fold: the hero group in the leading half, the actions in
        /// the trailing half.
        case book
        /// Partly folded at a horizontal fold: the hero group in the raised half, the actions on
        /// the baseline.
        case table

        /// The fold the mode is laid out around; a change of it (rotation, cover ↔ inner) is the
        /// system's transition, not a fold.
        var foldAxis: NSLayoutConstraint.Axis? {
            switch self {
            case .column: return nil
            case .openSideways, .book: return .vertical
            case .openUpright, .table: return .horizontal
            }
        }
    }

    private let iconImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.tintColor = .systemGray
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 20, weight: .semibold)
        label.textColor = .label
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let messageLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 16, weight: .regular)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var actionButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.cornerStyle = .capsule
        config.buttonSize = .medium

        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(handleActionTap), for: .touchUpInside)
        return button
    }()

    private lazy var secondaryButton: UIButton = {
        var config = UIButton.Configuration.tinted()
        config.cornerStyle = .capsule
        config.buttonSize = .medium

        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(handleSecondaryTap), for: .touchUpInside)
        return button
    }()
    
    private let stackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    private var onAction: (() -> Void)?
    private var onSecondaryAction: (() -> Void)?

    // MARK: Board layout

    /// Holds the board layout; its edges follow the safe area and the tab rail.
    private let boardView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isHidden = true
        return view
    }()

    /// The room the message group is centered in.
    private let messageGuide = UILayoutGuide()

    /// Fully open sideways: the hero group and the actions as one centered group.
    private let groupGuide = UILayoutGuide()

    private let messageStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    private let stampView: ReviewStampView = {
        let view = ReviewStampView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.capsuleWidth = Layout.stampSize.width * Layout.stampCapsuleRatio
        // The states sit on `.mainBackground`, so in dark mode the check's border is that surface
        view.checkBorderColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? .mainBackground : ThemeManager.Colors.statusGreen
        }
        return view
    }()

    private let symbolView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.tintColor = .systemGray3
        imageView.isAccessibilityElement = false
        return imageView
    }()

    private let heroTitleLabel: UILabel = {
        let label = UILabel()
        label.font = ThemeManager.Fonts.titleFont(size: Layout.titleSize, weight: .heavy)
        label.textColor = .label
        label.textAlignment = .center
        label.numberOfLines = 0
        label.accessibilityTraits = .header
        label.setContentCompressionResistancePriority(.required, for: .vertical)
        return label
    }()

    private let heroMessageLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: Layout.messageSize, weight: .regular)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 0
        // The last thing to give when a short column runs out of room
        // Never squeezed: a short column sheds accessory content instead
        label.setContentCompressionResistancePriority(.required, for: .vertical)
        return label
    }()

    private let actionsStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = Layout.actionsSpacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    private let accessoryContainer: UIView = {
        let view = UIView()
        view.isHidden = true
        return view
    }()

    private let primaryRow: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        // The primary and the slot are the same height; a secondary standing in for the
        // primary is shorter and centers beside the slot
        stack.alignment = .center
        stack.spacing = Layout.primaryToSlot
        return stack
    }()

    private lazy var primaryButton: DynamicGlassButton = {
        let button = DynamicGlassButton()
        button.addTarget(self, action: #selector(handleActionTap), for: .touchUpInside)
        button.accessibilityIdentifier = "emptyState.primary"
        return button
    }()

    /// Holds the place of the global bin button beside the primary button.
    private let trailingSlotView: UIView = {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.isHidden = true
        return view
    }()

    private lazy var quietButton: UIButton = {
        var config = UIButton.Configuration.plain()
        config.baseForegroundColor = .label
        let button = UIButton(configuration: config)
        button.addTarget(self, action: #selector(handleSecondaryTap), for: .touchUpInside)
        button.accessibilityIdentifier = "emptyState.secondary"
        return button
    }()

    /// Width of the slot beside the primary button (MonthReview's completion puts the global
    /// bin there); nil for none. Read the slot with `trailingSlotFrameInWindow`.
    var trailingSlotWidth: CGFloat? {
        didSet {
            guard trailingSlotWidth != oldValue else { return }
            trailingSlotWidthConstraint?.constant = trailingSlotWidth ?? 0
            trailingSlotView.isHidden = trailingSlotWidth == nil
            updateActionsArrangement()
        }
    }

    /// The slot's frame in window coordinates, laid out first; nil without a slot or a window.
    var trailingSlotFrameInWindow: CGRect? {
        guard hasBuiltBoard, trailingSlotWidth != nil, window != nil, !boardView.isHidden else { return nil }
        layoutIfNeeded()
        let frame = trailingSlotView.convert(trailingSlotView.bounds, to: nil)
        return frame.width > 0 && frame.height > 0 ? frame : nil
    }

    private var hasBuiltBoard = false
    private var hero: Hero = .stamp
    private var isCompactHero = false
    private var primaryTitle: String?
    private var primaryIcon: String?
    private var boardEdges: DuoEdgeConstraints?
    private var appliedMode: LayoutMode?
    private var modeConstraints: [LayoutMode: [NSLayoutConstraint]] = [:]
    private var stampWidthConstraint: NSLayoutConstraint?
    private var stampHeightConstraint: NSLayoutConstraint?
    private var trailingSlotWidthConstraint: NSLayoutConstraint?
    /// Book: distances from this view's leading edge to the fold region's two sides
    private var bookMessageEndConstraint: NSLayoutConstraint?
    private var bookActionsStartConstraint: NSLayoutConstraint?
    /// Table: distances from this view's top edge to the fold region's two sides
    private var tableMessageEndConstraint: NSLayoutConstraint?
    private var tableActionsStartConstraint: NSLayoutConstraint?

    /// Runs when the layout mode changed and the new layout is in place, inside the fold spring
    /// when there is one. A host with a bin slot sends `trailingSlotFrameInWindow` again here, so
    /// the bin moves with the row.
    var onLayoutModeChange: (() -> Void)?

    /// The short column's second step: runs after layout when even the compact hero group
    /// doesn't fit the room above the actions, with the height missing. The host takes content
    /// out of its accessory (fewer "Keep going" rows, then none) so the title and the message
    /// always show and nothing scrolls. Returns whether it took anything out; a host with
    /// nothing left to shed returns false, and the layout stays as it is.
    var onNeedsAccessoryRoom: ((_ deficit: CGFloat) -> Bool)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        addSubview(stackView)
        
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: centerYAnchor),
            stackView.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 40),
            stackView.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -40)
        ])
        
        alpha = 0
    }
    
    func configure(
        icon: String? = nil,
        iconColor: UIColor = .systemGray,
        title: String,
        message: String,
        actionTitle: String? = nil,
        onAction: (() -> Void)? = nil,
        secondaryActionTitle: String? = nil,
        onSecondaryAction: (() -> Void)? = nil
    ) {
        boardView.isHidden = true
        stackView.isHidden = false
        accessibilityElements = nil
        self.onAction = nil
        self.onSecondaryAction = nil
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }

        if let icon = icon {
            iconImageView.image = UIImage(systemName: icon)
            iconImageView.tintColor = iconColor
            stackView.addArrangedSubview(iconImageView)

            NSLayoutConstraint.activate([
                iconImageView.widthAnchor.constraint(equalToConstant: 60),
                iconImageView.heightAnchor.constraint(equalToConstant: 60)
            ])

            stackView.setCustomSpacing(24, after: iconImageView)
        }

        titleLabel.text = title
        stackView.addArrangedSubview(titleLabel)
        stackView.setCustomSpacing(8, after: titleLabel)

        messageLabel.text = message
        stackView.addArrangedSubview(messageLabel)

        if let actionTitle = actionTitle, onAction != nil {
            var config = actionButton.configuration ?? UIButton.Configuration.filled()
            config.title = actionTitle
            actionButton.configuration = config

            self.onAction = onAction

            stackView.setCustomSpacing(24, after: messageLabel)
            stackView.addArrangedSubview(actionButton)
        }

        if let secondaryTitle = secondaryActionTitle, onSecondaryAction != nil {
            var config = secondaryButton.configuration ?? UIButton.Configuration.tinted()
            config.title = secondaryTitle
            secondaryButton.configuration = config

            self.onSecondaryAction = onSecondaryAction

            stackView.setCustomSpacing(12, after: actionButton)
            stackView.addArrangedSubview(secondaryButton)
        }
    }

    // MARK: - Board layout

    /// The board layout: hero, title and message centered above the actions column.
    /// - Parameters:
    ///   - accessory: a view pinned above the buttons, full width (the "Keep going" list, a
    ///     summary card). The view owns its height.
    ///   - actionIcon: an SF Symbol before the primary button's title.
    func configure(
        hero: Hero,
        title: String,
        message: String,
        accessory: UIView? = nil,
        actionTitle: String? = nil,
        actionIcon: String? = nil,
        onAction: (() -> Void)? = nil,
        secondaryTitle: String? = nil,
        onSecondary: (() -> Void)? = nil
    ) {
        buildBoardIfNeeded()
        stackView.isHidden = true
        boardView.isHidden = false

        self.hero = hero
        stampView.isHidden = hero != .stamp
        symbolView.isHidden = hero == .stamp
        applyHeroSize()

        heroTitleLabel.text = title
        heroMessageLabel.text = message
        // Each state sets its own shedding after configuring
        onNeedsAccessoryRoom = nil

        accessoryContainer.subviews.forEach { $0.removeFromSuperview() }
        accessoryContainer.isHidden = accessory == nil
        if let accessory {
            accessory.translatesAutoresizingMaskIntoConstraints = false
            accessoryContainer.addSubview(accessory)
            NSLayoutConstraint.activate([
                accessory.topAnchor.constraint(equalTo: accessoryContainer.topAnchor),
                accessory.leadingAnchor.constraint(equalTo: accessoryContainer.leadingAnchor),
                accessory.trailingAnchor.constraint(equalTo: accessoryContainer.trailingAnchor),
                accessory.bottomAnchor.constraint(equalTo: accessoryContainer.bottomAnchor)
            ])
        }

        let showsPrimary = actionTitle != nil && onAction != nil
        self.onAction = showsPrimary ? onAction : nil
        primaryTitle = showsPrimary ? actionTitle : nil
        primaryIcon = showsPrimary ? actionIcon : nil
        primaryButton.isHidden = !showsPrimary
        applyPrimaryButtonStyle()

        let showsSecondary = secondaryTitle != nil && onSecondary != nil
        onSecondaryAction = showsSecondary ? onSecondary : nil
        quietButton.isHidden = !showsSecondary
        if let secondaryTitle, showsSecondary {
            var config = quietButton.configuration ?? UIButton.Configuration.plain()
            var attributed = AttributedString(secondaryTitle)
            attributed.font = .systemFont(ofSize: Layout.secondarySize, weight: .semibold)
            config.attributedTitle = attributed
            quietButton.configuration = config
        }
        updateActionsArrangement()

        accessibilityElements = [heroTitleLabel, heroMessageLabel, accessoryContainer, primaryButton, quietButton]
        setNeedsLayout()
    }

    /// The tab rail's edge in the host's view, on every layout pass
    /// (`DuoLayout.railEdge(tabBarController, in: view)`).
    func update(railEdge: DuoLayout.RailEdge?) {
        boardEdges?.update(railEdge: railEdge)
    }

    /// Where the secondary sits. Normally it is its own row under the primary's; with a slot
    /// and no primary (SimilarPhotos' finished state in a complete month) it takes the
    /// primary's place beside the slot, so the bin still has a row to sit in.
    private func updateActionsArrangement() {
        guard hasBuiltBoard else { return }
        let showsPrimary = onAction != nil
        let showsSecondary = onSecondaryAction != nil
        let secondaryInRow = !showsPrimary && showsSecondary && trailingSlotWidth != nil

        if secondaryInRow, quietButton.superview !== primaryRow {
            actionsStack.removeArrangedSubview(quietButton)
            quietButton.removeFromSuperview()
            primaryRow.insertArrangedSubview(quietButton, at: 0)
        } else if !secondaryInRow, quietButton.superview !== actionsStack {
            primaryRow.removeArrangedSubview(quietButton)
            quietButton.removeFromSuperview()
            actionsStack.addArrangedSubview(quietButton)
        }
        primaryRow.isHidden = !(showsPrimary || secondaryInRow)
        // The secondary is its own 44pt row, so it needs no gap above it
        actionsStack.setCustomSpacing(
            showsSecondary && !secondaryInRow ? 0 : Layout.actionsSpacing, after: primaryRow)
    }

    private func buildBoardIfNeeded() {
        guard !hasBuiltBoard else { return }
        hasBuiltBoard = true

        addSubview(boardView)
        boardView.addLayoutGuide(messageGuide)
        boardView.addLayoutGuide(groupGuide)
        boardView.addSubview(messageStack)
        boardView.addSubview(actionsStack)

        [stampView, symbolView, heroTitleLabel, heroMessageLabel].forEach { messageStack.addArrangedSubview($0) }
        primaryRow.addArrangedSubview(primaryButton)
        primaryRow.addArrangedSubview(trailingSlotView)
        [accessoryContainer, primaryRow, quietButton].forEach { actionsStack.addArrangedSubview($0) }

        // The bottom row rests on Home's baseline, also on the vertical rail
        let edges = DuoEdgeConstraints(
            item: boardView, in: self,
            standardLeading: GeneralConstants.EdgePadding.content,
            standardTrailing: GeneralConstants.EdgePadding.content,
            standardBottom: GeneralConstants.Spacer.buttonBottom)
        boardEdges = edges

        let stampWidth = stampView.widthAnchor.constraint(equalToConstant: Layout.stampSize.width)
        let stampHeight = stampView.heightAnchor.constraint(equalToConstant: Layout.stampSize.height)
        stampWidthConstraint = stampWidth
        stampHeightConstraint = stampHeight
        let slotWidth = trailingSlotView.widthAnchor.constraint(equalToConstant: trailingSlotWidth ?? 0)
        trailingSlotWidthConstraint = slotWidth

        let widthCap = messageStack.widthAnchor.constraint(lessThanOrEqualToConstant: Layout.messageMaximumWidth)

        // The hero keeps a gap under the bar. Just below required, so a hero group that doesn't
        // fit yet (before the host sheds) breaks only this, never the required labels.
        let heroTopClearance = messageStack.topAnchor.constraint(
            greaterThanOrEqualTo: messageGuide.topAnchor, constant: Layout.heroTopClearance)
        heroTopClearance.priority = UILayoutPriority(rawValue: UILayoutPriority.required.rawValue - 1)

        // The actions column hugs its content in every mode. An accessory that can grow (a month
        // card's row only centers its content) otherwise filled the room the table pose leaves
        // between the fold and the baseline.
        let actionsHug = actionsStack.heightAnchor.constraint(equalToConstant: 0)
        actionsHug.priority = .fittingSizeLevel

        NSLayoutConstraint.activate(edges.initialConstraints + [
            actionsHug,
            boardView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor),

            messageStack.centerXAnchor.constraint(equalTo: messageGuide.centerXAnchor),
            heroTopClearance,
            messageStack.bottomAnchor.constraint(lessThanOrEqualTo: messageGuide.bottomAnchor),
            messageStack.leadingAnchor.constraint(
                greaterThanOrEqualTo: messageGuide.leadingAnchor, constant: Layout.messageInset),
            messageStack.trailingAnchor.constraint(
                lessThanOrEqualTo: messageGuide.trailingAnchor, constant: -Layout.messageInset),
            widthCap,

            stampWidth,
            stampHeight,
            slotWidth,
            trailingSlotView.heightAnchor.constraint(equalToConstant: GeneralConstants.ButtonSize.large),
            primaryButton.heightAnchor.constraint(equalToConstant: GeneralConstants.ButtonSize.large),
            quietButton.heightAnchor.constraint(equalToConstant: GeneralConstants.ButtonSize.medium)
        ])

        // Each mode has its own centering constraint, so a set never shares one with another
        func centeredInRoom() -> NSLayoutConstraint {
            let constraint = messageStack.centerYAnchor.constraint(equalTo: messageGuide.centerYAnchor)
            constraint.priority = .defaultHigh
            return constraint
        }

        // One column: the hero group centered above the actions
        modeConstraints[.column] = [
            messageGuide.topAnchor.constraint(equalTo: boardView.topAnchor),
            messageGuide.leadingAnchor.constraint(equalTo: boardView.leadingAnchor),
            messageGuide.trailingAnchor.constraint(equalTo: boardView.trailingAnchor),
            messageGuide.bottomAnchor.constraint(equalTo: actionsStack.topAnchor, constant: -Layout.messageToActions),
            centeredInRoom(),
            actionsStack.leadingAnchor.constraint(equalTo: boardView.leadingAnchor),
            actionsStack.trailingAnchor.constraint(equalTo: boardView.trailingAnchor),
            actionsStack.bottomAnchor.constraint(equalTo: boardView.bottomAnchor)
        ]

        // Fully open sideways: one group, the hero group right above the actions, centered in
        // the content area. The room hugs the hero group, so the two sit 28pt apart.
        let groupWidth = groupGuide.widthAnchor.constraint(equalToConstant: Layout.groupMaximumWidth)
        groupWidth.priority = .defaultHigh
        modeConstraints[.openSideways] = [
            groupWidth,
            groupGuide.widthAnchor.constraint(lessThanOrEqualTo: boardView.widthAnchor),
            groupGuide.centerXAnchor.constraint(equalTo: boardView.centerXAnchor),
            groupGuide.centerYAnchor.constraint(equalTo: boardView.centerYAnchor),
            groupGuide.topAnchor.constraint(greaterThanOrEqualTo: boardView.topAnchor),
            groupGuide.bottomAnchor.constraint(lessThanOrEqualTo: boardView.bottomAnchor),
            messageGuide.topAnchor.constraint(equalTo: groupGuide.topAnchor),
            messageGuide.leadingAnchor.constraint(equalTo: groupGuide.leadingAnchor),
            messageGuide.trailingAnchor.constraint(equalTo: groupGuide.trailingAnchor),
            messageGuide.bottomAnchor.constraint(equalTo: actionsStack.topAnchor, constant: -Layout.groupSpacing),
            messageStack.topAnchor.constraint(equalTo: messageGuide.topAnchor),
            messageStack.bottomAnchor.constraint(equalTo: messageGuide.bottomAnchor),
            actionsStack.leadingAnchor.constraint(equalTo: groupGuide.leadingAnchor),
            actionsStack.trailingAnchor.constraint(equalTo: groupGuide.trailingAnchor),
            actionsStack.bottomAnchor.constraint(equalTo: groupGuide.bottomAnchor)
        ]

        // Fully open upright: the hero group centers in the room the actions leave above them,
        // not on the device, so a tall actions column never crowds it
        // Just below the message's compression resistance: with a very tall actions column the
        // group rests on it whole instead of centering and squeezing its message out
        let centeredInUprightRoom = messageStack.centerYAnchor.constraint(equalTo: messageGuide.centerYAnchor)
        centeredInUprightRoom.priority = UILayoutPriority(rawValue: UILayoutPriority.defaultHigh.rawValue - 1)
        modeConstraints[.openUpright] = [
            messageGuide.topAnchor.constraint(equalTo: boardView.topAnchor),
            messageGuide.leadingAnchor.constraint(equalTo: boardView.leadingAnchor),
            messageGuide.trailingAnchor.constraint(equalTo: boardView.trailingAnchor),
            messageGuide.bottomAnchor.constraint(
                equalTo: actionsStack.topAnchor, constant: -Layout.uprightMessageToActions),
            centeredInUprightRoom,
            actionsStack.leadingAnchor.constraint(equalTo: boardView.leadingAnchor),
            actionsStack.trailingAnchor.constraint(equalTo: boardView.trailingAnchor),
            actionsStack.bottomAnchor.constraint(equalTo: boardView.bottomAnchor)
        ]

        // Book: the hero group before the fold, the actions after it
        let messageEndsBeforeFold = messageGuide.trailingAnchor.constraint(equalTo: leadingAnchor)
        let actionsStartAfterFold = actionsStack.leadingAnchor.constraint(equalTo: leadingAnchor)
        bookMessageEndConstraint = messageEndsBeforeFold
        bookActionsStartConstraint = actionsStartAfterFold
        modeConstraints[.book] = [
            messageGuide.topAnchor.constraint(equalTo: boardView.topAnchor),
            messageGuide.bottomAnchor.constraint(equalTo: boardView.bottomAnchor),
            messageGuide.leadingAnchor.constraint(equalTo: boardView.leadingAnchor),
            messageEndsBeforeFold,
            centeredInRoom(),
            actionsStartAfterFold,
            actionsStack.trailingAnchor.constraint(equalTo: boardView.trailingAnchor),
            // Each half centers its own group, so the two read as one row across the fold
            // (pinned to the baseline, the actions left their half empty above them)
            actionsStack.centerYAnchor.constraint(equalTo: messageGuide.centerYAnchor),
            actionsStack.topAnchor.constraint(greaterThanOrEqualTo: boardView.topAnchor),
            actionsStack.bottomAnchor.constraint(lessThanOrEqualTo: boardView.bottomAnchor)
        ]

        // Table: the hero group centered in the raised half, the actions on the baseline
        let messageEndsAboveFold = messageGuide.bottomAnchor.constraint(equalTo: topAnchor)
        let actionsStartBelowFold = actionsStack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor)
        tableMessageEndConstraint = messageEndsAboveFold
        tableActionsStartConstraint = actionsStartBelowFold
        modeConstraints[.table] = [
            messageGuide.topAnchor.constraint(equalTo: boardView.topAnchor),
            messageGuide.leadingAnchor.constraint(equalTo: boardView.leadingAnchor),
            messageGuide.trailingAnchor.constraint(equalTo: boardView.trailingAnchor),
            messageEndsAboveFold,
            centeredInRoom(),
            actionsStartBelowFold,
            actionsStack.leadingAnchor.constraint(equalTo: boardView.leadingAnchor),
            actionsStack.trailingAnchor.constraint(equalTo: boardView.trailingAnchor),
            actionsStack.bottomAnchor.constraint(equalTo: boardView.bottomAnchor)
        ]

        // The fold is read on the first layout pass; until then the column holds the layout
        NSLayoutConstraint.activate(modeConstraints[.column] ?? [])

        if #available(iOS 17.0, *) {
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: EmptyStateView, _: UITraitCollection) in
                self.applyPrimaryButtonStyle()
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        // iOS 17+ uses registerForTraitChanges
        if #available(iOS 17.0, *) { return }
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyPrimaryButtonStyle()
        }
    }

    override func layoutSubviews() {
        if hasBuiltBoard, !boardView.isHidden {
            updateLayoutMode()
        }
        super.layoutSubviews()
        guard hasBuiltBoard, !boardView.isHidden else { return }
        // Compacting and shedding settle within this pass: a later pass isn't guaranteed when
        // nothing else changes size, so each step lays out again here before the next measure
        var steps = 0
        while steps < Layout.maximumFitSteps, fitHeroToRoom() {
            steps += 1
            boardView.updateConstraintsIfNeeded()
            super.layoutSubviews()
            boardView.layoutIfNeeded()
        }
    }

    /// The mode for what this view sees right now, and the fold it's laid out around.
    private func currentMode() -> (mode: LayoutMode, fold: CGRect?) {
        let fold = FoldRegion.splittingFold(in: self)
        let mode = Self.mode(
            splittingFold: fold, isFolded: fold != nil && FoldRegion.activeFold(in: self) != nil,
            horizontalSizeClass: traitCollection.horizontalSizeClass)
        return (mode, mode == .column ? nil : fold)
    }

    /// The layout mode for a splitting fold (or none), whether the device is partly folded, and
    /// the view's horizontal size class.
    static func mode(
        splittingFold fold: CGRect?, isFolded: Bool, horizontalSizeClass: UIUserInterfaceSizeClass
    ) -> LayoutMode {
        guard let fold = fold else { return .column }
        if fold.height > fold.width {
            return isFolded ? .book : .openSideways
        }
        // A horizontal fold only splits the inner display (regular width)
        guard horizontalSizeClass == .regular else { return .column }
        return isFolded ? .table : .openUpright
    }

    /// Picks the mode on every layout pass and swaps its constraint set only when it changes.
    /// Folding and unfolding (open sideways ↔ book, open upright ↔ table) spring the hero group
    /// and the actions to their new places, each as one piece; a change of axis (rotation,
    /// cover ↔ inner display) is the system's own transition and isn't animated here.
    private func updateLayoutMode() {
        let (mode, fold) = currentMode()
        // The fold region moves while the hinge does; its distances follow on every pass
        if let fold {
            updateFoldConstants(for: mode, fold: fold)
        }
        guard mode != appliedMode else { return }

        let previous = appliedMode
        let animated = previous != nil && window != nil
        let crossesAxis = previous?.foldAxis != mode.foldAxis
        appliedMode = mode
        NSLayoutConstraint.deactivate(modeConstraints.values.flatMap { $0 }.filter { $0.isActive })
        NSLayoutConstraint.activate(modeConstraints[mode] ?? [])

        if !animated || crossesAxis {
            UIView.performWithoutAnimation {
                layoutIfNeeded()
                onLayoutModeChange?()
            }
        } else {
            UIView.animate(
                withDuration: Layout.modeSpringDuration, delay: 0,
                usingSpringWithDamping: Layout.modeSpringDamping,
                initialSpringVelocity: Layout.modeSpringVelocity,
                options: [.beginFromCurrentState, .allowUserInteraction]
            ) {
                self.layoutIfNeeded()
                self.onLayoutModeChange?()
            }
        }
    }

    /// Nothing tappable goes on the fold while the device is partly folded: both groups clear
    /// the whole fold region.
    private func updateFoldConstants(for mode: LayoutMode, fold: CGRect) {
        switch mode {
        case .book:
            // The fold is in physical coordinates; the constraints measure from leading
            let isRightToLeft = effectiveUserInterfaceLayoutDirection == .rightToLeft
            let start = isRightToLeft ? bounds.width - fold.maxX : fold.minX
            setConstant(start, of: bookMessageEndConstraint)
            setConstant(start + fold.width, of: bookActionsStartConstraint)
        case .table:
            setConstant(fold.minY - GeneralConstants.Spacer.foldGap, of: tableMessageEndConstraint)
            setConstant(fold.maxY + GeneralConstants.Spacer.foldGap, of: tableActionsStartConstraint)
        case .column, .openSideways, .openUpright:
            break
        }
    }

    private func setConstant(_ constant: CGFloat, of constraint: NSLayoutConstraint?) {
        guard let constraint, constraint.constant != constant else { return }
        constraint.constant = constant
    }

    /// A short column (iPhone SE, the cover display) keeps the order and scrolls nothing: the
    /// hero and its gaps shrink, then the host sheds accessory content until the title and the
    /// whole message fit. Decided after layout from the room the hero group has, which doesn't
    /// depend on the hero's own size, and never animated. Runs one step and returns whether it
    /// changed anything, so `layoutSubviews` can lay out again in the same pass.
    private func fitHeroToRoom() -> Bool {
        let room: CGFloat
        let available: CGFloat
        if appliedMode == .openSideways {
            // The room hugs the hero group there, so measure what the actions leave of the board
            room = boardView.bounds.height - actionsStack.bounds.height - Layout.groupSpacing
            available = room
        } else {
            room = messageGuide.layoutFrame.height
            // The hero group keeps its gap under the bar
            available = room - Layout.heroTopClearance
        }
        guard room > 0 else { return false }
        let isCompact = room < Layout.regularMessageMinimumHeight
        guard isCompact == isCompactHero else {
            isCompactHero = isCompact
            applyHeroSize()
            return true
        }
        guard isCompactHero, let onNeedsAccessoryRoom, !accessoryContainer.isHidden else { return false }
        // What the hero group needs at the room's width, message included. Measured from the
        // labels themselves, never the laid-out stack, which may already be squeezed.
        let width = min(
            Layout.messageMaximumWidth, messageGuide.layoutFrame.width - 2 * Layout.messageInset)
        guard width > 0 else { return false }
        let deficit = ceil(requiredHeroHeight(forWidth: width) - available)
        guard deficit > 0, onNeedsAccessoryRoom(deficit) else { return false }
        // An accessory the host hid entirely leaves the column
        if accessoryContainer.subviews.allSatisfy(\.isHidden) {
            accessoryContainer.isHidden = true
        }
        return true
    }

    /// The hero group's height at `width`: the hero, the title and the whole message, with the
    /// gaps between them.
    private func requiredHeroHeight(forWidth width: CGFloat) -> CGFloat {
        let fitting = CGSize(width: width, height: .greatestFiniteMagnitude)
        let heroView: UIView = hero == .stamp ? stampView : symbolView
        let heroHeight = hero == .stamp
            ? (stampHeightConstraint?.constant ?? Layout.stampSize.height)
            : symbolView.intrinsicContentSize.height
        return heroHeight
            + messageStack.customSpacing(after: heroView)
            + ceil(heroTitleLabel.sizeThatFits(fitting).height)
            + messageStack.customSpacing(after: heroTitleLabel)
            + ceil(heroMessageLabel.sizeThatFits(fitting).height)
    }

    private func applyHeroSize() {
        let stampSize = isCompactHero ? Layout.compactStampSize : Layout.stampSize
        stampWidthConstraint?.constant = stampSize.width
        stampHeightConstraint?.constant = stampSize.height
        stampView.capsuleWidth = stampSize.width * Layout.stampCapsuleRatio
        if case .symbol(let name) = hero {
            let config = UIImage.SymbolConfiguration(
                pointSize: isCompactHero ? Layout.compactSymbolPointSize : Layout.symbolPointSize, weight: .thin)
            symbolView.image = UIImage(systemName: name, withConfiguration: config)
        }
        heroTitleLabel.font = ThemeManager.Fonts.titleFont(
            size: isCompactHero ? Layout.compactTitleSize : Layout.titleSize, weight: .heavy)
        let heroView: UIView = hero == .stamp ? stampView : symbolView
        messageStack.setCustomSpacing(isCompactHero ? Layout.compactHeroToTitle : Layout.heroToTitle, after: heroView)
        messageStack.setCustomSpacing(
            isCompactHero ? Layout.compactTitleToMessage : Layout.titleToMessage, after: heroTitleLabel)
    }

    /// An ink pill, as the month hub's Continue: the colors are resolved for the current
    /// appearance, because the glass doesn't keep a dynamic title color legible.
    private func applyPrimaryButtonStyle() {
        guard hasBuiltBoard, let primaryTitle else { return }
        primaryButton.configure(
            title: primaryTitle,
            systemImage: primaryIcon,
            style: .prominent,
            backgroundColor: UIColor.label.resolvedColor(with: traitCollection),
            foregroundColor: UIColor.systemBackground.resolvedColor(with: traitCollection),
            fontSize: Layout.primaryFontSize,
            fontWeight: .bold,
            iconSize: Layout.primaryIconSize,
            iconWeight: .bold)
    }
    
    @objc private func handleActionTap() {
        onAction?()
    }

    @objc private func handleSecondaryTap() {
        onSecondaryAction?()
    }
    
    func show(animated: Bool = true) {
        guard animated else {
            alpha = 1
            return
        }
        
        UIView.animate(withDuration: 0.3, delay: 0, options: .curveEaseOut) {
            self.alpha = 1
        }
    }
    
    func hide(animated: Bool = true) {
        guard animated else {
            alpha = 0
            return
        }

        UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseIn) {
            self.alpha = 0
        } completion: { _ in
            self.removeFromSuperview()
        }
    }
}

// MARK: - Previews

#if DEBUG
@available(iOS 17.0, *)
#Preview("Stamp and buttons") {
    PreviewCatalog.emptyStateView.make("Stamp and buttons")
}

@available(iOS 17.0, *)
#Preview("Symbol") {
    PreviewCatalog.emptyStateView.make("Symbol")
}

@available(iOS 17.0, *)
#Preview("With accessory") {
    PreviewCatalog.emptyStateView.make("With accessory")
}

@available(iOS 17.0, *)
#Preview("Legacy stack") {
    PreviewCatalog.emptyStateView.make("Legacy stack")
}

@available(iOS 17.0, *)
#Preview("Short column", traits: .fixedLayout(width: 375, height: 667)) {
    PreviewCatalog.emptyStateView.make("Symbol")
}
#endif
