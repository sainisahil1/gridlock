import AppKit
import CoreGraphics

struct DisplayInfo: Identifiable, Equatable, Hashable {
    var id: UInt32 { displayID }
    let displayID: UInt32
    let name: String
    let isBuiltIn: Bool
    let isMain: Bool
    /// AppKit visible frame (excludes menu bar / Dock), global coords.
    let visibleFrame: CGRect
    let frame: CGRect

    var summary: String {
        let kind = isBuiltIn ? "MacBook" : "External"
        let main = isMain ? " · menu bar" : ""
        return "\(name) · \(kind)\(main) · \(Int(frame.width))×\(Int(frame.height))"
    }
}

enum DisplayService {
    static func currentDisplays() -> [DisplayInfo] {
        let mainID = CGMainDisplayID()
        return NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            let displayID = number.uint32Value
            let name = screen.localizedName
            return DisplayInfo(
                displayID: displayID,
                name: name,
                isBuiltIn: isBuiltInDisplay(displayID, name: name),
                isMain: displayID == mainID,
                visibleFrame: screen.visibleFrame,
                frame: screen.frame
            )
        }
    }

    static func isBuiltInDisplay(_ displayID: UInt32, name: String) -> Bool {
        if CGDisplayIsBuiltin(displayID) != 0 { return true }
        let lowered = name.lowercased()
        return lowered.contains("built-in") || lowered.contains("built in")
    }

    /// Resolve every layout onto a distinct screen. Specific display IDs are assigned first,
    /// then the MacBook screen, then an external screen. Two layouts never share one display
    /// while another unused display is connected.
    static func assignments(for layouts: [DisplayLayout], displays: [DisplayInfo]? = nil) -> [(DisplayLayout, DisplayInfo)] {
        let screens = displays ?? currentDisplays()
        var used = Set<UInt32>()
        var result: [(DisplayLayout, DisplayInfo)] = []

        func take(_ screen: DisplayInfo?) -> DisplayInfo? {
            guard let screen, !used.contains(screen.displayID) else { return nil }
            used.insert(screen.displayID)
            return screen
        }

        let ordered = layouts.enumerated().sorted { lhs, rhs in
            rank(lhs.element.matcher) < rank(rhs.element.matcher)
        }

        var resolved: [Int: DisplayInfo] = [:]
        for (index, layout) in ordered {
            let candidate: DisplayInfo?
            switch layout.matcher {
            case .displayID(let id):
                candidate = screens.first { $0.displayID == id && !used.contains($0.displayID) }
            case .builtIn:
                candidate = screens.first { $0.isBuiltIn && !used.contains($0.displayID) }
                    ?? screens.first { !$0.isMain && !used.contains($0.displayID) }
            case .anyExternal, .external:
                if case .external(let id) = layout.matcher, let id {
                    candidate = screens.first { $0.displayID == id && !used.contains($0.displayID) }
                        ?? screens.first { !$0.isBuiltIn && !used.contains($0.displayID) }
                } else {
                    candidate = screens.first { !$0.isBuiltIn && !used.contains($0.displayID) }
                        ?? screens.first { $0.isMain && !used.contains($0.displayID) && screens.contains(where: \.isBuiltIn) == false }
                }
            }
            if let screen = take(candidate) {
                resolved[index] = screen
            }
        }

        for (index, layout) in layouts.enumerated() {
            if let screen = resolved[index] {
                result.append((layout, screen))
            }
        }
        return result
    }

    /// Kept for callers that resolve one matcher. Prefer `assignments` when applying a profile.
    static func resolve(_ matcher: DisplayMatcher, from displays: [DisplayInfo]) -> DisplayInfo? {
        assignments(for: [DisplayLayout(matcher: matcher, root: .slot(SlotConfig(name: "probe")))], displays: displays).first?.1
    }

    static func connectionSignature() -> String {
        currentDisplays()
            .map { "\($0.displayID):\($0.isBuiltIn):\(Int($0.frame.width))x\(Int($0.frame.height))" }
            .sorted()
            .joined(separator: "|")
    }

    private static func rank(_ matcher: DisplayMatcher) -> Int {
        switch matcher {
        case .displayID: return 0
        case .external(let id): return id == nil ? 2 : 0
        case .builtIn: return 1
        case .anyExternal: return 2
        }
    }
}
