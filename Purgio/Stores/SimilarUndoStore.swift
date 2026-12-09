//
//  SimilarUndoStore.swift
//  Purgio
//
//  Created by ZeynepMüslim on 24.01.2026.
//

import Foundation
import Photos

struct PersistedUndoAction: Codable {
    let groupSignature: String
    let deletedIds: [String]
    let keptIds: [String]
    let storedIds: [String]
    let timestamp: Date
}

final class SimilarUndoStore {
    static let shared = SimilarUndoStore()

    /// How many confirmed sets are kept (newest first). The whole file is rewritten on every save,
    /// so an unbounded list turned into hundreds of MB of disk writes a day. A set dropped here just
    /// stops being undoable; its photos stay where the user put them.
    static let maxActions = 200
    private static let maxAgeInDays = 30
    private static let saveDelayNanoseconds: UInt64 = 2_000_000_000

    private let fileURL: URL

    private var cachedActions: [PersistedUndoAction] = []
    private var persistTask: Task<Void, Never>?

    private convenience init() {
        self.init(directory: StoragePaths.purgio)
    }

    /// Test seam: a store backed by `directory/similarUndo.json`, pruning against `now`.
    /// Production uses `.shared`.
    init(directory: URL, now: Date = Date()) {
        fileURL = directory.appendingPathComponent("similarUndo.json")
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true)

        if let fileData = try? Data(contentsOf: fileURL),
            let decoded = try? JSONDecoder().decode([PersistedUndoAction].self, from: fileData)
        {
            cachedActions = decoded
        }

        pruneOldActions(now: now)
    }

    private func persistToDisk() {
        persistTask?.cancel()
        let snapshot = cachedActions
        let url = fileURL
        persistTask = Task.detached(priority: .utility) {
            try? await Task.sleep(nanoseconds: Self.saveDelayNanoseconds)
            guard !Task.isCancelled else { return }
            Self.write(snapshot, to: url)
        }
    }

    private static func write(_ actions: [PersistedUndoAction], to url: URL) {
        if let data = try? JSONEncoder().encode(actions) {
            try? data.write(to: url, options: [.atomic])
        }
    }

    #if DEBUG
    /// Tests only: writes the pending change now instead of after the debounce.
    func flush() {
        assert(Thread.isMainThread, "SimilarUndoStore must be accessed from main thread")
        persistTask?.cancel()
        persistTask = nil
        Self.write(cachedActions, to: fileURL)
    }
    #endif

    func saveAction(_ action: PersistedUndoAction) {
        assert(Thread.isMainThread, "SimilarUndoStore must be accessed from main thread")
        cachedActions.removeAll { $0.groupSignature == action.groupSignature }
        cachedActions.append(action)
        if cachedActions.count > Self.maxActions {
            cachedActions.removeFirst(cachedActions.count - Self.maxActions)
        }
        persistToDisk()
    }

    func removeAction(forGroupSignature signature: String) {
        assert(Thread.isMainThread, "SimilarUndoStore must be accessed from main thread")
        let countBefore = cachedActions.count
        cachedActions.removeAll { $0.groupSignature == signature }
        guard cachedActions.count != countBefore else { return }
        persistToDisk()
    }

    func getAction(forGroupSignature signature: String) -> PersistedUndoAction? {
        assert(Thread.isMainThread, "SimilarUndoStore must be accessed from main thread")
        return cachedActions.first { $0.groupSignature == signature }
    }

    func getAllInvolvedAssetIds() -> Set<String> {
        assert(Thread.isMainThread, "SimilarUndoStore must be accessed from main thread")
        var ids = Set<String>()
        for action in cachedActions {
            ids.formUnion(action.deletedIds)
            ids.formUnion(action.keptIds)
            ids.formUnion(action.storedIds)
        }
        return ids
    }

    private func pruneOldActions(now: Date) {
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -Self.maxAgeInDays, to: now) else { return }
        let countBefore = cachedActions.count
        cachedActions.removeAll { $0.timestamp < cutoff }
        if cachedActions.count > Self.maxActions {
            cachedActions.sort { $0.timestamp < $1.timestamp }
            cachedActions.removeFirst(cachedActions.count - Self.maxActions)
        }
        if cachedActions.count < countBefore {
            persistToDisk()
        }
    }
}
