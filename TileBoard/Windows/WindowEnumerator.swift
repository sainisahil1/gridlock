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
        takeWindow(for: slot, preferring: nil, from: &pool)
    }

    /// Prefer a matching window that is already on `display`, then any other match.
    static func takeWindow(for slot: SlotConfig, preferring display: DisplayInfo?, from pool: inout [AXWindow]) -> AXWindow? {
        let matches = pool.indices.filter { matches(slot, window: pool[$0]) }
        guard !matches.isEmpty else { return nil }

        let chosen: Int
        if let display {
            chosen = matches.first { index in
                guard let ax = pool[index].frame else { return false }
                let appKit = AXWindow.axToAppKit(ax)
                return display.frame.insetBy(dx: -2, dy: -2).contains(CGPoint(x: appKit.midX, y: appKit.midY))
            } ?? matches[0]
        } else {
            chosen = matches[0]
        }
        return pool.remove(at: chosen)
    }

    static func matches(_ slot: SlotConfig, window: AXWindow) -> Bool {
        if let bundleID = slot.bundleID, !bundleID.isEmpty,
           let winBundle = window.bundleID,
           winBundle.caseInsensitiveCompare(bundleID) == .orderedSame {
            return true
        }
        if let name = slot.appName, !name.isEmpty {
            if window.appName.localizedCaseInsensitiveContains(name) { return true }
            // Grok Build still uses the Cursor bundle, and older profiles stored the app name Cursor.
            if name.compare("Cursor", options: .caseInsensitive) == .orderedSame,
               window.appName.localizedCaseInsensitiveContains("Grok Build") {
                return true
            }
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
