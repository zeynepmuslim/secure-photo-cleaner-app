//
//  StoragePaths.swift
//  Purgio
//
//  Created by ZeynepMüslim on 24.11.2026.
//

import Foundation

/// Where the app's JSON stores live. Every store's `.shared` instance reads its directory from here; tests hand a
/// temporary directory to the store's internal `init(directory:)` instead.
enum StoragePaths {

    /// The app's Documents directory, or the temporary directory when Documents is unavailable.
    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    }

    /// `Documents/Purgio/`, the folder that holds every store's file except the undo history.
    static var purgio: URL {
        documents.appendingPathComponent("Purgio", isDirectory: true)
    }
}
