//
//  AppLog.swift
//  Purgio
//
//  Created by ZeynepMüslim on 9.12.2026.
//

import Foundation
import os

/// The app's log. Every line goes to the unified log (Xcode's console, Console.app, a sysdiagnose) and to the
/// breadcrumb trail `DiagnosticsLog` keeps on the device, which a crash report carries.
///
/// Lines say what the app did, never what the library holds: counts, screens, choices and error codes, but no asset
/// identifiers, file names, month keys or anything else about the user's photos.
enum AppLog {

    enum Category: String {
        case app, navigation, review, video, deleteBin, undo, similar, storage, tipJar
    }

    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.zeynepmuslim.purgio"

    /// Something the app did, worth knowing when a crash report arrives.
    static func breadcrumb(_ category: Category, _ message: String) {
        Logger(subsystem: subsystem, category: category.rawValue).info("\(message, privacy: .public)")
        DiagnosticsLog.shared.append(category: category.rawValue, message: message)
    }

    /// Something that went wrong without crashing.
    static func error(_ category: Category, _ message: String) {
        Logger(subsystem: subsystem, category: category.rawValue).error("\(message, privacy: .public)")
        DiagnosticsLog.shared.append(category: category.rawValue, message: "ERROR " + message)
    }
}
