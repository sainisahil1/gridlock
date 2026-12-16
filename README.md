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
- **Device Control and Data Access** permission on macOS 27 (System Settings → Privacy & Security). Older macOS versions list the same permission under **Accessibility**.

## Build once, then run without Xcode

Xcode is only needed to **build** TileBoard. After that it is a normal menu-bar app: keep it running without Xcode, and start it at login.

On your Mac:

```bash
git clone https://github.com/sainisahil1/gridlock.git
cd gridlock
xcodebuild -project TileBoard.xcodeproj -scheme TileBoard -configuration Release -derivedDataPath build
codesign --force --deep --sign "Apple Development: YOUR NAME (TEAMID)" --entitlements TileBoard/Resources/TileBoard.entitlements build/Build/Products/Release/TileBoard.app
```

Copy it into Applications and open it:

```bash
cp -R build/Build/Products/Release/TileBoard.app /Applications/
open /Applications/TileBoard.app
```

Sign with your Apple Development identity, not ad-hoc (`codesign --sign -`). Ad-hoc signatures change on every rebuild, and macOS keeps checking the old signature even when the permission switch looks on. If the switch is on but TileBoard still says permission is not active, the stored record is stale. Quit TileBoard, run `tccutil reset Accessibility com.tileboard.app`, open the app, turn TileBoard on in Device Control and Data Access, then quit and reopen TileBoard.

Then, in **System Settings → General → Login Items**, add **TileBoard**. It starts with the Mac and sits in the menu bar. Quit and relaunch it from Applications anytime. Xcode can stay closed.

You can also open `TileBoard.xcodeproj` and Run (⌘R) while developing. Day-to-day use should be the installed `TileBoard.app`.

The app is a menu-bar utility (`LSUIElement`) — no Dock icon by default.

### Device Control and Data Access

Grant access for the copy in `/Applications/TileBoard.app`:

1. Open TileBoard.
2. Click the menu-bar icon → **Grant Device Control access…**
3. In **System Settings → Privacy & Security → Device Control and Data Access**, enable **TileBoard**.
4. Quit TileBoard and open it again.

If the switch is already on and Apply still reports that permission is not active, macOS is still checking an older signature. Quit TileBoard, run `tccutil reset Accessibility com.tileboard.app`, open TileBoard, turn the switch on, then quit and reopen.

## Set up tile settings

1. Click the TileBoard menu-bar icon → **Settings…**
2. Select **Office Dual Display**, or create a new profile with **+**.
3. Plug in the office monitor. Under **Displays in this profile**, set the external layout’s **Match display** to that monitor. That saves the profile for this screen.
4. Click a display row to select it, then edit the **tile tree**:
   - **Margin** is the gap between windows.
   - **Weight** is the split. On the external layout, IDE `0.75` and the side column `0.25` means about 75% / 25%.
   - On each slot, use **Fill from running app**, or type the bundle ID. Open the apps first so they show up in the picker.
5. Set **Apply shortcut** and each slot’s **Focus shortcut**.
6. Leave **Auto-apply when displays change** and **Re-apply after Mission Control / drift** on if you want the layout to restore itself.
7. Click **Apply Now**, or press **⌘⇧T**.

Changes save automatically to:

`~/Library/Application Support/TileBoard/config.json`

**Office default, all editable:**

- MacBook: three columns — Chrome, Grok Bot, Agent Mode
- External: IDE at 75% width, Terminal and Teams stacked on the right

If you only want tiling when the external monitor is connected, delete the built-in display layout. Otherwise Apply still arranges the MacBook slots when you are on the laptop alone.

Settings shows every display in the profile at once. Use **Add app** on a display card to add another window to that screen. A layout that currently has only one app becomes a side-by-side row. **Apply layout** tiles the MacBook screen and the external screen together. Use **Delete** under the profile list to remove the selected profile. The gap slider updates while you drag.

Settings can also create or rename profiles, add or remove rows/columns/slots, and **Export / Import** JSON (see `Examples/office-dual-display.json`).

Same-app windows still cycle with **⌘\`**. Several Cursor windows are assigned to slots in order, because title matching is not in this version yet.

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
