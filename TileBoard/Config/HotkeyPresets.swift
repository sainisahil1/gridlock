import Foundation

enum HotkeyPresets {
    /// Placeholder used by pickers for “no shortcut”.
    static let noneSentinel = HotkeySpec(keyCode: 0xFFFF, carbonModifiers: 0, display: "None")

    static let applyOptions: [HotkeySpec] = [
        HotkeySpec(keyCode: 17, carbonModifiers: HotkeySpec.cmdShift, display: "⌘⇧T"),
        HotkeySpec(keyCode: 37, carbonModifiers: HotkeySpec.cmdShift, display: "⌘⇧L"), // L
        HotkeySpec(keyCode: 35, carbonModifiers: HotkeySpec.cmdShift, display: "⌘⇧P"), // P
        HotkeySpec(keyCode: 1, carbonModifiers: HotkeySpec.cmdShift, display: "⌘⇧S"), // S
    ]

    static let focusOptions: [HotkeySpec] = [
        HotkeySpec(keyCode: 8, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥C"),
        HotkeySpec(keyCode: 5, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥G"),
        HotkeySpec(keyCode: 0, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥A"),
        HotkeySpec(keyCode: 34, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥I"),
        HotkeySpec(keyCode: 17, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥T"),
        HotkeySpec(keyCode: 46, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥M"),
        HotkeySpec(keyCode: 2, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥D"),
        HotkeySpec(keyCode: 3, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥F"),
        HotkeySpec(keyCode: 15, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥R"),
        HotkeySpec(keyCode: 31, carbonModifiers: HotkeySpec.cmdOption, display: "⌘⌥O"),
    ]
}
