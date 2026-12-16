import AppKit
import ApplicationServices

/// Thin wrapper around an Accessibility window element.
struct AXWindow {
    let element: AXUIElement
    let pid: pid_t
    let bundleID: String?
    let appName: String

    var title: String {
        copyStringAttribute(kAXTitleAttribute as String) ?? ""
    }

    var role: String {
        copyStringAttribute(kAXRoleAttribute as String) ?? ""
    }

    var subrole: String {
        copyStringAttribute(kAXSubroleAttribute as String) ?? ""
    }

    var isStandardWindow: Bool {
        guard role == (kAXWindowRole as String) else { return false }
        // Skip sheet / dialog-like chrome when identifiable.
        if subrole == (kAXDialogSubrole as String) { return false }
        return !isMinimized
    }

    var isMinimized: Bool {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXMinimizedAttribute as CFString, &value) == .success,
              let number = value as? NSNumber else { return false }
        return number.boolValue
    }

    var frame: CGRect? {
        guard let position = copyCGPoint(kAXPositionAttribute as String),
              let size = copyCGSize(kAXSizeAttribute as String) else { return nil }
        // AX position is top-left in global Quartz screen space (Y down from top of main).
        return CGRect(x: position.x, y: position.y, width: size.width, height: size.height)
    }

    func prepareForTiling() {
        if isMinimized {
            AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }
        // Full-screen windows ignore frame changes until they leave the full-screen space.
        AXUIElementSetAttributeValue(element, "AXFullScreen" as CFString, kCFBooleanFalse)
    }

    /// Set frame using AppKit-style rect (origin bottom-left, global).
    @discardableResult
    func setAppKitFrame(_ appKitFrame: CGRect) -> Bool {
        let quartz = Self.appKitToAX(appKitFrame)
        return setAXFrame(quartz)
    }

    @discardableResult
    func setAXFrame(_ quartzFrame: CGRect) -> Bool {
        var pos = CGPoint(x: quartzFrame.minX, y: quartzFrame.minY)
        var size = CGSize(width: quartzFrame.width, height: quartzFrame.height)
        guard let posValue = AXValueCreate(.cgPoint, &pos),
              let sizeValue = AXValueCreate(.cgSize, &size) else { return false }

        let posStatus = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, posValue)
        let sizeStatus = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue)
        // Some apps need size then position again.
        _ = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, posValue)
        return posStatus == .success && sizeStatus == .success
    }

    func focus() {
        AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        if let app = NSRunningApplication(processIdentifier: pid) {
            app.activate(options: [.activateIgnoringOtherApps])
        }
    }

    // MARK: - Attribute helpers

    private func copyStringAttribute(_ name: String) -> String? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? String
    }

    private func copyCGPoint(_ name: String) -> CGPoint? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        guard AXValueGetValue((value as! AXValue), .cgPoint, &point) else { return nil }
        return point
    }

    private func copyCGSize(_ name: String) -> CGSize? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        guard AXValueGetValue((value as! AXValue), .cgSize, &size) else { return nil }
        return size
    }

    /// Convert AppKit global frame (Y up from bottom of main) to AX frame (Y down from top of main).
    static func appKitToAX(_ rect: CGRect) -> CGRect {
        let primaryHeight = primaryScreenHeight()
        let top = primaryHeight - rect.maxY
        return CGRect(x: rect.minX, y: top, width: rect.width, height: rect.height)
    }

    static func axToAppKit(_ rect: CGRect) -> CGRect {
        let primaryHeight = primaryScreenHeight()
        let bottom = primaryHeight - rect.maxY
        return CGRect(x: rect.minX, y: bottom, width: rect.width, height: rect.height)
    }

    /// AppKit global coordinates are relative to the screen whose origin is (0, 0), not merely screens.first.
    private static func primaryScreenHeight() -> CGFloat {
        if let primary = NSScreen.screens.first(where: { $0.frame.origin == .zero }) {
            return primary.frame.height
        }
        return NSScreen.screens.first?.frame.height ?? CGDisplayBounds(CGMainDisplayID()).height
    }
}
