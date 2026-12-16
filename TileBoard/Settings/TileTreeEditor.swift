import SwiftUI

struct TileTreeEditor: View {
    @Binding var node: TileNode
    var onChange: () -> Void
    var depth: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch node {
            case .slot(let slot):
                SlotEditor(
                    slot: Binding(
                        get: {
                            if case .slot(let s) = node { return s }
                            return slot
                        },
                        set: { node = .slot($0); onChange() }
                    ),
                    onChange: onChange
                )

            case .row(let id, let weight, let children):
                containerHeader(kind: "Row", id: id, weight: weight, children: children, make: { .row(id: id, weight: $0, children: $1) })
                childrenEditor(id: id, weight: weight, children: children, make: { .row(id: id, weight: $0, children: $1) })

            case .column(let id, let weight, let children):
                containerHeader(kind: "Column", id: id, weight: weight, children: children, make: { .column(id: id, weight: $0, children: $1) })
                childrenEditor(id: id, weight: weight, children: children, make: { .column(id: id, weight: $0, children: $1) })
            }
        }
        .padding(.leading, CGFloat(depth) * 12)
    }

    @ViewBuilder
    private func containerHeader(
        kind: String,
        id: UUID,
        weight: Double,
        children: [TileNode],
        make: @escaping (Double, [TileNode]) -> TileNode
    ) -> some View {
        HStack {
            Text(kind)
                .font(.headline)
            Spacer()
            Text("Weight")
            TextField(
                "Weight",
                value: Binding(
                    get: { weight },
                    set: { node = make($0, children); onChange() }
                ),
                format: .number.precision(.fractionLength(0...2))
            )
            .frame(width: 64)
        }
        HStack {
            Button("Add slot") {
                var next = children
                next.append(.slot(SlotConfig(name: "App", weight: 1)))
                node = make(weight, next)
                onChange()
            }
            Button("Add row") {
                var next = children
                next.append(.row(id: UUID(), weight: 1, children: [
                    .slot(SlotConfig(name: "A", weight: 1)),
                    .slot(SlotConfig(name: "B", weight: 1)),
                ]))
                node = make(weight, next)
                onChange()
            }
            Button("Add column") {
                var next = children
                next.append(.column(id: UUID(), weight: 1, children: [
                    .slot(SlotConfig(name: "Top", weight: 1)),
                    .slot(SlotConfig(name: "Bottom", weight: 1)),
                ]))
                node = make(weight, next)
                onChange()
            }
            Menu("Convert to") {
                Button("Row") { node = .row(id: id, weight: weight, children: children); onChange() }
                Button("Column") { node = .column(id: id, weight: weight, children: children); onChange() }
            }
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder
    private func childrenEditor(
        id: UUID,
        weight: Double,
        children: [TileNode],
        make: @escaping (Double, [TileNode]) -> TileNode
    ) -> some View {
        ForEach(Array(children.enumerated()), id: \.element.id) { index, _ in
            HStack(alignment: .top) {
                TileTreeEditor(
                    node: Binding(
                        get: {
                            if case .row(_, _, let c) = node { return c[index] }
                            if case .column(_, _, let c) = node { return c[index] }
                            return children[index]
                        },
                        set: { newValue in
                            var c = children
                            // Re-read children from current node to avoid stale capture.
                            if case .row(_, _, let current) = node { c = current }
                            if case .column(_, _, let current) = node { c = current }
                            guard c.indices.contains(index) else { return }
                            c[index] = newValue
                            let w: Double = {
                                if case .row(_, let w, _) = node { return w }
                                if case .column(_, let w, _) = node { return w }
                                return weight
                            }()
                            node = make(w, c)
                            onChange()
                        }
                    ),
                    onChange: onChange,
                    depth: depth + 1
                )
                Button(role: .destructive) {
                    var c = children
                    if case .row(_, _, let current) = node { c = current }
                    if case .column(_, _, let current) = node { c = current }
                    guard c.count > 1 else { return }
                    c.remove(at: index)
                    node = make(weight, c)
                    onChange()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
            }
            Divider()
        }
    }
}

struct SlotEditor: View {
    @Binding var slot: SlotConfig
    var onChange: () -> Void
    @State private var runningApps: [(name: String, bundleID: String)] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Slot name", text: $slot.name)
            TextField("Bundle ID", text: Binding(
                get: { slot.bundleID ?? "" },
                set: { slot.bundleID = $0.isEmpty ? nil : $0; onChange() }
            ))
            TextField("App name (fallback)", text: Binding(
                get: { slot.appName ?? "" },
                set: { slot.appName = $0.isEmpty ? nil : $0; onChange() }
            ))
            HStack {
                Text("Weight")
                TextField(
                    "Weight",
                    value: $slot.weight,
                    format: .number.precision(.fractionLength(0...2))
                )
                .frame(width: 64)
                .onChange(of: slot.weight) { _, _ in onChange() }
            }
            Picker("Focus shortcut", selection: Binding(
                get: { slot.focusShortcut ?? HotkeyPresets.noneSentinel },
                set: { newValue in
                    if newValue == HotkeyPresets.noneSentinel {
                        slot.focusShortcut = nil
                    } else {
                        slot.focusShortcut = newValue
                    }
                    onChange()
                }
            )) {
                Text("None").tag(HotkeyPresets.noneSentinel)
                ForEach(HotkeyPresets.focusOptions, id: \.self) { option in
                    Text(option.display).tag(option)
                }
            }

            if !runningApps.isEmpty {
                Picker("Fill from running app", selection: Binding(
                    get: { slot.bundleID ?? "" },
                    set: { bundleID in
                        guard let match = runningApps.first(where: { $0.bundleID == bundleID }) else { return }
                        slot.bundleID = match.bundleID
                        slot.appName = match.name
                        if slot.name == "App" || slot.name.isEmpty {
                            slot.name = match.name
                        }
                        onChange()
                    }
                )) {
                    Text("—").tag("")
                    ForEach(runningApps, id: \.bundleID) { app in
                        Text("\(app.name) (\(app.bundleID))").tag(app.bundleID)
                    }
                }
            }
        }
        .padding(12)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.primary.opacity(0.12))
        )
        .onAppear {
            runningApps = WindowEnumerator.runningAppChoices()
        }
    }
}
