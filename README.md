# TileBoard

Open-source, display-aware window tiling for macOS. Define **your own** layouts as tile trees (rows, columns, slots), bind apps by bundle ID or name, set margins and split weights, save per-display profiles, and re-apply after Mission Control.

Nothing is hardcoded into the engine. An **Office Dual Display** preset ships only as a starting point you can edit or replace.

## Layout model

Each **profile** contains one or more **display layouts**:

- **Matcher** — built-in MacBook screen, any external, or a specific display ID
- **Tile tree** — nested `row` / `column` nodes with weights, and leaf **slots** (app + optional focus shortcut)
- **Margin** — gap between tiles (points)
- **Apply shortcut** — global hotkey to place windows
- **Auto-apply** — when displays connect/change
- **Auto re-apply** — when Mission Control / Spaces leave windows drifted from their tiles

Example office seed (fully editable):

| Display | Arrangement |
| --- | --- |
| MacBook | 3 equal columns: Chrome · Grok Bot · Agent Mode |
| External | IDE (~75% width) \| column of Terminal + Teams |

Change the IDE weight (e.g. `0.7`–`0.8`), apps, tree structure, and margins in **Settings** or by editing JSON.

## Requirements

- macOS 14+
- Xcode 15+ (to build)
- **Accessibility** permission (System Settings → Privacy & Security → Accessibility)

## Build & run

1. Open `TileBoard.xcodeproj` in Xcode on your Mac.
2. Select the **TileBoard** scheme → Run (⌘R).
3. Click the menu bar icon → **Grant Accessibility…** and enable TileBoard.
4. Open your apps, then **Apply Layout** (default **⌘⇧T**) or use the menu.

The app is a menu-bar utility (`LSUIElement`) — no Dock icon by default.

## Settings

Menu bar → **Settings…**

- Create / rename / delete profiles
- Bind each layout to built-in / any external / a specific monitor
- Edit the tile tree: add row / column / slot, set weights, pick running apps
- Toggle auto-apply and Mission Control re-apply
- **Export / Import** JSON (see `Examples/office-dual-display.json`)

Config is stored at:

`~/Library/Application Support/TileBoard/config.json`

## Shortcuts (seed defaults)

| Action | Shortcut |
| --- | --- |
| Apply layout | ⌘⇧T |
| Focus Chrome | ⌘⌥C |
| Focus Grok Bot | ⌘⌥G |
| Focus Agent | ⌘⌥A |
| Focus IDE | ⌘⌥I |
| Focus Terminal | ⌘⌥T |
| Focus Teams | ⌘⌥M |

Same-app window cycling stays with macOS **⌘\`**. Multiple slots that share one app (e.g. several Cursor windows) receive distinct windows in order.

## Pinning a profile to a specific monitor

1. Plug in the display.
2. In Settings → display layout → **Match display**, choose that monitor by name/resolution (uses CoreGraphics display ID).
3. Save. Next time that panel is connected, the profile can auto-apply.

## How it runs (memory)

TileBoard is a **menu-bar agent** (`LSUIElement`): one small process, no Dock icon, no always-on window. At idle it only keeps:

- Config in memory (small JSON)
- Registered Carbon hotkeys
- A few `NotificationCenter` observers

There is **no continuous Accessibility polling**. Window enumeration happens only when you Apply, focus a slot, or an event-driven re-apply runs (display connect, Space change, app activation after Mission Control, wake from sleep). Expected idle footprint is in the same ballpark as other menu-bar utilities (a few tens of MB), not growing over time.

## How Mission Control is handled

macOS does not notify apps when Mission Control rearranges windows. TileBoard:

1. Re-applies on **Space** changes (debounced)
2. On **app activation** / wake, checks once whether tiles drifted, then re-applies if needed
3. Does **not** run a repeating timer that scans windows in the background

## Project layout

```
TileBoard/
  App/           Menu bar entry
  Config/        Codable profiles + seed + persistence
  Tiling/        Frame math, apply engine, re-apply controller
  Displays/      Screen identity
  Windows/       Accessibility helpers
  Hotkeys/       Global Carbon hotkeys
  Settings/      Profile + tile-tree editor
  Resources/     Info.plist, entitlements, assets
Examples/        Sample JSON config
```

## License

MIT — see [LICENSE](LICENSE).
