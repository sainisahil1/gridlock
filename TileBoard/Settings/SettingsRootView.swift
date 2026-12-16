import SwiftUI
import AppKit

struct SettingsRootView: View {
    @ObservedObject var appModel: AppModel
    @State private var selectedProfileID: UUID?
    @State private var selectedLayoutID: UUID?
    @State private var exportURLPresented = false
    @State private var importPresented = false

    private var config: ConfigManager { appModel.config }
    private var controller: LayoutController { appModel.controller }

    private var selectedProfile: Binding<LayoutProfile>? {
        guard let id = selectedProfileID ?? config.store.activeProfileID else { return nil }
        guard config.store.profiles.contains(where: { $0.id == id }) else { return nil }
        return Binding(
            get: {
                config.store.profiles.first(where: { $0.id == id })
                    ?? LayoutProfile(name: "Missing", layouts: [])
            },
            set: { config.upsertProfile($0); controller.refreshHotkeys() }
        )
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedProfileID) {
                Section("Profiles") {
                    ForEach(config.store.profiles) { profile in
                        Text(profile.name)
                            .tag(profile.id)
                    }
                    .onDelete(perform: deleteProfiles)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 220)
            .toolbar {
                ToolbarItem {
                    Button {
                        addProfile()
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        } detail: {
            if let binding = selectedProfile {
                ProfileEditorView(
                    profile: binding,
                    selectedLayoutID: $selectedLayoutID,
                    controller: controller,
                    onChange: {
                        controller.refreshHotkeys()
                    }
                )
            } else {
                ContentUnavailableView(
                    "Select a Profile",
                    systemImage: "rectangle.split.3x1",
                    description: Text("Profiles define tile trees per display. Nothing is hardcoded — edit freely.")
                )
            }
        }
        .onAppear {
            selectedProfileID = config.store.activeProfileID ?? config.store.profiles.first?.id
            selectedLayoutID = config.activeProfile?.layouts.first?.id
            controller.refreshAccessibilityStatus()
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
        }
        .onDisappear {
            // Return to menu-bar-only once Settings closes.
            let stillOpen = NSApp.windows.contains { $0.isVisible && $0.title.localizedCaseInsensitiveContains("Settings") }
            if !stillOpen {
                NSApp.setActivationPolicy(.accessory)
            }
        }
        .toolbar {
            ToolbarItemGroup {
                if !controller.accessibilityGranted {
                    Button("Grant Accessibility") {
                        controller.requestAccessibility()
                        AccessibilityPermission.openSystemSettings()
                    }
                }
                Button("Apply Now") {
                    if let id = selectedProfileID {
                        config.setActiveProfile(id: id)
                    }
                    controller.refreshHotkeys()
                    controller.applyActiveProfile()
                }
                Button("Export…", action: exportJSON)
                Button("Import…", action: importJSON)
            }
        }
    }

    private func addProfile() {
        var seed = SeedProfile.office()
        seed.id = UUID()
        seed.name = "New Profile"
        // Fresh IDs for nested layouts/slots would be nicer; regenerate via encode round-trip.
        config.upsertProfile(seed)
        selectedProfileID = seed.id
        config.setActiveProfile(id: seed.id)
        controller.refreshHotkeys()
    }

    private func deleteProfiles(at offsets: IndexSet) {
        let ids = offsets.map { config.store.profiles[$0].id }
        for id in ids {
            config.deleteProfile(id: id)
        }
        selectedProfileID = config.store.activeProfileID
        controller.refreshHotkeys()
    }

    private func exportJSON() {
        guard let data = try? config.exportJSON() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "tileboard-config.json"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            try? data.write(to: url)
        }
    }

    private func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.begin { response in
            guard response == .OK, let url = panel.url,
                  let data = try? Data(contentsOf: url) else { return }
            try? config.importJSON(data)
            selectedProfileID = config.store.activeProfileID
            controller.refreshHotkeys()
        }
    }
}
