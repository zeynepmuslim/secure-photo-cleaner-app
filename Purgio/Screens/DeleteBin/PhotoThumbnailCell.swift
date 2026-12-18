//
//  PhotoThumbnailCell.swift
//  Purgio
//
//  Created by ZeynepMüslim on 1.02.2026.
//

import UIKit

final class PhotoThumbnailCell: UICollectionViewCell {

    /// The corner marks: the iCloud badge (bottom trailing) and a video's chip (bottom leading).
    private enum Layout {
        static let badgeInset: CGFloat = 6
        static let badgeSize: CGFloat = 24
        static let badgeToChip: CGFloat = 4
        static let chipHeight: CGFloat = 18
        static let chipCornerRadius: CGFloat = chipHeight / 2
        static let chipPadding: CGFloat = 6
        static let glyphToDuration: CGFloat = 3
        static let glyphPointSize: CGFloat = 9
    }

    let imageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.backgroundColor = .systemGray6
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()

    var representedAssetIdentifier: String?

    private let checkmarkView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = UIImage(systemName: "checkmark.circle.fill")?.withConfiguration(
            UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold)
        )
        imageView.tintColor = .systemBlue
        imageView.backgroundColor = .white
        imageView.layer.cornerRadius = 16
        imageView.layer.cornerCurve = .continuous
        imageView.layer.masksToBounds = true
        imageView.isHidden = true
        return imageView
    }()

    private let overlayView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.3)
        view.isHidden = true
        return view
    }()

    private let iCloudBadge: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = UIImage(systemName: "icloud.and.arrow.down")?.withConfiguration(
            UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        )
        imageView.tintColor = .white
        imageView.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        imageView.contentMode = .center
        imageView.layer.cornerRadius = 12
        imageView.layer.cornerCurve = .continuous
        imageView.layer.masksToBounds = true
        imageView.isHidden = true
        return imageView
    }()

    /// A video's mark, as Photos shows it: a play glyph and the duration in the bottom leading
    /// corner (the iCloud badge keeps the trailing one); white on a dark chip in both appearances
    private let videoChip: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        view.layer.cornerRadius = Layout.chipCornerRadius
        view.layer.cornerCurve = .continuous
        view.isHidden = true
        return view
    }()

    private let videoGlyph: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = UIImage(systemName: "play.fill")?.withConfiguration(
            UIImage.SymbolConfiguration(pointSize: Layout.glyphPointSize, weight: .bold)
        )
        imageView.tintColor = .white
        imageView.contentMode = .center
        imageView.setContentHuggingPriority(.required, for: .horizontal)
        imageView.isAccessibilityElement = false
        return imageView
    }()

    private let videoDurationLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        label.textColor = .white
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        return label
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
        contentView.addSubview(imageView)
        contentView.addSubview(overlayView)
        contentView.addSubview(checkmarkView)
        contentView.addSubview(iCloudBadge)
        contentView.addSubview(videoChip)
        videoChip.addSubview(videoGlyph)
        videoChip.addSubview(videoDurationLabel)
    }

    private func setupConstraint() {
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            overlayView.topAnchor.constraint(equalTo: contentView.topAnchor),
            overlayView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            overlayView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            checkmarkView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            checkmarkView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),
            checkmarkView.widthAnchor.constraint(equalToConstant: 32),
            checkmarkView.heightAnchor.constraint(equalToConstant: 32),

            iCloudBadge.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -Layout.badgeInset),
            iCloudBadge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -Layout.badgeInset),
            iCloudBadge.widthAnchor.constraint(equalToConstant: Layout.badgeSize),
            iCloudBadge.heightAnchor.constraint(equalToConstant: Layout.badgeSize),

            videoChip.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: Layout.badgeInset),
            videoChip.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -Layout.badgeInset),
            videoChip.heightAnchor.constraint(equalToConstant: Layout.chipHeight),
            videoChip.trailingAnchor.constraint(lessThanOrEqualTo: iCloudBadge.leadingAnchor, constant: -Layout.badgeToChip),

            videoGlyph.leadingAnchor.constraint(equalTo: videoChip.leadingAnchor, constant: Layout.chipPadding),
            videoGlyph.centerYAnchor.constraint(equalTo: videoChip.centerYAnchor),

            videoDurationLabel.leadingAnchor.constraint(equalTo: videoGlyph.trailingAnchor, constant: Layout.glyphToDuration),
            videoDurationLabel.trailingAnchor.constraint(equalTo: videoChip.trailingAnchor, constant: -Layout.chipPadding),
            videoDurationLabel.centerYAnchor.constraint(equalTo: videoChip.centerYAnchor)
        ])
    }

    override var isSelected: Bool {
        didSet {
            overlayView.isHidden = !isSelected
            checkmarkView.isHidden = !isSelected
        }
    }

    func showICloudBadge(_ show: Bool) {
        iCloudBadge.isHidden = !show
    }

    /// A video's duration in m:ss ("0:32"); nil (photos) hides the mark
    func setVideoDuration(_ duration: String?) {
        videoDurationLabel.text = duration
        videoChip.isHidden = duration == nil
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        representedAssetIdentifier = nil
        isSelected = false
        iCloudBadge.isHidden = true
        setVideoDuration(nil)
    }
}

#if DEBUG
    import SwiftUI

    #Preview("Default") {
        PhotoThumbnailCellWrapper(isSelected: false, showICloud: false)
            .frame(width: 100, height: 100)
    }

    #Preview("Selected") {
        PhotoThumbnailCellWrapper(isSelected: true, showICloud: false)
            .frame(width: 100, height: 100)
    }

    #Preview("iCloud Badge") {
        PhotoThumbnailCellWrapper(isSelected: false, showICloud: true)
            .frame(width: 100, height: 100)
    }

    #Preview("Selected + iCloud") {
        PhotoThumbnailCellWrapper(isSelected: true, showICloud: true)
            .frame(width: 100, height: 100)
    }

    struct PhotoThumbnailCellWrapper: UIViewRepresentable {
        var isSelected: Bool = false
        var showICloud: Bool = false

        func makeUIView(context: Context) -> PhotoThumbnailCell {
            let cell = PhotoThumbnailCell()
            cell.imageView.image = UIImage(systemName: "photo.fill")
            cell.imageView.tintColor = .systemGray3
            cell.imageView.contentMode = .center
            cell.isSelected = isSelected
            cell.showICloudBadge(showICloud)
            return cell
        }

        func updateUIView(_ uiView: PhotoThumbnailCell, context: Context) {}
    }
#endif
