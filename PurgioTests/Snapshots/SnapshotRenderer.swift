//
//  SnapshotRenderer.swift
//  PurgioTests
//
//  Renders catalog screens and views for SnapshotTests. Adapted from Photolift's renderer, UIKit only.
//

import UIKit
@testable import Purgio

/// The simulators references are recorded on. Screens are recorded on each; views (fixed preview sizes, the same on
/// any device) on the iPhone only.
enum SnapshotDevice: Equatable, Sendable {
    /// The iPhone 18 Pro Max (iOS 27.3), 440×956pt: PNG references. The plan's iPhone 17 isn't installed any more.
    case iPhone
    /// The iPhone Duo (iOS 27.3) unfolded and upright, 669×951pt: compact JPEG references.
    case duoInner
    /// The iPhone Duo folded, its cover display, 466×678pt with the camera's 84pt trailing strip: compact JPEG references.
    case duoCover

    static let iPhoneName = "iPhone 18 Pro Max"
    /// Any simulator named after the device.
    static let duoNamePrefix = "iPhone Duo"

    /// Read from the environment, so test traits can check it off the main actor.
    static var isOnDuoSimulator: Bool {
        ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix(duoNamePrefix) == true
    }

    /// Part of a screen reference's name between the state and the style; `nil` keeps the iPhone's plain names.
    var referenceTag: String? {
        switch self {
        case .iPhone: return nil
        case .duoInner: return "duo-inner"
        case .duoCover: return "duo-cover"
        }
    }
}

/// Renders screens and views the way the device shows them, fast:
/// 1. hosts them in a real window on the test app's scene: screens fill the screen, so size and safe area are the
///    simulator's own (`SnapshotDevice`); views get their preview size,
/// 2. lays out, then lets pending work land: a few main-actor turns per round until the view tree stops changing,
/// 3. captures with `drawHierarchy`, which renders what the screen shows, Liquid Glass included, at 1x.
/// Comparing and storing images is left to swift-snapshot-testing.
@MainActor
enum SnapshotRenderer {

    /// The device and display this run records on, or `nil` on any other simulator or display (e.g. the Duo's inner
    /// display held sideways), whose sizes and safe areas have no references.
    static func snapshotDevice() -> SnapshotDevice? {
        let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]
        if name == SnapshotDevice.iPhoneName {
            return .iPhone
        }
        guard SnapshotDevice.isOnDuoSimulator, let size = try? windowScene().screen.bounds.size else { return nil }
        switch (size.width.rounded(), size.height.rounded()) {
        case (669, 951): return .duoInner
        case (466, 678): return .duoCover
        default: return nil
        }
    }

    /// What to change when `snapshotDevice()` is `nil`.
    static let snapshotDeviceHint = "Snapshot references are recorded on the \(SnapshotDevice.iPhoneName) simulator (iOS 27.3) "
        + "and on the iPhone Duo simulator (iOS 27.3), upright on its inner display or folded on its cover display."

    /// - Parameter disablingAnimations: for screens that animate on their own (shimmer skeletons, the splash, the
    ///   scan meter, the Similar help loop), so they're never captured mid-animation: UIView animations off, editing
    ///   ended, and every running layer animation removed so layers show their model state.
    static func image(of viewController: UIViewController, style: SnapshotStyle, disablingAnimations: Bool = false) async throws -> UIImage {
        let scene = try windowScene()
        let window = makeWindow(in: scene, frame: scene.screen.bounds, style: style)
        if disablingAnimations {
            UIView.setAnimationsEnabled(false)
        }
        defer {
            if disablingAnimations { UIView.setAnimationsEnabled(true) }
        }
        window.rootViewController = viewController
        window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        await settle(window, quietPeriod: screenQuietPeriod)
        if SnapshotDevice.isOnDuoSimulator {
            // Two things land late on the iPhone Duo: the fold regions (`reservedRegions`), which the split layouts
            // read, and the bar's buttons, which the system gathers beside the camera only once the bar lays out
            // again. The Duo's one fixed wait; then the bars lay out again and everything settles.
            try? await Task.sleep(nanoseconds: 400_000_000)
            relayoutNavigationBars(in: window)
            await settle(window, quietPeriod: screenQuietPeriod)
        }
        if disablingAnimations {
            window.endEditing(true)
            window.layoutIfNeeded()
            removeAnimations(in: window)
        }
        return render(window)
    }

    /// - Parameter disablingAnimations: for views that move on their own (a shimmer, the scan meter's fills).
    static func image(of view: UIView, size: CGSize, style: SnapshotStyle, disablingAnimations: Bool = false) async throws -> UIImage {
        let scene = try windowScene()
        // Below the visible screen, so the window gets no safe area: components render edge to edge.
        let frame = CGRect(origin: CGPoint(x: 0, y: scene.screen.bounds.height + 100), size: size)
        let window = makeWindow(in: scene, frame: frame, style: style)
        if disablingAnimations {
            UIView.setAnimationsEnabled(false)
        }
        defer {
            if disablingAnimations { UIView.setAnimationsEnabled(true) }
        }
        let host = UIViewController()
        host.view.backgroundColor = .mainBackground
        view.translatesAutoresizingMaskIntoConstraints = false
        host.view.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: host.view.topAnchor),
            view.bottomAnchor.constraint(equalTo: host.view.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: host.view.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: host.view.trailingAnchor)
        ])
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        await settle(window)
        if disablingAnimations {
            removeAnimations(in: window)
        }
        return render(window)
    }

    // MARK: - Private

    private static func windowScene() throws -> UIWindowScene {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            throw RendererError.noWindowScene
        }
        return scene
    }

    private static func makeWindow(in scene: UIWindowScene, frame: CGRect, style: SnapshotStyle) -> UIWindow {
        let window = UIWindow(windowScene: scene)
        window.frame = frame
        window.traitOverrides.userInterfaceStyle = style.userInterfaceStyle
        window.traitOverrides.preferredContentSizeCategory = .large
        return window
    }

    private static func relayoutNavigationBars(in view: UIView) {
        if let bar = view as? UINavigationBar {
            bar.setNeedsLayout()
            bar.layoutIfNeeded()
        }
        view.subviews.forEach(relayoutNavigationBars)
    }

    /// Lays out and lets pending work land (async loads, diffable applies, `DispatchQueue.main.async` hops), until
    /// the view tree stops changing between rounds. Each round is a few main-actor turns plus a short pause for work
    /// that hops off the main actor.
    /// - Parameter quietPeriod: how long the tree must stay unchanged before it counts as settled. Screens pass
    ///   `screenQuietPeriod`: some decode images on a global queue (the photo access sheet's sample photos), which
    ///   outlasts a few quick rounds, so a capture after them sometimes still showed the gray placeholders. Views
    ///   pass 0: two equal rounds in a row are enough.
    private static func settle(_ window: UIWindow, quietPeriod: TimeInterval = 0) async {
        var previous: Int?
        var unchangedSince = Date()
        let deadline = Date().addingTimeInterval(maximumSettleDuration)
        for round in 0..<maximumSettleRounds {
            window.layoutIfNeeded()
            for _ in 0..<5 {
                await Task.yield()
            }
            try? await Task.sleep(nanoseconds: quietPeriod > 0 ? 10_000_000 : 1_000_000)
            window.layoutIfNeeded()
            let current = fingerprint(of: window)
            if round > 0, current == previous {
                if Date().timeIntervalSince(unchangedSince) >= quietPeriod || Date() > deadline { return }
            } else {
                unchangedSince = Date()
            }
            previous = current
        }
    }

    private static let maximumSettleRounds = 300
    private static let maximumSettleDuration: TimeInterval = 3
    private static let screenQuietPeriod: TimeInterval = 0.25

    /// What a render depends on that changes as work lands: views, frames, visibility, images and text.
    private static func fingerprint(of window: UIWindow) -> Int {
        var hasher = Hasher()
        visit(window) { view in
            hasher.combine(ObjectIdentifier(view))
            hasher.combine(view.frame.origin.x)
            hasher.combine(view.frame.origin.y)
            hasher.combine(view.frame.size.width)
            hasher.combine(view.frame.size.height)
            hasher.combine(view.isHidden)
            hasher.combine(view.alpha)
            if let imageView = view as? UIImageView {
                hasher.combine(imageView.image.map(ObjectIdentifier.init))
            }
            if let label = view as? UILabel {
                hasher.combine(label.text)
            }
        }
        return hasher.finalize()
    }

    private static func visit(_ view: UIView, _ body: (UIView) -> Void) {
        body(view)
        view.subviews.forEach { visit($0, body) }
    }

    /// Removes every running animation (shimmers, cross-fades, fills), so each layer renders its model state:
    /// finite animations jump to their end, endless ones to their resting frame. No waiting.
    private static func removeAnimations(in window: UIWindow) {
        visit(window.layer) { $0.removeAllAnimations() }
    }

    /// Masks too: they aren't sublayers.
    private static func visit(_ layer: CALayer, _ body: (CALayer) -> Void) {
        body(layer)
        if let mask = layer.mask {
            visit(mask, body)
        }
        layer.sublayers?.forEach { visit($0, body) }
    }

    /// Renders at 1x (one pixel per point): device-scale images are slow to diff and can exceed Metal's 4096×4096
    /// texture limit in the perceptual comparison. Layout is unaffected; views still see the device's scale.
    private static func render(_ window: UIWindow) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        // sRGB, like the PNG it's stored as: the default extended range kept out-of-gamut glass colors that the PNG
        // clips, so a dark nav bar failed against its own reference.
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }

    enum RendererError: Error {
        case noWindowScene
    }
}
