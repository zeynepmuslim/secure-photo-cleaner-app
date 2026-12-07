//
//  ViewTree.swift
//  PurgioTests
//
//  Finds a component's private subviews by type or text, so layout tests can read their frames.
//

import UIKit

extension UIView {
    /// Every descendant of type `T`, depth first.
    func descendants<T: UIView>(of type: T.Type) -> [T] {
        subviews.flatMap { subview -> [T] in
            ((subview as? T).map { [$0] } ?? []) + subview.descendants(of: type)
        }
    }

    /// The first descendant label showing `text`.
    func label(withText text: String) -> UILabel? {
        descendants(of: UILabel.self).first { $0.text == text }
    }

    /// Lays out a view at `size` in a plain host, as a screen would after its own layout pass.
    /// The view is pinned to the host's edges: a top-level view without autoresizing would
    /// otherwise shrink to its fitting size.
    func layOut(at size: CGSize) {
        let host = superview ?? UIView()
        host.frame = CGRect(origin: .zero, size: size)
        if superview == nil {
            translatesAutoresizingMaskIntoConstraints = false
            host.addSubview(self)
            NSLayoutConstraint.activate([
                leadingAnchor.constraint(equalTo: host.leadingAnchor),
                trailingAnchor.constraint(equalTo: host.trailingAnchor),
                topAnchor.constraint(equalTo: host.topAnchor),
                bottomAnchor.constraint(equalTo: host.bottomAnchor),
            ])
        }
        // Components decide their variants in layoutSubviews and may need a second pass
        for _ in 0..<2 {
            host.setNeedsLayout()
            host.layoutIfNeeded()
            setNeedsLayout()
            layoutIfNeeded()
        }
    }
}
