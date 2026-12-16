import AppKit
import Foundation

struct SlotAssignment: Equatable {
    var slotID: UUID
    var frame: CGRect
}

struct LayoutApplyResult: Equatable {
    var placed: Int
    var missingSlots: [String]
    var assigned: [SlotAssignment]

    static let empty = LayoutApplyResult(placed: 0, missingSlots: [], assigned: [])
}

/// Applies a profile to the current display + window set.
@MainActor
final class LayoutEngine {
    private(set) var lastAssignment: [UUID: CGRect] = [:]

    @discardableResult
    func apply(_ profile: LayoutProfile) -> LayoutApplyResult {
        guard AccessibilityPermission.isGranted else {
            AccessibilityPermission.requestIfNeeded()
            return .empty
        }

        let placements = DisplayService.assignments(for: profile.layouts)
        var pool = WindowEnumerator.allWindows()
        var placed = 0
        var missing: [String] = []
        var assigned: [SlotAssignment] = []
        var nextAssignment: [UUID: CGRect] = [:]
        var moves: [(AXWindow, CGRect)] = []

        for (layout, display) in placements {
            let frames = FrameMath.layout(
                root: layout.root,
                in: display.visibleFrame,
                margin: CGFloat(profile.margin)
            )

            for slotFrame in frames {
                if let window = WindowEnumerator.takeWindow(for: slotFrame.slot, preferring: display, from: &pool) {
                    moves.append((window, slotFrame.frame))
                    placed += 1
                    assigned.append(SlotAssignment(slotID: slotFrame.slot.id, frame: slotFrame.frame))
                    nextAssignment[slotFrame.slot.id] = slotFrame.frame
                } else {
                    missing.append("\(slotFrame.slot.name) on \(display.name)")
                }
            }
        }

        // Move every display in one pass so a later screen is not skipped after the first screen is tiled.
        for (window, frame) in moves {
            window.prepareForTiling()
            _ = window.setAppKitFrame(frame)
        }

        lastAssignment = nextAssignment
        return LayoutApplyResult(placed: placed, missingSlots: missing, assigned: assigned)
    }

    /// Whether currently matched windows have drifted from the last applied frames.
    func hasDrifted(tolerance: CGFloat = 24) -> Bool {
        guard !lastAssignment.isEmpty else { return false }

        var pool = WindowEnumerator.allWindows()
        // Rebuild expected slots from last assignment keys only — need profile for matchers.
        // Drift check compares any window we previously placed if we can find it by scanning
        // remaining windows against stored frames (approximate).
        for (_, expected) in lastAssignment {
            // Find a window whose current AppKit frame is near expected; if none near, drifted.
            let near = pool.contains { win in
                guard let ax = win.frame else { return false }
                let appKit = AXWindow.axToAppKit(ax)
                return hypot(appKit.midX - expected.midX, appKit.midY - expected.midY) < tolerance
                    && abs(appKit.width - expected.width) < tolerance
                    && abs(appKit.height - expected.height) < tolerance
            }
            if !near {
                return true
            }
        }
        return false
    }

    func focus(slot: SlotConfig) {
        var pool = WindowEnumerator.allWindows()
        if let window = WindowEnumerator.takeWindow(for: slot, from: &pool) {
            window.focus()
            return
        }
        if let bundleID = slot.bundleID,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            return
        }
        if let name = slot.appName {
            let appURL = URL(fileURLWithPath: "/Applications/\(name).app")
            if FileManager.default.fileExists(atPath: appURL.path) {
                NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
            }
        }
    }
}
