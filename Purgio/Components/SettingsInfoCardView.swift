//
//  SettingsInfoCardView.swift
//  Purgio
//
//  Created by ZeynepMüslim on 11.04.2026.
//

import UIKit

struct SettingsInfoCardConfig {
    let iconName: String
    let iconColor: UIColor
    let title: String
    let subtitle: String
    let themeColor: UIColor
    let buttonTitle: String?
    let buttonIconName: String?
    let buttonImageName: String?

    init(
        iconName: String,
        iconColor: UIColor,
        title: String,
        subtitle: String,
        themeColor: UIColor = .systemBlue,
        buttonTitle: String? = nil,
        buttonIconName: String? = nil,
        buttonImageName: String? = nil
    ) {
        self.iconName = iconName
        self.iconColor = iconColor
        self.title = title
        self.subtitle = subtitle
        self.themeColor = themeColor
        self.buttonTitle = buttonTitle
        self.buttonIconName = buttonIconName
        self.buttonImageName = buttonImageName
    }
}

final class SettingsInfoCardView: UIView {

    var onButtonTapped: (() -> Void)?
    var onCardTapped: (() -> Void)?

    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let topStack = UIStackView()
    private let contentStack = UIStackView()
    private var actionButton: UIButton?
    private var config: SettingsInfoCardConfig?

    override init(frame: CGRect) {
        super.init(frame: frame)
    }

    init(config: SettingsInfoCardConfig) {
        self.config = config
        super.init(frame: .zero)
        setup(config: config)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    func configure(with config: SettingsInfoCardConfig) {
        self.config = config
        setup(config: config)
    }

    func refreshButtonIcon() {
        guard let config = config, let imageName = config.buttonImageName else {
            return
        }
        actionButton?.configuration?.image = buttonImage(named: imageName)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // The icon is first drawn before the card has a window, so its display scale is known only now
        guard window != nil else { return }
        refreshButtonIcon()
    }

    /// The asset image at the button's icon size, with its light and dark variants both kept. Redrawing a single
    /// `UIImage(named:)` flattens it to whichever appearance is current, so the icon stopped following dark mode.
    private func buttonImage(named name: String) -> UIImage? {
        let size = CGSize(width: 20, height: 20)
        let imageAsset = UIImageAsset()
        var registered = false
        for style in [UIUserInterfaceStyle.light, .dark] {
            let styleTraits = UITraitCollection(userInterfaceStyle: style)
            guard let image = UIImage(named: name, in: nil, compatibleWith: styleTraits) else { continue }
            let format = UIGraphicsImageRendererFormat()
            if traitCollection.displayScale > 0 {
                format.scale = traitCollection.displayScale
            }
            let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
            imageAsset.register(resized, with: styleTraits)
            registered = true
        }
        return registered ? imageAsset.image(with: traitCollection) : nil
    }

    private func setup(config: SettingsInfoCardConfig) {
        backgroundColor = .cardBackground
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        translatesAutoresizingMaskIntoConstraints = false

        let symbolConfig = UIImage.SymbolConfiguration(
            pointSize: 20,
            weight: .medium
        )
        iconView.image = UIImage(
            systemName: config.iconName,
            withConfiguration: symbolConfig
        )
        iconView.tintColor = config.iconColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = config.title
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .label

        subtitleLabel.text = config.subtitle
        subtitleLabel.font = .systemFont(ofSize: 14, weight: .regular)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.numberOfLines = 0

        topStack.axis = .horizontal
        topStack.spacing = 12
        topStack.alignment = .center
        topStack.translatesAutoresizingMaskIntoConstraints = false
        topStack.addArrangedSubview(iconView)
        topStack.addArrangedSubview(titleLabel)

        let hasButton = config.buttonTitle != nil
        contentStack.axis = .vertical
        contentStack.spacing = hasButton ? 12 : 8
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.addArrangedSubview(topStack)
        contentStack.addArrangedSubview(subtitleLabel)

        if let buttonTitle = config.buttonTitle {
            let button = UIButton(type: .system)
            var buttonConfig = UIButton.Configuration.filled()
            buttonConfig.baseBackgroundColor = config.themeColor
                .withAlphaComponent(0.15)
            buttonConfig.baseForegroundColor = .label
            buttonConfig.title = buttonTitle
            buttonConfig.imagePadding = 8
            buttonConfig.cornerStyle = .medium
            buttonConfig.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)

            if let sfName = config.buttonIconName {
                buttonConfig.image = UIImage(systemName: sfName)
            } else if let imageName = config.buttonImageName {
                buttonConfig.image = buttonImage(named: imageName)
            }

            button.configuration = buttonConfig
            button.translatesAutoresizingMaskIntoConstraints = false
            button.addTarget(
                self,
                action: #selector(buttonTapped),
                for: .touchUpInside
            )

            contentStack.addArrangedSubview(button)
            actionButton = button
        }

        addSubview(contentStack)

        let tapGesture = UITapGestureRecognizer(
            target: self,
            action: #selector(cardTapped)
        )
        addGestureRecognizer(tapGesture)

        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),

            contentStack.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            contentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
        ])
    }

    @objc private func buttonTapped() {
        onButtonTapped?()
    }

    @objc private func cardTapped() {
        onCardTapped?()
    }
}

// MARK: - Preview

#if DEBUG
@available(iOS 17.0, *)
#Preview("Privacy", traits: .fixedLayout(width: 394, height: 150)) {
    PreviewCatalog.settingsInfoCardView.make("Privacy")
}

@available(iOS 17.0, *)
#Preview("Store", traits: .fixedLayout(width: 394, height: 150)) {
    PreviewCatalog.settingsInfoCardView.make("Store")
}

@available(iOS 17.0, *)
#Preview("Transparency", traits: .fixedLayout(width: 394, height: 190)) {
    PreviewCatalog.settingsInfoCardView.make("Transparency")
}

@available(iOS 17.0, *)
#Preview("Support", traits: .fixedLayout(width: 394, height: 190)) {
    PreviewCatalog.settingsInfoCardView.make("Support")
}

@available(iOS 17.0, *)
#Preview("Language", traits: .fixedLayout(width: 394, height: 174)) {
    PreviewCatalog.settingsInfoCardView.make("Language")
}
#endif
