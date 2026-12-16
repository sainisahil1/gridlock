import ApplicationServices
import AppKit

enum AccessibilityPermission {
    static var isGranted: Bool {
        AXIsProcessTrusted()
    }

    /// Prompts the user (once) to grant Accessibility access in System Settings.
    @discardableResult
    static func requestIfNeeded() -> Bool {
        if isGranted { return true }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func openSystemSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility")
        if let url {
            NSWorkspace.shared.open(url)
        }
    }
}
