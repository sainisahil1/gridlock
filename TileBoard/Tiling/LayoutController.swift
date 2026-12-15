import AppKit
import Foundation

/// Coordinates apply, hotkeys, display-connect auto-apply, and Mission Control re-apply.
@MainActor
final class LayoutController: ObservableObject {
    let config: ConfigManager
    let engine = LayoutEngine()
    private let hotkeys = HotkeyManager()

    @Published var lastResultMessage: String = ""
    @Published var accessibilityGranted: Bool = AccessibilityPermission.isGranted

    private var displaySignature: String = ""
    private var reapplyTimer: Timer?
    private var driftTimer: Timer?
    private var suppressDriftUntil: Date = .distantPast
    private var observers: [NSObjectProtocol] = []

    init(config: ConfigManager) {
        self.config = config
        self.displaySignature = DisplayService.connectionSignature()
        refreshHotkeys()
        observeNotifications()
        startDriftMonitor()
    }

    func shutdown() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        reapplyTimer?.invalidate()
        driftTimer?.invalidate()
        hotkeys.stop()
    }

    func refreshAccessibilityStatus() {
        accessibilityGranted = AccessibilityPermission.isGranted
    }

    func requestAccessibility() {
        AccessibilityPermission.requestIfNeeded()
        refreshAccessibilityStatus()
    }

    @discardableResult
    func applyActiveProfile() -> LayoutApplyResult {
        refreshAccessibilityStatus()
        guard let profile = config.activeProfile else {
            lastResultMessage = "No active profile"
            return .empty
        }
        let result = engine.apply(profile)
        suppressDriftUntil = Date().addingTimeInterval(1.5)
        if result.placed == 0 && !AccessibilityPermission.isGranted {
            lastResultMessage = "Grant Accessibility permission, then Apply again"
        } else if result.missingSlots.isEmpty {
            lastResultMessage = "Placed \(result.placed) window(s)"
        } else {
            lastResultMessage = "Placed \(result.placed); missing: \(result.missingSlots.joined(separator: ", "))"
        }
        return result
    }

    func focusSlot(_ slot: SlotConfig) {
        engine.focus(slot: slot)
    }

    func refreshHotkeys() {
        hotkeys.unregisterAll()
        guard let profile = config.activeProfile else { return }

        _ = hotkeys.register(profile.applyShortcut) { [weak self] in
            Task { @MainActor in self?.applyActiveProfile() }
        }

        for slot in profile.allSlots() {
            guard let shortcut = slot.focusShortcut else { continue }
            let captured = slot
            _ = hotkeys.register(shortcut) { [weak self] in
                Task { @MainActor in self?.focusSlot(captured) }
            }
        }
    }

    private func observeNotifications() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.screensChanged() }
        })
        observers.append(center.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.scheduleReapplyIfNeeded(reason: "space") }
        })
        observers.append(center.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshAccessibilityStatus() }
        })
    }

    private func screensChanged() {
        let next = DisplayService.connectionSignature()
        let changed = next != displaySignature
        displaySignature = next
        guard changed else { return }
        guard let profile = config.activeProfile, profile.autoApplyOnConnect else { return }

        reapplyTimer?.invalidate()
        reapplyTimer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.applyActiveProfile()
            }
        }
    }

    private func startDriftMonitor() {
        driftTimer?.invalidate()
        driftTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkDrift()
            }
        }
    }

    private func checkDrift() {
        guard let profile = config.activeProfile, profile.autoReapply else { return }
        guard Date() > suppressDriftUntil else { return }
        guard !engine.lastAssignment.isEmpty else { return }
        if engine.hasDrifted() {
            scheduleReapplyIfNeeded(reason: "drift")
        }
    }

    private func scheduleReapplyIfNeeded(reason: String) {
        guard let profile = config.activeProfile, profile.autoReapply else { return }
        reapplyTimer?.invalidate()
        reapplyTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: false) { [weak self] _ in
            Task { @MainActor in
                _ = self?.applyActiveProfile()
                self?.lastResultMessage = "Re-applied after \(reason)"
            }
        }
    }
}
