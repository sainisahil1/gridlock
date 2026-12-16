import AppKit
import Foundation

/// Coordinates apply, hotkeys, display-connect auto-apply, and Mission Control re-apply.
///
/// Idle design: no continuous Accessibility polling. Re-apply is event-driven
/// (display change, Space change, app activation after Mission Control) with
/// coalesced one-shot timers only.
@MainActor
final class LayoutController: ObservableObject {
    let config: ConfigManager
    let engine = LayoutEngine()
    private let hotkeys = HotkeyManager()

    @Published var lastResultMessage: String = ""
    @Published var accessibilityGranted: Bool = AccessibilityPermission.isGranted

    private var displaySignature: String = ""
    private var coalesceTimer: Timer?
    private var suppressDriftUntil: Date = .distantPast
    private var observers: [NSObjectProtocol] = []
    private var didInstallTerminateHook = false

    init(config: ConfigManager) {
        self.config = config
        self.displaySignature = DisplayService.connectionSignature()
        refreshHotkeys()
        observeNotifications()
        installTerminateHook()
    }

    func shutdown() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        coalesceTimer?.invalidate()
        coalesceTimer = nil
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
        if !AccessibilityPermission.isGranted {
            lastResultMessage = "Permission is not active. In Device Control and Data Access, turn TileBoard on, then quit and reopen."
        } else if result.missingSlots.isEmpty {
            lastResultMessage = "Placed \(result.placed) window(s) across \(DisplayService.assignments(for: profile.layouts).count) display(s)"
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
            self?.applyActiveProfile()
        }

        for slot in profile.allSlots() {
            guard let shortcut = slot.focusShortcut else { continue }
            let captured = slot
            _ = hotkeys.register(shortcut) { [weak self] in
                self?.focusSlot(captured)
            }
        }
    }

    // MARK: - Notifications (event-driven; no polling loop)

    private func observeNotifications() {
        let center = NotificationCenter.default

        observers.append(center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.screensChanged()
        })

        observers.append(center.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.scheduleReapplyIfNeeded(reason: "space", delay: 0.6)
        })

        // Mission Control / Cmd-Tab often ends with this app or others becoming active again.
        observers.append(center.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshAccessibilityStatus()
            self?.scheduleReapplyIfNeeded(reason: "activation", delay: 0.4)
        })

        observers.append(center.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.scheduleReapplyIfNeeded(reason: "wake", delay: 1.0)
        })
    }

    private func installTerminateHook() {
        guard !didInstallTerminateHook else { return }
        didInstallTerminateHook = true
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.shutdown()
        })
    }

    private func screensChanged() {
        let next = DisplayService.connectionSignature()
        let changed = next != displaySignature
        displaySignature = next
        guard changed else { return }
        guard let profile = config.activeProfile, profile.autoApplyOnConnect else { return }
        scheduleApply(reason: "display", delay: 0.8)
    }

    /// Re-apply only if auto-reapply is on, we have a prior layout, and frames drifted.
    private func scheduleReapplyIfNeeded(reason: String, delay: TimeInterval) {
        guard let profile = config.activeProfile, profile.autoReapply else { return }
        guard Date() > suppressDriftUntil else { return }
        guard !engine.lastAssignment.isEmpty else { return }

        coalesceTimer?.invalidate()
        coalesceTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                guard Date() > self.suppressDriftUntil else { return }
                guard self.engine.hasDrifted() else { return }
                _ = self.applyActiveProfile()
                self.lastResultMessage = "Re-applied after \(reason)"
            }
        }
    }

    private func scheduleApply(reason: String, delay: TimeInterval) {
        coalesceTimer?.invalidate()
        coalesceTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                _ = self.applyActiveProfile()
                self.lastResultMessage = "Applied after \(reason)"
            }
        }
    }
}
