import SwiftUI

struct ProfileEditorView: View {
    @Binding var profile: LayoutProfile
    @Binding var selectedLayoutID: UUID?
    @ObservedObject var controller: LayoutController
    var onChange: () -> Void

    private var selectedLayoutIndex: Int? {
        guard let id = selectedLayoutID else { return profile.layouts.indices.first }
        return profile.layouts.firstIndex(where: { $0.id == id })
    }

    var body: some View {
        Form {
            Section("Profile") {
                TextField("Name", text: $profile.name)
                HStack {
                    Text("Margin (pt)")
                    Slider(value: $profile.margin, in: 0...40, step: 1)
                    Text("\(Int(profile.margin))")
                        .monospacedDigit()
                        .frame(width: 28, alignment: .trailing)
                }
                Toggle("Auto-apply when displays change", isOn: $profile.autoApplyOnConnect)
                Toggle("Re-apply after Mission Control / drift", isOn: $profile.autoReapply)
                Picker("Apply shortcut", selection: $profile.applyShortcut) {
                    ForEach(HotkeyPresets.applyOptions, id: \.self) { option in
                        Text(option.display).tag(option)
                    }
                }
            }

            Section("Displays in this profile") {
                ForEach(Array(profile.layouts.enumerated()), id: \.element.id) { index, layout in
                    Button {
                        selectedLayoutID = layout.id
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(matcherLabel(layout.matcher))
                                Text(slotSummary(layout.root))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if selectedLayoutID == layout.id {
                                Image(systemName: "checkmark.circle.fill")
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    Picker("Match display", selection: Binding(
                        get: { profile.layouts[index].matcher },
                        set: { profile.layouts[index].matcher = $0; onChange() }
                    )) {
                        Text("Built-in (MacBook)").tag(DisplayMatcher.builtIn)
                        Text("Any external").tag(DisplayMatcher.anyExternal)
                        ForEach(DisplayService.currentDisplays().filter { !$0.isBuiltIn }) { display in
                            Text(display.summary)
                                .tag(DisplayMatcher.displayID(display.displayID))
                        }
                    }
                }

                Button("Add display layout") {
                    let layout = DisplayLayout(
                        matcher: .anyExternal,
                        root: .slot(SlotConfig(name: "App", appName: "", weight: 1))
                    )
                    profile.layouts.append(layout)
                    selectedLayoutID = layout.id
                    onChange()
                }

                if profile.layouts.count > 1, let id = selectedLayoutID {
                    Button("Remove selected display layout", role: .destructive) {
                        profile.layouts.removeAll { $0.id == id }
                        selectedLayoutID = profile.layouts.first?.id
                        onChange()
                    }
                }
            }

            if let idx = selectedLayoutIndex {
                Section("Tile tree — \(matcherLabel(profile.layouts[idx].matcher))") {
                    TileTreeEditor(
                        node: $profile.layouts[idx].root,
                        onChange: onChange
                    )
                }
            }

            Section("Detected displays") {
                ForEach(DisplayService.currentDisplays()) { display in
                    Text(display.summary)
                }
            }

            if !controller.lastResultMessage.isEmpty {
                Section("Last apply") {
                    Text(controller.lastResultMessage)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .onChange(of: profile) { _, _ in
            onChange()
        }
    }

    private func matcherLabel(_ matcher: DisplayMatcher) -> String {
        switch matcher {
        case .builtIn: return "Built-in display"
        case .anyExternal: return "Any external display"
        case .external(let id):
            if let id { return "External \(id)" }
            return "External display"
        case .displayID(let id):
            if let info = DisplayService.currentDisplays().first(where: { $0.displayID == id }) {
                return info.name
            }
            return "Display \(id)"
        }
    }

    private func slotSummary(_ node: TileNode) -> String {
        let names = node.allSlots().map(\.name)
        return names.isEmpty ? "Empty" : names.joined(separator: " · ")
    }
}
