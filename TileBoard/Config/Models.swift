import Foundation
import CoreGraphics

/// A keyboard shortcut stored as Carbon key code + modifier flags.
struct HotkeySpec: Codable, Equatable, Hashable {
    var keyCode: UInt32
    /// Carbon-style modifiers: cmdKey=256, shiftKey=512, optionKey=2048, controlKey=4096.
    var carbonModifiers: UInt32
    /// Human-readable label shown in Settings (e.g. "⌘⇧T").
    var display: String

    /// Carbon `cmdKey | shiftKey`.
    static let cmdShift: UInt32 = 256 | 512
    /// Carbon `cmdKey | optionKey`.
    static let cmdOption: UInt32 = 256 | 2048

    static let applyDefault = HotkeySpec(
        keyCode: 17, // T
        carbonModifiers: cmdShift,
        display: "⌘⇧T"
    )
}

/// How a display layout binds to a physical screen.
enum DisplayMatcher: Codable, Equatable, Hashable {
    case builtIn
    case external(displayID: UInt32?)
    case anyExternal
    case displayID(UInt32)

    private enum CodingKeys: String, CodingKey {
        case type, displayID
    }

    private enum Kind: String, Codable {
        case builtIn, external, anyExternal, displayID
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let type = try c.decode(Kind.self, forKey: .type)
        switch type {
        case .builtIn:
            self = .builtIn
        case .external:
            self = .external(displayID: try c.decodeIfPresent(UInt32.self, forKey: .displayID))
        case .anyExternal:
            self = .anyExternal
        case .displayID:
            self = .displayID(try c.decode(UInt32.self, forKey: .displayID))
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .builtIn:
            try c.encode(Kind.builtIn, forKey: .type)
        case .external(let id):
            try c.encode(Kind.external, forKey: .type)
            try c.encodeIfPresent(id, forKey: .displayID)
        case .anyExternal:
            try c.encode(Kind.anyExternal, forKey: .type)
        case .displayID(let id):
            try c.encode(Kind.displayID, forKey: .type)
            try c.encode(id, forKey: .displayID)
        }
    }
}

/// Leaf tile: one app window placement.
struct SlotConfig: Codable, Identifiable, Equatable, Hashable {
    var id: UUID
    var name: String
    /// Preferred matcher: bundle identifier (e.g. com.google.Chrome).
    var bundleID: String?
    /// Fallback matcher: process / app name (e.g. "Google Chrome").
    var appName: String?
    var weight: Double
    var focusShortcut: HotkeySpec?

    init(
        id: UUID = UUID(),
        name: String,
        bundleID: String? = nil,
        appName: String? = nil,
        weight: Double = 1.0,
        focusShortcut: HotkeySpec? = nil
    ) {
        self.id = id
        self.name = name
        self.bundleID = bundleID
        self.appName = appName
        self.weight = weight
        self.focusShortcut = focusShortcut
    }
}

/// Recursive layout tree: rows, columns, or a leaf slot.
indirect enum TileNode: Codable, Equatable, Hashable, Identifiable {
    case row(id: UUID, weight: Double, children: [TileNode])
    case column(id: UUID, weight: Double, children: [TileNode])
    case slot(SlotConfig)

    var id: UUID {
        switch self {
        case .row(let id, _, _), .column(let id, _, _):
            return id
        case .slot(let slot):
            return slot.id
        }
    }

    var weight: Double {
        switch self {
        case .row(_, let w, _), .column(_, let w, _):
            return w
        case .slot(let s):
            return s.weight
        }
    }

    private enum CodingKeys: String, CodingKey {
        case type, id, weight, children, slot
    }

    private enum Kind: String, Codable {
        case row, column, slot
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let type = try c.decode(Kind.self, forKey: .type)
        switch type {
        case .row:
            self = .row(
                id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
                weight: try c.decodeIfPresent(Double.self, forKey: .weight) ?? 1,
                children: try c.decode([TileNode].self, forKey: .children)
            )
        case .column:
            self = .column(
                id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
                weight: try c.decodeIfPresent(Double.self, forKey: .weight) ?? 1,
                children: try c.decode([TileNode].self, forKey: .children)
            )
        case .slot:
            self = .slot(try c.decode(SlotConfig.self, forKey: .slot))
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .row(let id, let weight, let children):
            try c.encode(Kind.row, forKey: .type)
            try c.encode(id, forKey: .id)
            try c.encode(weight, forKey: .weight)
            try c.encode(children, forKey: .children)
        case .column(let id, let weight, let children):
            try c.encode(Kind.column, forKey: .type)
            try c.encode(id, forKey: .id)
            try c.encode(weight, forKey: .weight)
            try c.encode(children, forKey: .children)
        case .slot(let slot):
            try c.encode(Kind.slot, forKey: .type)
            try c.encode(slot, forKey: .slot)
        }
    }

    /// Collect every leaf slot in depth-first order.
    func allSlots() -> [SlotConfig] {
        switch self {
        case .row(_, _, let children), .column(_, _, let children):
            return children.flatMap { $0.allSlots() }
        case .slot(let slot):
            return [slot]
        }
    }

    mutating func updateSlot(_ slot: SlotConfig) {
        switch self {
        case .slot(let existing) where existing.id == slot.id:
            self = .slot(slot)
        case .row(let id, let weight, var children):
            for i in children.indices {
                children[i].updateSlot(slot)
            }
            self = .row(id: id, weight: weight, children: children)
        case .column(let id, let weight, var children):
            for i in children.indices {
                children[i].updateSlot(slot)
            }
            self = .column(id: id, weight: weight, children: children)
        default:
            break
        }
    }

    mutating func setWeight(_ newWeight: Double) {
        switch self {
        case .row(let id, _, let children):
            self = .row(id: id, weight: newWeight, children: children)
        case .column(let id, _, let children):
            self = .column(id: id, weight: newWeight, children: children)
        case .slot(var slot):
            slot.weight = newWeight
            self = .slot(slot)
        }
    }
}

/// Layout for one physical display.
struct DisplayLayout: Codable, Identifiable, Equatable, Hashable {
    var id: UUID
    var matcher: DisplayMatcher
    var root: TileNode

    init(id: UUID = UUID(), matcher: DisplayMatcher, root: TileNode) {
        self.id = id
        self.matcher = matcher
        self.root = root
    }
}

/// A named, savable multi-display arrangement.
struct LayoutProfile: Codable, Identifiable, Equatable, Hashable {
    var id: UUID
    var name: String
    /// Gap between tiles, in points.
    var margin: Double
    var layouts: [DisplayLayout]
    var applyShortcut: HotkeySpec
    var autoApplyOnConnect: Bool
    var autoReapply: Bool

    init(
        id: UUID = UUID(),
        name: String,
        margin: Double = 8,
        layouts: [DisplayLayout],
        applyShortcut: HotkeySpec = .applyDefault,
        autoApplyOnConnect: Bool = true,
        autoReapply: Bool = true
    ) {
        self.id = id
        self.name = name
        self.margin = margin
        self.layouts = layouts
        self.applyShortcut = applyShortcut
        self.autoApplyOnConnect = autoApplyOnConnect
        self.autoReapply = autoReapply
    }

    func allSlots() -> [SlotConfig] {
        layouts.flatMap { $0.root.allSlots() }
    }
}

/// Root persisted store.
struct ConfigStore: Codable, Equatable {
    var profiles: [LayoutProfile]
    var activeProfileID: UUID?

    var activeProfile: LayoutProfile? {
        guard let id = activeProfileID else { return profiles.first }
        return profiles.first { $0.id == id } ?? profiles.first
    }
}

/// Assigned frame for a slot after layout math.
struct SlotFrame: Equatable {
    var slot: SlotConfig
    var frame: CGRect
}
