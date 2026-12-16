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
                Button("Grant Device Control access…") {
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

            SettingsLink {
                Text("Settings…")
            }
            .simultaneousGesture(TapGesture().onEnded {
                bringSettingsForward()
            })

            Divider()

            Button("Quit TileBoard") {
                NSApplication.shared.terminate(nil)
            }
        }
        .onAppear {
            controller.refreshAccessibilityStatus()
        }
    }

    private func bringSettingsForward() {
        // Menu-bar apps are accessory processes; Settings windows stay hidden unless the app is activated.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            for window in NSApp.windows where window.title.localizedCaseInsensitiveContains("Settings")
                || window.title.localizedCaseInsensitiveContains("TileBoard") {
                window.makeKeyAndOrderFront(nil)
            }
        }
    }
}
