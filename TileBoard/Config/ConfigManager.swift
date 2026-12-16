import Foundation
import Combine

/// Loads and persists profiles as JSON under Application Support.
@MainActor
final class ConfigManager: ObservableObject {
    @Published var store: ConfigStore

    private let fileURL: URL
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()
    private let decoder = JSONDecoder()

    init(fileURL: URL? = nil) {
        let url = fileURL ?? Self.defaultFileURL()
        self.fileURL = url
        if let data = try? Data(contentsOf: url),
           var decoded = try? JSONDecoder().decode(ConfigStore.self, from: data) {
            if Self.retargetGrokBotSlots(&decoded) {
                self.store = decoded
                try? Self.write(store: decoded, to: url, encoder: {
                    let e = JSONEncoder()
                    e.outputFormatting = [.prettyPrinted, .sortedKeys]
                    return e
                }())
            } else {
                self.store = decoded
            }
        } else {
            self.store = SeedProfile.defaultStore()
            try? Self.write(store: SeedProfile.defaultStore(), to: url, encoder: {
                let e = JSONEncoder()
                e.outputFormatting = [.prettyPrinted, .sortedKeys]
                return e
            }())
        }
    }

    var activeProfile: LayoutProfile? { store.activeProfile }

    func setActiveProfile(id: UUID) {
        store.activeProfileID = id
        try? persist()
    }

    func upsertProfile(_ profile: LayoutProfile) {
        if let idx = store.profiles.firstIndex(where: { $0.id == profile.id }) {
            store.profiles[idx] = profile
        } else {
            store.profiles.append(profile)
        }
        if store.activeProfileID == nil {
            store.activeProfileID = profile.id
        }
        try? persist()
    }

    func deleteProfile(id: UUID) {
        store.profiles.removeAll { $0.id == id }
        if store.activeProfileID == id {
            store.activeProfileID = store.profiles.first?.id
        }
        if store.profiles.isEmpty {
            store = SeedProfile.defaultStore()
        }
        try? persist()
    }

    func exportJSON() throws -> Data {
        try encoder.encode(store)
    }

    func importJSON(_ data: Data) throws {
        store = try decoder.decode(ConfigStore.self, from: data)
        try persist()
    }

    func resetToSeed() {
        store = SeedProfile.defaultStore()
        try? persist()
    }

    @discardableResult
    func persist() throws -> URL {
        try Self.write(store: store, to: fileURL, encoder: encoder)
        return fileURL
    }

    private static func write(store: ConfigStore, to fileURL: URL, encoder: JSONEncoder) throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try encoder.encode(store)
        try data.write(to: fileURL, options: .atomic)
    }

    /// Older seeds bound the Grok Bot slot to the Grok Build / Cursor bundle. The running Grok Bot app is com.anysphere.sand.
    private static func retargetGrokBotSlots(_ store: inout ConfigStore) -> Bool {
        var changed = false
        for profileIndex in store.profiles.indices {
            for layoutIndex in store.profiles[profileIndex].layouts.indices {
                changed = retarget(node: &store.profiles[profileIndex].layouts[layoutIndex].root) || changed
            }
        }
        return changed
    }

    private static func retarget(node: inout TileNode) -> Bool {
        switch node {
        case .slot(var slot):
            guard slot.name.compare("Grok Bot", options: .caseInsensitive) == .orderedSame else { return false }
            guard slot.bundleID != "com.anysphere.sand" else { return false }
            slot.bundleID = "com.anysphere.sand"
            slot.appName = "Grok Bot"
            node = .slot(slot)
            return true
        case .row(let id, let weight, var children):
            var changed = false
            for index in children.indices {
                changed = retarget(node: &children[index]) || changed
            }
            node = .row(id: id, weight: weight, children: children)
            return changed
        case .column(let id, let weight, var children):
            var changed = false
            for index in children.indices {
                changed = retarget(node: &children[index]) || changed
            }
            node = .column(id: id, weight: weight, children: children)
            return changed
        }
    }

    static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base
            .appendingPathComponent("TileBoard", isDirectory: true)
            .appendingPathComponent("config.json")
    }
}
