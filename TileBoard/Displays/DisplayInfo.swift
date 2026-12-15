import AppKit
import CoreGraphics

struct DisplayInfo: Identifiable, Equatable, Hashable {
    var id: UInt32 { displayID }
    let displayID: UInt32
    let name: String
    let isBuiltIn: Bool
    /// AppKit visible frame (excludes menu bar / Dock), global coords.
    let visibleFrame: CGRect
    let frame: CGRect

    var summary: String {
        let kind = isBuiltIn ? "Built-in" : "External"
        return "\(name) · \(kind) · \(Int(frame.width))×\(Int(frame.height))"
    }
}

enum DisplayService {
    static func currentDisplays() -> [DisplayInfo] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            let displayID = number.uint32Value
            let name = screen.localizedName
            let builtIn = CGDisplayIsBuiltin(displayID) != 0
            return DisplayInfo(
                displayID: displayID,
                name: name,
                isBuiltIn: builtIn,
                visibleFrame: screen.visibleFrame,
                frame: screen.frame
            )
        }
    }

    /// Pick a concrete screen for a matcher given the current display set.
    static func resolve(_ matcher: DisplayMatcher, from displays: [DisplayInfo]) -> DisplayInfo? {
        switch matcher {
        case .builtIn:
            return displays.first(where: \.isBuiltIn) ?? displays.first
        case .anyExternal:
            return displays.first(where: { !$0.isBuiltIn })
        case .external(let id):
            if let id, let match = displays.first(where: { $0.displayID == id }) {
                return match
            }
            return displays.first(where: { !$0.isBuiltIn })
        case .displayID(let id):
            return displays.first(where: { $0.displayID == id })
        }
    }

    /// Fingerprint of connected displays for change detection.
    static func connectionSignature() -> String {
        currentDisplays()
            .map { "\($0.displayID):\($0.isBuiltIn):\(Int($0.frame.width))x\(Int($0.frame.height))" }
            .sorted()
            .joined(separator: "|")
    }
}
