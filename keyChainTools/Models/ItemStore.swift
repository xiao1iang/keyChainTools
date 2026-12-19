//
//  ItemStore.swift
//  keyChainTools
//
//  iOS 15-compatible replacement for the previous SwiftData store.
//  Persists an array of `Item` to a JSON file under Application Support.
//

import Foundation
import Combine

final class ItemStore: ObservableObject {
    @Published private(set) var items: [Item] = []

    /// Location of the backing JSON file. `nil` when Application Support could
    /// not be resolved, in which case the store stays in-memory only.
    private let fileURL: URL?

    init() {
        fileURL = ItemStore.makeStorageURL()
        load()
    }

    // MARK: - Persistence

    private static func makeStorageURL() -> URL? {
        let fm = FileManager.default
        guard let appSupport = try? fm.url(for: .applicationSupportDirectory,
                                           in: .userDomainMask,
                                           appropriateFor: nil,
                                           create: true) else {
            return nil
        }
        let dir = appSupport.appendingPathComponent(Bundle.main.bundleIdentifier ?? "keyChainTools",
                                                    isDirectory: true)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            return nil
        }
        return dir.appendingPathComponent("items.json")
    }

    /// Load persisted items on startup. Any failure silently starts empty.
    private func load() {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else {
            items = []
            return
        }
        do {
            items = try JSONDecoder().decode([Item].self, from: data)
        } catch {
            items = []
        }
    }

    private func save() {
        guard let url = fileURL else { return }
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: url, options: .atomic)
        } catch {
            // Persistence is best-effort; ignore failures silently.
        }
    }

    // MARK: - Mutations

    func add(_ item: Item) {
        items.append(item)
        save()
    }

    func delete(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) where items.indices.contains(index) {
            items.remove(at: index)
        }
        save()
    }
}
