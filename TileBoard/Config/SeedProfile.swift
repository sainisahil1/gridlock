import Foundation

enum SeedProfile {
    /// Office dual-display preset. Fully editable — nothing in the tiling engine depends on these apps.
    static func office() -> LayoutProfile {
        let laptop = DisplayLayout(
            matcher: .builtIn,
            root: .row(
                id: UUID(),
                weight: 1,
                children: [
                    .slot(SlotConfig(
                        name: "Chrome",
                        bundleID: "com.google.Chrome",
                        appName: "Google Chrome",
                        weight: 1,
                        focusShortcut: HotkeySpec(keyCode: 8, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥C") // C
                    )),
                    .slot(SlotConfig(
                        name: "Grok Bot",
                        bundleID: "com.todesktop.230313mzl4w4u92",
                        appName: "Cursor",
                        weight: 1,
                        focusShortcut: HotkeySpec(keyCode: 5, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥G") // G
                    )),
                    .slot(SlotConfig(
                        name: "Agent Mode",
                        // Same app as other Cursor slots for now — distinct windows are assigned in order.
                        // Remap in Settings when you use a different app/bundle.
                        bundleID: "com.todesktop.230313mzl4w4u92",
                        appName: "Cursor",
                        weight: 1,
                        focusShortcut: HotkeySpec(keyCode: 0, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥A") // A
                    )),
                ]
            )
        )

        let external = DisplayLayout(
            matcher: .anyExternal,
            root: .row(
                id: UUID(),
                weight: 1,
                children: [
                    .slot(SlotConfig(
                        name: "IDE",
                        bundleID: "com.todesktop.230313mzl4w4u92",
                        appName: "Cursor",
                        weight: 0.75,
                        focusShortcut: HotkeySpec(keyCode: 34, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥I") // I
                    )),
                    .column(
                        id: UUID(),
                        weight: 0.25,
                        children: [
                            .slot(SlotConfig(
                                name: "Terminal",
                                bundleID: "com.apple.Terminal",
                                appName: "Terminal",
                                weight: 1,
                                focusShortcut: HotkeySpec(keyCode: 17, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥T") // T
                            )),
                            .slot(SlotConfig(
                                name: "Teams",
                                bundleID: "com.microsoft.teams2",
                                appName: "Microsoft Teams",
                                weight: 1,
                                focusShortcut: HotkeySpec(keyCode: 46, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥M") // M
                            )),
                        ]
                    ),
                ]
            )
        )

        return LayoutProfile(
            name: "Office Dual Display",
            margin: 8,
            layouts: [laptop, external],
            applyShortcut: .applyDefault,
            autoApplyOnConnect: true,
            autoReapply: true
        )
    }

    static func defaultStore() -> ConfigStore {
        let profile = office()
        return ConfigStore(profiles: [profile], activeProfileID: profile.id)
    }
}
