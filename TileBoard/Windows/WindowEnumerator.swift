import AppKit
import ApplicationServices

enum WindowEnumerator {
    /// All standard, non-minimized windows of regular apps.
    static func allWindows() -> [AXWindow] {
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isTerminated
        }

        var windows: [AXWindow] = []
        for app in apps {
            let appElement = AXUIElementCreateApplication(app.processIdentifier)
            var value: AnyObject?
            guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value) == .success,
                  let list = value as? [AXUIElement] else { continue }

            for element in list {
                let win = AXWindow(
                    element: element,
                    pid: app.processIdentifier,
                    bundleID: app.bundleIdentifier,
                    appName: app.localizedName ?? app.bundleURL?.deletingPathExtension().lastPathComponent ?? ""
                )
                if win.isStandardWindow {
                    windows.append(win)
                }
            }
        }
        return windows
    }

    /// Match a slot to a window. Consumes from `pool` so the same window is not reused.
    static func takeWindow(for slot: SlotConfig, from pool: inout [AXWindow]) -> AXWindow? {
        let index = pool.firstIndex { window in
            matches(slot, window: window)
        }
        guard let index else { return nil }
        return pool.remove(at: index)
    }

    static func matches(_ slot: SlotConfig, window: AXWindow) -> Bool {
        if let bundleID = slot.bundleID, !bundleID.isEmpty,
           let winBundle = window.bundleID,
           winBundle.caseInsensitiveCompare(bundleID) == .orderedSame {
            return true
        }
        if let name = slot.appName, !name.isEmpty {
            return window.appName.localizedCaseInsensitiveContains(name)
        }
        return false
    }

    static func runningAppChoices() -> [(name: String, bundleID: String)] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app in
                guard let name = app.localizedName, let id = app.bundleIdentifier else { return nil }
                return (name, id)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
