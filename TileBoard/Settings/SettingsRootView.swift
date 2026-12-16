import SwiftUI
import AppKit

struct SettingsRootView: View {
    @ObservedObject var appModel: AppModel
    @State private var selectedProfileID: UUID?
    @State private var confirmDelete = false

    private var config: ConfigManager { appModel.config }
    private var controller: LayoutController { appModel.controller }

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                List(selection: $selectedProfileID) {
                    ForEach(config.store.profiles) { profile in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.name)
                                .font(.body.weight(.medium))
                            Text(profile.id == config.store.activeProfileID ? "Active" : "\(profile.layouts.count) display(s)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .tag(profile.id)
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.sidebar)

                HStack {
                    Button {
                        addProfile()
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    Spacer()
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .disabled(selectedProfileID == nil)
                }
                .padding(10)
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230)
        } detail: {
            if let id = selectedProfileID, config.store.profiles.contains(where: { $0.id == id }) {
                ProfileEditorView(
                    profileID: id,
                    config: config,
                    controller: controller
                )
            } else {
                ContentUnavailableView(
                    "Select a profile",
                    systemImage: "rectangle.split.3x1",
                    description: Text("Choose a profile on the left, or add a new one.")
                )
            }
        }
        .navigationTitle("TileBoard Settings")
        .onAppear {
            selectedProfileID = config.store.activeProfileID ?? config.store.profiles.first?.id
            controller.refreshAccessibilityStatus()
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
        }
        .onDisappear {
            let stillOpen = NSApp.windows.contains { $0.isVisible && $0.title.localizedCaseInsensitiveContains("Settings") }
            if !stillOpen {
                NSApp.setActivationPolicy(.accessory)
            }
        }
        .toolbar {
            ToolbarItemGroup {
                if !controller.accessibilityGranted {
                    Button("Grant access") {
                        controller.requestAccessibility()
                        AccessibilityPermission.openSystemSettings()
                    }
                }
                Button("Apply layout") {
                    if let id = selectedProfileID {
                        config.setActiveProfile(id: id)
                    }
                    controller.refreshHotkeys()
                    controller.applyActiveProfile()
                }
                .keyboardShortcut(.defaultAction)
                Button("Export…", action: exportJSON)
                Button("Import…", action: importJSON)
            }
        }
        .confirmationDialog(
            "Delete this profile?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete Profile", role: .destructive, action: deleteSelectedProfile)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the selected profile. Other profiles are kept.")
        }
    }

    private func addProfile() {
        var seed = SeedProfile.office()
        seed.id = UUID()
        seed.name = "New Profile"
        config.upsertProfile(seed)
        selectedProfileID = seed.id
        config.setActiveProfile(id: seed.id)
        controller.refreshHotkeys()
    }

    private func deleteSelectedProfile() {
        guard let id = selectedProfileID else { return }
        config.deleteProfile(id: id)
        selectedProfileID = config.store.activeProfileID ?? config.store.profiles.first?.id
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
