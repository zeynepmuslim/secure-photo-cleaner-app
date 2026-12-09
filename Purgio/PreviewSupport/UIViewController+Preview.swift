//
//  UIViewController+Preview.swift
//  Purgio
//
//  Created by ZeynepMüslim on 08.12.2026.
//  Debug only (PreviewSupport is excluded from Release).
//

#if DEBUG
import UIKit

extension UIViewController {
    /// The screen inside a navigation controller with the app's bar appearance, so previews show the real bar.
    func inPreviewNavigation() -> UINavigationController {
        ThemeManager.configureNavigationBarAppearance()
        let navigationController = UINavigationController(rootViewController: self)
        return navigationController
    }
}
#endif
