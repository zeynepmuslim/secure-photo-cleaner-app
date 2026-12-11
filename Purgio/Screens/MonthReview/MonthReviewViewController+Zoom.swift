//
//  MonthReviewViewController+Zoom.swift
//  Purgio
//
//  Created by ZeynepMüslim on 11.12.2026.
//

import UIKit

/// Pinch to look closer at the top card, photo or video: the content zooms around the fingers
/// and follows them inside the card, then springs back when they lift. Swiping is off meanwhile.
extension MonthReviewViewController {
    private enum Zoom {
        static let maximumScale: CGFloat = 4
    }

    func setupZoomGesture() {
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handleZoomPinch(_:)))
        pinch.delegate = self
        cardContainerView.addGestureRecognizer(pinch)
        zoomPinchGesture = pinch
    }

    /// The card a pinch zooms: the top one, showing its photo or video
    private var zoomableTopCard: SwipeCardView? {
        guard !isLoadingPhotos, !isAnimatingSwipe, !isShowingEndState,
              let topCard = cardStack.last(where: { !$0.isHidden }),
              !topCard.isPlaceholderVisible, topCard.hasImage || videoController.playerLayer != nil
        else { return nil }
        return topCard
    }

    @objc func handleZoomPinch(_ gesture: UIPinchGestureRecognizer) {
        guard let topCard = zoomableTopCard else {
            if gesture.state == .ended || gesture.state == .cancelled {
                cardStack.forEach { $0.resetContentZoom(animated: true) }
                swipePanGesture?.isEnabled = true
            }
            return
        }

        switch gesture.state {
        case .began:
            // A swipe can't run under the pinch
            swipePanGesture?.isEnabled = false
            zoomStartCentroid = gesture.location(in: topCard)
            UIView.animate(withDuration: 0.2) {
                self.videoController.playPauseButton.alpha = 0
                self.videoController.controlsContainer.alpha = 0
                topCard.setBadgeAlpha(0)
            }

        case .changed:
            guard gesture.numberOfTouches >= 2 else { return }
            let bounds = topCard.bounds
            let center = CGPoint(x: bounds.midX, y: bounds.midY)
            let scale = min(max(gesture.scale, 1), Zoom.maximumScale)
            let centroid = gesture.location(in: topCard)
            // The point that was under the fingers stays under them
            var offset = CGPoint(
                x: centroid.x - center.x - scale * (zoomStartCentroid.x - center.x),
                y: centroid.y - center.y - scale * (zoomStartCentroid.y - center.y))
            // The zoomed content always covers the card
            let maxX = (scale - 1) * bounds.width / 2
            let maxY = (scale - 1) * bounds.height / 2
            offset.x = min(max(offset.x, -maxX), maxX)
            offset.y = min(max(offset.y, -maxY), maxY)
            topCard.setContentZoom(scale: scale, offset: offset)

        case .ended, .cancelled, .failed:
            topCard.resetContentZoom(animated: !UIAccessibility.isReduceMotionEnabled)
            swipePanGesture?.isEnabled = true
            UIView.animate(withDuration: 0.25) {
                topCard.setBadgeAlpha(1.0)
                self.restoreVideoControlsAfterGesture()
            }

        default:
            break
        }
    }
}

// MARK: - UIGestureRecognizerDelegate

/// The deck's gesture filters: the pinch (this file) and the video-controls tap (+Video).
extension MonthReviewViewController: UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === zoomPinchGesture {
            // Not in the middle of a swipe
            let swipeState = swipePanGesture?.state ?? .possible
            return swipeState == .possible || swipeState == .failed
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer === videoControlsTapGesture else { return true }
        // A tap on the video itself: never on the controls, a button or a badge with its own tap
        var view = touch.view
        while let current = view, current !== cardContainerView {
            if current === videoController.playPauseButton || current === videoController.controlsContainer
                || current is UIControl {
                return false
            }
            if current.gestureRecognizers?.contains(where: { $0 is UITapGestureRecognizer }) == true {
                return false
            }
            view = current.superview
        }
        return true
    }
}
