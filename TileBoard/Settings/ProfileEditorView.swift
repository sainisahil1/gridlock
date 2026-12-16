import SwiftUI

struct ProfileEditorView: View {
    let profileID: UUID
    @ObservedObject var config: ConfigManager
    @ObservedObject var controller: LayoutController

    /// Local copy so sliders and text fields can update while dragging, without the saved profile resetting the control.
    @State private var draft: LayoutProfile?
    @State private var marginDraft: Double = 8

    var body: some View {
        Group {
            if draft != nil {
                editor
            } else {
                ProgressView()
            }
        }
        .onAppear(perform: loadDraft)
        .onChange(of: profileID) { _, _ in loadDraft() }
    }

    private var editor: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                marginCard
                behaviorCard
                ForEach(draft?.layouts ?? []) { layout in
                    displayCard(layoutID: layout.id)
                }
                Button("Add display") {
                    guard var current = draft else { return }
                    current.layouts.append(
                        DisplayLayout(
                            matcher: current.layouts.contains(where: { $0.matcher == .builtIn }) ? .anyExternal : .builtIn,
                            root: .row(id: UUID(), weight: 1, children: [
                                .slot(SlotConfig(name: "App", weight: 1))
                            ])
                        )
                    )
                    commit(current, refreshHotkeys: false)
                }
                detectedDisplays
                if !controller.lastResultMessage.isEmpty {
                    Text(controller.lastResultMessage)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
            .frame(maxWidth: 860, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Profile")
                .font(.title2.weight(.semibold))
            TextField("Profile name", text: nameBinding)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
            Text("Apply tiles every display in this profile at once: the MacBook screen and the external screen.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var marginCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Gap between windows")
                    .font(.headline)
                Spacer()
                Text("\(Int(marginDraft)) pt")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            HStack {
                Slider(value: $marginDraft, in: 0...40, step: 1)
                    .onChange(of: marginDraft) { _, newValue in
                        guard var current = draft, current.margin != newValue else { return }
                        current.margin = newValue
                        draft = current
                        config.upsertProfile(current)
                    }
                Stepper("", value: $marginDraft, in: 0...40, step: 1)
                    .labelsHidden()
            }
            Text("The gap updates while you drag.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    }

    private var behaviorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("When to apply")
                .font(.headline)
            Toggle("Apply when a display is connected or disconnected", isOn: boolBinding(\.autoApplyOnConnect))
            Toggle("Restore the layout after Mission Control", isOn: boolBinding(\.autoReapply))
            Picker("Apply shortcut", selection: shortcutBinding) {
                ForEach(HotkeyPresets.applyOptions, id: \.self) { option in
                    Text(option.display).tag(option)
                }
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    }

    private func displayCard(layoutID: UUID) -> some View {
        let layout = draft?.layouts.first(where: { $0.id == layoutID })
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(layout.map { title(for: $0.matcher) } ?? "Display")
                    .font(.title3.weight(.semibold))
                Spacer()
                if (draft?.layouts.count ?? 0) > 1 {
                    Button("Remove display", role: .destructive) {
                        guard var current = draft else { return }
                        current.layouts.removeAll { $0.id == layoutID }
                        commit(current, refreshHotkeys: true)
                    }
                }
            }

            Picker("Use this layout on", selection: matcherBinding(layoutID)) {
                Text("MacBook screen").tag(DisplayMatcher.builtIn)
                Text("External screen").tag(DisplayMatcher.anyExternal)
                ForEach(DisplayService.currentDisplays()) { display in
                    Text(display.summary).tag(DisplayMatcher.displayID(display.displayID))
                }
            }

            if let layout {
                Text(arrangementSummary(layout.root))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Add app") {
                    addApp(to: layoutID)
                }
                TileTreeEditor(
                    node: rootBinding(layoutID),
                    onChange: { persistDraft(refreshHotkeys: true) }
                )
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.08))
        )
    }

    private var detectedDisplays: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Connected displays")
                .font(.headline)
            ForEach(DisplayService.currentDisplays()) { display in
                Text(display.summary)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var nameBinding: Binding<String> {
        Binding(
            get: { draft?.name ?? "" },
            set: { newValue in
                guard var current = draft else { return }
                current.name = newValue
                commit(current, refreshHotkeys: false)
            }
        )
    }

    private var shortcutBinding: Binding<HotkeySpec> {
        Binding(
            get: { draft?.applyShortcut ?? .applyDefault },
            set: { newValue in
                guard var current = draft else { return }
                current.applyShortcut = newValue
                commit(current, refreshHotkeys: true)
            }
        )
    }

    private func boolBinding(_ keyPath: WritableKeyPath<LayoutProfile, Bool>) -> Binding<Bool> {
        Binding(
            get: { draft?[keyPath: keyPath] ?? false },
            set: { newValue in
                guard var current = draft else { return }
                current[keyPath: keyPath] = newValue
                commit(current, refreshHotkeys: false)
            }
        )
    }

    private func matcherBinding(_ layoutID: UUID) -> Binding<DisplayMatcher> {
        Binding(
            get: { draft?.layouts.first(where: { $0.id == layoutID })?.matcher ?? .anyExternal },
            set: { newValue in
                guard var current = draft, let index = current.layouts.firstIndex(where: { $0.id == layoutID }) else { return }
                current.layouts[index].matcher = newValue
                commit(current, refreshHotkeys: false)
            }
        )
    }

    private func rootBinding(_ layoutID: UUID) -> Binding<TileNode> {
        Binding(
            get: {
                draft?.layouts.first(where: { $0.id == layoutID })?.root
                    ?? .slot(SlotConfig(name: "App"))
            },
            set: { newValue in
                guard var current = draft, let index = current.layouts.firstIndex(where: { $0.id == layoutID }) else { return }
                current.layouts[index].root = newValue
                draft = current
            }
        )
    }

    private func loadDraft() {
        guard let profile = config.store.profiles.first(where: { $0.id == profileID }) else {
            draft = nil
            return
        }
        draft = profile
        marginDraft = profile.margin
    }

    private func commit(_ profile: LayoutProfile, refreshHotkeys: Bool) {
        draft = profile
        marginDraft = profile.margin
        config.upsertProfile(profile)
        if refreshHotkeys {
            controller.refreshHotkeys()
        }
    }

    /// Adds another app tile to this display. A single-app layout becomes a side-by-side row.
    private func addApp(to layoutID: UUID) {
        guard var current = draft,
              let index = current.layouts.firstIndex(where: { $0.id == layoutID }) else { return }
        let newSlot = TileNode.slot(SlotConfig(name: "App", weight: 1))
        switch current.layouts[index].root {
        case .slot:
            current.layouts[index].root = .row(
                id: UUID(),
                weight: 1,
                children: [current.layouts[index].root, newSlot]
            )
        case .row(let id, let weight, var children):
            children.append(newSlot)
            current.layouts[index].root = .row(id: id, weight: weight, children: children)
        case .column(let id, let weight, var children):
            children.append(newSlot)
            current.layouts[index].root = .column(id: id, weight: weight, children: children)
        }
        commit(current, refreshHotkeys: true)
    }

    private func persistDraft(refreshHotkeys: Bool) {
        guard let draft else { return }
        config.upsertProfile(draft)
        if refreshHotkeys {
            controller.refreshHotkeys()
        }
    }

    private func title(for matcher: DisplayMatcher) -> String {
        switch matcher {
        case .builtIn: return "MacBook screen"
        case .anyExternal, .external: return "External screen"
        case .displayID(let id):
            return DisplayService.currentDisplays().first(where: { $0.displayID == id })?.name ?? "Selected display"
        }
    }

    private func arrangementSummary(_ node: TileNode) -> String {
        node.allSlots().map(\.name).joined(separator: "  ·  ")
    }
}
