import SwiftUI
import AppKit

struct MenuBarView: View {
    @ObservedObject var appModel: AppModel

    private var config: ConfigManager { appModel.config }
    private var controller: LayoutController { appModel.controller }

    var body: some View {
        Group {
            if let profile = config.activeProfile {
                Text("Profile: \(profile.name)")
                Button("Apply Layout (\(profile.applyShortcut.display))") {
                    controller.applyActiveProfile()
                }
            } else {
                Text("No profile")
            }

            Divider()

            if !controller.accessibilityGranted {
                Button("Grant Accessibility…") {
                    controller.requestAccessibility()
                    AccessibilityPermission.openSystemSettings()
                }
            }

            if !controller.lastResultMessage.isEmpty {
                Text(controller.lastResultMessage)
            }

            Divider()

            Menu("Switch Profile") {
                ForEach(config.store.profiles) { profile in
                    Button {
                        config.setActiveProfile(id: profile.id)
                        controller.refreshHotkeys()
                    } label: {
                        if profile.id == config.store.activeProfileID {
                            Text("✓ \(profile.name)")
                        } else {
                            Text(profile.name)
                        }
                    }
                }
            }

            Button("Settings…") {
                openSettings()
            }

            Divider()

            Button("Quit TileBoard") {
                NSApplication.shared.terminate(nil)
            }
        }
        .onAppear {
            controller.refreshAccessibilityStatus()
        }
    }

    private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if #available(macOS 14.0, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
}
