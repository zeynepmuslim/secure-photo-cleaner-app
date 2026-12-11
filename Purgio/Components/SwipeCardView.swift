//
//  SwipeCardView.swift
//  Purgio
//
//  Created by ZeynepMüslim on 4.01.2026.
//

import UIKit

private enum Strings {
    static let enableInternetAccess = NSLocalizedString("swipeCard.enableInternetAccess", comment: "Enable internet access button")
    static let lowQuality = NSLocalizedString("swipeCard.lowQuality", comment: "Low quality badge label")
    // Separate photo and video strings: in some languages the rest of the sentence agrees with the noun.
    static func iCloudNotDownloaded(mediaType: MediaType) -> String {
        switch mediaType {
        case .photo:
            return NSLocalizedString("swipeCard.iCloudNotDownloadedPhoto", comment: "Title on an iCloud photo that isn't downloaded")
        case .video:
            return NSLocalizedString("swipeCard.iCloudNotDownloadedVideo", comment: "Title on an iCloud video that isn't downloaded")
        }
    }
    static func iCloudSubtitle(mediaType: MediaType) -> String {
        switch mediaType {
        case .photo:
            return NSLocalizedString("swipeCard.iCloudSubtitlePhoto", comment: "An iCloud photo that needs internet access to download")
        case .video:
            return NSLocalizedString("swipeCard.iCloudSubtitleVideo", comment: "An iCloud video that needs internet access to download")
        }
    }
    static func contentUnavailableTitle(mediaType: MediaType) -> String {
        switch mediaType {
        case .photo:
            return NSLocalizedString("swipeCard.unavailableTitlePhoto", comment: "Title on a photo that can't be displayed")
        case .video:
            return NSLocalizedString("swipeCard.unavailableTitleVideo", comment: "Title on a video that can't be displayed")
        }
    }
    static func contentUnavailableSubtitle(mediaType: MediaType) -> String {
        switch mediaType {
        case .photo:
            return NSLocalizedString("swipeCard.unavailableSubtitlePhoto", comment: "A photo that can't be displayed")
        case .video:
            return NSLocalizedString("swipeCard.unavailableSubtitleVideo", comment: "A video that can't be displayed")
        }
    }
}

final class SwipeCardView: UIView {

    enum PlaceholderState {
        case none
        case iCloudUnavailable
        case contentUnavailable
    }

    var hasImage: Bool {
        return imageView.image != nil
    }

    var onPlaceholderTap: (() -> Void)?
    var onICloudBadgeTap: (() -> Void)?
    var onEnableInternetTap: (() -> Void)?
    var assetIdentifier: String?
    var mediaType: MediaType = .photo
    /// Width / height of the asset shown, so a layout can hug it (iPhone Duo sideways).
    var contentAspectRatio: CGFloat?
    private weak var embeddedVideoLayer: CALayer?

    enum InfoChipPlacement {
        case topLeading
        case bottomLeading
    }

    private enum InfoChipLayout {
        static let height: CGFloat = 26
        /// From the card's edges, the same inset as the other badges.
        static let edgeInset: CGFloat = 12
        static let horizontalPadding: CGFloat = 12
        static let spacing: CGFloat = 6
    }

    private var infoChipTopConstraint: NSLayoutConstraint?
    private var infoChipBottomConstraint: NSLayoutConstraint?
    private var infoChipLeadingToCardConstraint: NSLayoutConstraint?
    private var infoChipLeadingToICloudConstraint: NSLayoutConstraint?
    private var infoChipPlacement: InfoChipPlacement = .bottomLeading
    /// Only the top card of a stack shows its chip.
    var showsInfoChip = true {
        didSet { updateInfoChipVisibility() }
    }

    private let backgroundImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 16
        imageView.layer.cornerCurve = .continuous
        return imageView
    }()

    private let blurOverlay: UIVisualEffectView = {
        let view = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = 16
        view.layer.cornerCurve = .continuous
        view.layer.masksToBounds = true
        return view
    }()

    let imageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 16
        imageView.layer.cornerCurve = .continuous
        return imageView
    }()

    private let overlayView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .black
        view.alpha = 0
        view.layer.cornerRadius = 16
        view.layer.cornerCurve = .continuous
        return view
    }()

    private let placeholderContainer: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .reviewCardBackground
        view.layer.cornerRadius = 16
        view.layer.cornerCurve = .continuous
        view.isHidden = true
        view.isUserInteractionEnabled = true
        return view
    }()

    private let placeholderIcon: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = UIImage(systemName: "icloud.slash")
        imageView.tintColor = .white
        imageView.contentMode = .scaleAspectFit
        return imageView
    }()

    private let placeholderTitleLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 16, weight: .semibold)
        label.textColor = .white
        label.textAlignment = .center
        return label
    }()

    private let placeholderSubtitleLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = UIColor.white.withAlphaComponent(0.85)
        label.numberOfLines = 0
        label.textAlignment = .center
        return label
    }()

    private lazy var enableInternetButton: DynamicGlassButton = {
        let button = DynamicGlassButton()
        button.configure(
            title: Strings.enableInternetAccess,
            systemImage: "network",
            style: .prominent,
            backgroundColor: .systemBlue,
            fontSize: 14,
            fontWeight: .semibold,
            iconSize: 14,
            contentInsets: NSDirectionalEdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 14)
        )
        button.addTarget(self, action: #selector(handleEnableInternetTap), for: .touchUpInside)
        return button
    }()

    private let placeholderStack: UIStackView = {
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 12
        stack.alignment = .center
        return stack
    }()

    private let sizeBadgeContainer: UIVisualEffectView = {
        let view = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = 12
        view.layer.cornerCurve = .continuous
        view.layer.masksToBounds = true
        view.alpha = 0
        return view
    }()

    private let sizeLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        label.textColor = .white
        label.textAlignment = .center
        return label
    }()

    private let iCloudBadgeContainer: UIVisualEffectView = {
        let view = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = 16
        view.layer.cornerCurve = .continuous
        view.layer.masksToBounds = true
        view.alpha = 0
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }()

    private let iCloudIcon: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = UIImage(systemName: "icloud")
        imageView.tintColor = .white
        imageView.contentMode = .scaleAspectFit
        return imageView
    }()

    private let iCloudLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = Strings.lowQuality
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textColor = .white
        return label
    }()

    private let infoChipContainer: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        view.layer.cornerRadius = InfoChipLayout.height / 2
        view.layer.cornerCurve = .continuous
        view.isUserInteractionEnabled = false
        view.isHidden = true
        return view
    }()

    private let infoChipIcon: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.tintColor = .white
        imageView.contentMode = .scaleAspectFit
        imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        return imageView
    }()

    private let infoChipLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        label.textColor = .white
        return label
    }()

    private lazy var infoChipStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [infoChipIcon, infoChipLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.spacing = InfoChipLayout.spacing
        stack.alignment = .center
        return stack
    }()

    private lazy var iCloudStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [iCloudIcon, iCloudLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.spacing = 4
        stack.alignment = .center
        return stack
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        setupConstraint()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {

        backgroundColor = .reviewCardBackground
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.15
        layer.shadowOffset = CGSize(width: 0, height: 4)
        layer.shadowRadius = 8

        placeholderStack.addArrangedSubview(placeholderIcon)
        placeholderStack.addArrangedSubview(placeholderTitleLabel)
        placeholderStack.addArrangedSubview(placeholderSubtitleLabel)
        placeholderStack.addArrangedSubview(enableInternetButton)

        let placeholderTap = UITapGestureRecognizer(target: self, action: #selector(handlePlaceholderTap))
        placeholderContainer.addGestureRecognizer(placeholderTap)

        let iCloudBadgeTap = UITapGestureRecognizer(target: self, action: #selector(handleICloudBadgeTap))
        iCloudBadgeContainer.addGestureRecognizer(iCloudBadgeTap)
        iCloudBadgeContainer.isUserInteractionEnabled = true

        addSubview(backgroundImageView)
        addSubview(blurOverlay)
        addSubview(imageView)
        addSubview(overlayView)

        addSubview(placeholderContainer)
        placeholderContainer.addSubview(placeholderStack)

        sizeBadgeContainer.contentView.addSubview(sizeLabel)
        addSubview(sizeBadgeContainer)

        iCloudBadgeContainer.contentView.addSubview(iCloudStack)
        addSubview(iCloudBadgeContainer)

        infoChipContainer.addSubview(infoChipStack)
        addSubview(infoChipContainer)
    }

    private func setupConstraint() {
        let iCloudTopConstraint = iCloudBadgeContainer.topAnchor.constraint(equalTo: topAnchor, constant: 12)
        iCloudTopConstraint.priority = .defaultHigh

        let iCloudLeadingConstraint = iCloudBadgeContainer.leadingAnchor.constraint(
            equalTo: leadingAnchor, constant: 12)
        iCloudLeadingConstraint.priority = .defaultHigh

        NSLayoutConstraint.activate([
            backgroundImageView.topAnchor.constraint(equalTo: topAnchor),
            backgroundImageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundImageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            backgroundImageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            blurOverlay.topAnchor.constraint(equalTo: topAnchor),
            blurOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurOverlay.bottomAnchor.constraint(equalTo: bottomAnchor),

            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            overlayView.topAnchor.constraint(equalTo: topAnchor),
            overlayView.leadingAnchor.constraint(equalTo: leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: trailingAnchor),
            overlayView.bottomAnchor.constraint(equalTo: bottomAnchor),

            placeholderContainer.topAnchor.constraint(equalTo: topAnchor),
            placeholderContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            placeholderContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            placeholderContainer.bottomAnchor.constraint(equalTo: bottomAnchor),

            placeholderIcon.widthAnchor.constraint(equalToConstant: 36),
            placeholderIcon.heightAnchor.constraint(equalToConstant: 36),
            placeholderStack.centerXAnchor.constraint(equalTo: placeholderContainer.centerXAnchor),
            placeholderStack.centerYAnchor.constraint(equalTo: placeholderContainer.centerYAnchor),
            placeholderStack.leadingAnchor.constraint(
                greaterThanOrEqualTo: placeholderContainer.leadingAnchor, constant: 24),
            placeholderStack.trailingAnchor.constraint(
                lessThanOrEqualTo: placeholderContainer.trailingAnchor, constant: -24),

            sizeBadgeContainer.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            sizeBadgeContainer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            sizeBadgeContainer.heightAnchor.constraint(equalToConstant: 24),
            sizeBadgeContainer.widthAnchor.constraint(greaterThanOrEqualToConstant: 50),
            sizeLabel.leadingAnchor.constraint(equalTo: sizeBadgeContainer.contentView.leadingAnchor, constant: 8),
            sizeLabel.trailingAnchor.constraint(equalTo: sizeBadgeContainer.contentView.trailingAnchor, constant: -8),
            sizeLabel.centerYAnchor.constraint(equalTo: sizeBadgeContainer.contentView.centerYAnchor),

            iCloudIcon.widthAnchor.constraint(equalToConstant: 18),
            iCloudIcon.heightAnchor.constraint(equalToConstant: 18),
            iCloudStack.leadingAnchor.constraint(equalTo: iCloudBadgeContainer.contentView.leadingAnchor, constant: 8),
            iCloudStack.trailingAnchor.constraint(
                equalTo: iCloudBadgeContainer.contentView.trailingAnchor, constant: -8),
            iCloudStack.centerYAnchor.constraint(equalTo: iCloudBadgeContainer.contentView.centerYAnchor),
            iCloudTopConstraint,
            iCloudLeadingConstraint,
            iCloudBadgeContainer.heightAnchor.constraint(equalToConstant: 32),
            iCloudBadgeContainer.widthAnchor.constraint(greaterThanOrEqualToConstant: 50),

            infoChipContainer.heightAnchor.constraint(equalToConstant: InfoChipLayout.height),
            infoChipContainer.trailingAnchor.constraint(
                lessThanOrEqualTo: trailingAnchor, constant: -InfoChipLayout.edgeInset),
            infoChipStack.leadingAnchor.constraint(
                equalTo: infoChipContainer.leadingAnchor, constant: InfoChipLayout.horizontalPadding),
            infoChipStack.trailingAnchor.constraint(
                equalTo: infoChipContainer.trailingAnchor, constant: -InfoChipLayout.horizontalPadding),
            infoChipStack.centerYAnchor.constraint(equalTo: infoChipContainer.centerYAnchor)
        ])

        let edgeInset = InfoChipLayout.edgeInset
        infoChipTopConstraint = infoChipContainer.topAnchor.constraint(equalTo: topAnchor, constant: edgeInset)
        infoChipBottomConstraint = infoChipContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -edgeInset)
        infoChipLeadingToCardConstraint = infoChipContainer.leadingAnchor.constraint(
            equalTo: leadingAnchor, constant: edgeInset)
        infoChipLeadingToICloudConstraint = infoChipContainer.leadingAnchor.constraint(
            equalTo: iCloudBadgeContainer.trailingAnchor, constant: InfoChipLayout.spacing)
        infoChipBottomConstraint?.isActive = true
        infoChipLeadingToCardConstraint?.isActive = true
    }

    // MARK: - Info Chip

    /// A small chip inside the card (date · size). Nil text hides it.
    func configureInfoChip(text: String?, systemImage: String? = nil, placement: InfoChipPlacement) {
        guard let text = text, !text.isEmpty else {
            infoChipLabel.text = nil
            updateInfoChipVisibility()
            return
        }
        infoChipLabel.text = text
        infoChipIcon.image = systemImage.flatMap { UIImage(systemName: $0) }
        infoChipIcon.isHidden = systemImage == nil
        infoChipPlacement = placement
        updateInfoChipVisibility()

        let isTop = placement == .topLeading
        if isTop {
            infoChipBottomConstraint?.isActive = false
            infoChipTopConstraint?.isActive = true
        } else {
            infoChipTopConstraint?.isActive = false
            infoChipBottomConstraint?.isActive = true
        }
        updateInfoChipLeading()
    }

    private func updateInfoChipVisibility() {
        infoChipContainer.isHidden = !showsInfoChip || (infoChipLabel.text ?? "").isEmpty
    }

    /// At the top it sits beside the iCloud badge instead of under it.
    private func updateInfoChipLeading() {
        let besideICloud = infoChipPlacement == .topLeading && iCloudBadgeContainer.alpha > 0
        if besideICloud {
            infoChipLeadingToCardConstraint?.isActive = false
            infoChipLeadingToICloudConstraint?.isActive = true
        } else {
            infoChipLeadingToICloudConstraint?.isActive = false
            infoChipLeadingToCardConstraint?.isActive = true
        }
    }

    func configure(with image: UIImage?) {
        imageView.image = image
        backgroundImageView.image = image
        blurOverlay.isHidden = (image == nil)
    }

    func setPlaceholder(_ state: PlaceholderState) {
        switch state {
        case .none:
            placeholderContainer.isHidden = true
            placeholderTitleLabel.text = nil
            placeholderSubtitleLabel.text = nil
            placeholderIcon.image = UIImage(systemName: "icloud.slash")
            enableInternetButton.isHidden = true
        case .iCloudUnavailable:
            placeholderIcon.image = UIImage(systemName: "icloud.slash")
            placeholderTitleLabel.text = Strings.iCloudNotDownloaded(mediaType: mediaType)
            placeholderSubtitleLabel.text = Strings.iCloudSubtitle(mediaType: mediaType)
            enableInternetButton.isHidden = false
            placeholderContainer.isHidden = false
        case .contentUnavailable:
            placeholderIcon.image = UIImage(systemName: mediaType == .video ? "video.slash" : "photo")
            placeholderTitleLabel.text = Strings.contentUnavailableTitle(mediaType: mediaType)
            placeholderSubtitleLabel.text = Strings.contentUnavailableSubtitle(mediaType: mediaType)
            enableInternetButton.isHidden = false
            placeholderContainer.isHidden = false
        }
    }

    @objc private func handlePlaceholderTap() {
        onPlaceholderTap?()
    }

    @objc private func handleICloudBadgeTap() {
        onICloudBadgeTap?()
    }

    @objc private func handleEnableInternetTap() {
        onEnableInternetTap?()
    }

    func configureSize(_ sizeString: String?) {
        if let text = sizeString, !text.isEmpty {
            sizeLabel.text = text
            sizeBadgeContainer.alpha = 1.0
        } else {
            sizeLabel.text = nil
            sizeBadgeContainer.alpha = 0
        }
    }

    func setBadgeAlpha(_ alpha: CGFloat) {
        if sizeLabel.text != nil {
            sizeBadgeContainer.alpha = alpha
        }
        infoChipContainer.alpha = alpha
    }

    var isPlaceholderVisible: Bool {
        !placeholderContainer.isHidden
    }

    var isICloudBadgeVisible: Bool {
        iCloudBadgeContainer.alpha > 0
    }

    func setICloudBadgeVisible(_ visible: Bool) {
        iCloudBadgeContainer.alpha = visible ? 1.0 : 0
        updateInfoChipLeading()
    }

    func embedVideoLayer(_ videoLayer: CALayer) {
        videoLayer.frame = bounds
        layer.insertSublayer(videoLayer, above: imageView.layer)
        embeddedVideoLayer = videoLayer
    }

    /// Keeps the video sized to the card when the display changes (iPhone Duo open/close).
    /// Bounds and position, not `frame`: a pinch zoom transforms the layer (`setContentZoom`).
    override func layoutSubviews() {
        super.layoutSubviews()
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        guard let videoLayer = embeddedVideoLayer, videoLayer.superlayer === layer,
              videoLayer.bounds.size != bounds.size || videoLayer.position != center else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        videoLayer.bounds = CGRect(origin: .zero, size: bounds.size)
        videoLayer.position = center
        CATransaction.commit()
    }

    // MARK: - Zoom

    private enum ZoomSpring {
        static let duration: TimeInterval = 0.4
        static let damping: CGFloat = 0.75
        static let velocity: CGFloat = 0.8
    }

    /// Zooms the photo (and the video, when one is embedded) inside the card, which clips them
    /// to its rounded corners while zoomed. `offset` moves the zoomed content from the center.
    func setContentZoom(scale: CGFloat, offset: CGPoint) {
        clipsToBounds = true
        let transform = CGAffineTransform(translationX: offset.x, y: offset.y).scaledBy(x: scale, y: scale)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        imageView.transform = transform
        embeddedVideoLayer?.setAffineTransform(transform)
        CATransaction.commit()
    }

    /// Back to the unzoomed card: a spring (0.4 s, 0.75, 0.8), or at once.
    func resetContentZoom(animated: Bool) {
        guard imageView.transform != .identity || clipsToBounds
                || embeddedVideoLayer.map({ !CATransform3DIsIdentity($0.transform) }) == true else { return }
        guard animated else {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            imageView.transform = .identity
            embeddedVideoLayer?.removeAnimation(forKey: "zoomReset")
            embeddedVideoLayer?.transform = CATransform3DIdentity
            CATransaction.commit()
            clipsToBounds = false
            return
        }

        if let videoLayer = embeddedVideoLayer {
            // A layer outside a view: the same spring as the photo, as a layer animation
            let spring = CASpringAnimation(keyPath: "transform")
            spring.fromValue = NSValue(caTransform3D: videoLayer.presentation()?.transform ?? videoLayer.transform)
            spring.toValue = NSValue(caTransform3D: CATransform3DIdentity)
            spring.stiffness = pow(2 * .pi / ZoomSpring.duration, 2)
            spring.damping = 2 * ZoomSpring.damping * sqrt(spring.stiffness)
            spring.initialVelocity = ZoomSpring.velocity
            spring.duration = spring.settlingDuration
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            videoLayer.transform = CATransform3DIdentity
            CATransaction.commit()
            videoLayer.add(spring, forKey: "zoomReset")
        }
        UIView.animate(
            withDuration: ZoomSpring.duration, delay: 0,
            usingSpringWithDamping: ZoomSpring.damping, initialSpringVelocity: ZoomSpring.velocity,
            options: [.beginFromCurrentState, .allowUserInteraction],
            animations: { self.imageView.transform = .identity },
            completion: { _ in
                // A new pinch may have started meanwhile; it keeps clipping
                if self.imageView.transform == .identity { self.clipsToBounds = false }
            })
    }

    func reset() {
        imageView.image = nil
        backgroundImageView.image = nil
        blurOverlay.isHidden = true
        assetIdentifier = nil
        contentAspectRatio = nil

        transform = .identity
        alpha = 1.0
        resetContentZoom(animated: false)
        overlayView.alpha = 0
        placeholderContainer.isHidden = true

        sizeLabel.text = nil
        sizeBadgeContainer.alpha = 0
        iCloudBadgeContainer.alpha = 0
        infoChipContainer.alpha = 1
        infoChipLabel.text = nil
        updateInfoChipVisibility()
        updateInfoChipLeading()

        imageView.setNeedsLayout()
    }
}

#if DEBUG
    import SwiftUI

    @available(iOS 17.0, *)
    private struct SwipeCardViewPreview: View {
        let configure: (SwipeCardView) -> Void

        var body: some View {
            SwipeCardViewPreviewRepresentable(configure: configure)
                .frame(width: 280, height: 360)
                .padding()
                .background(Color(UIColor.systemBackground))
        }
    }

    @available(iOS 17.0, *)
    private struct SwipeCardViewPreviewRepresentable: UIViewRepresentable {
        let configure: (SwipeCardView) -> Void

        func makeUIView(context: Context) -> SwipeCardView {
            let view = SwipeCardView(frame: .zero)
            configure(view)
            return view
        }

        func updateUIView(_ uiView: SwipeCardView, context: Context) {}
    }

    @available(iOS 17.0, *)
    #Preview("Card - Image") {
        SwipeCardViewPreview { view in
            view.configure(with: UIImage(systemName: "photo"))
            view.configureSize("2.4 MB")
        }
    }

    @available(iOS 17.0, *)
    #Preview("Card - iCloud Low Quality") {
        SwipeCardViewPreview { view in
            view.configure(with: UIImage(systemName: "photo.fill"))
            view.setICloudBadgeVisible(true)
            view.configureSize("3.1 MB")
        }
    }

    @available(iOS 17.0, *)
    #Preview("Card - iCloud Unavailable") {
        SwipeCardViewPreview { view in
            view.configure(with: nil)
            view.setPlaceholder(.iCloudUnavailable)
            view.configureSize("3.1 MB")
        }
    }

    @available(iOS 17.0, *)
    #Preview("Card - Unavailable") {
        SwipeCardViewPreview { view in
            view.configure(with: nil)
            view.setPlaceholder(.contentUnavailable)
            view.configureSize("1.2 MB")
        }
    }
#endif
