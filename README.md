# reFrame

A photography suite and photo mode for **World of Warcraft** (WoW Forever / modern client `## Interface: 16001`), paired with an optional local Python companion for processing captures.

---

## Features

- **Photo Mode (`/rf`)**: Smoothly hides interface elements, sets maximum zoom distance, stabilizes camera motion, and opens a photographer HUD.
- **Composition Grids**: Rule of Thirds, Golden Ratio (Phi), Diagonal, Center crosshairs, Cinema letterbox (2.39:1), and aspect frame guides (16:9, 4:5, 1:1).
- **Camera Presets & Controls**: Slow cinematic horizontal pans, field of view (FOV) stepping, ActionCam shoulder offsets, and 3 savable camera angle slots (`/rf save 1-3`, `/rf load 1-3`).
- **Posing & Emotes**: Built-in pose palette executing modern-compatible emotes synchronized with delayed shutter captures.
- **Safety & Reversion**: Auto-exits on combat (`PLAYER_REGEN_DISABLED`), player death, or zone transitions. All modified CVars are snapshotted in `reFrameDB.restore` and restored cleanly upon exit or logout.
- **Shot Log**: Records camera metadata, zone info, coordinates, emotes, and timestamps for every screenshot taken.
- **Minimap Quick Access**: Minimap button with radial quick-action ring. The floating quick-shot button defaults to off to avoid overlapping quest trackers.

---

## Installation

### Manual Installation
1. Download the latest release (`reFrame-<version>.zip`) from [Releases](https://github.com/reyneese-com/reFrame/releases).
2. Unzip into your World of Warcraft AddOns directory:
   - **WoW Forever**: `World of Warcraft/_forever_/Interface/AddOns/reFrame`
   - **Retail**: `World of Warcraft/_retail_/Interface/AddOns/reFrame`
3. Reload or start your game client.

### Developer Setup (Symlink)
To develop and test live changes in your WoW Forever client without copying files:
```bash
./install-local.sh
```

---

## In-Game Usage

| Command | Description |
|---|---|
| `/rf` | Toggle Photo Mode (hide UI, framing overlay, photographer HUD) |
| `/rf shot` | Quick capture (triggers timer if set) |
| `/rf burst [n]` | Rapid multi-shot capture (default 3 shots) |
| `/rf timer [0\|3\|5\|10]` | Set self-timer delay |
| `/rf grid [name\|next\|off]` | Cycle composition overlays (`thirds`, `phi`, `center`, `diagonal`, `cinema`, `frame169`, `frame45`, `square`) |
| `/rf pose <name>` | Perform emote pose and trigger timed capture (43 animated poses, e.g. `train`, `nod`, `laydown`, `read`, `lean`) |
| `/rf emote <name>` | Perform the emote only (no shot) |
| `/rf pan [left\|right]` | Start slow cinematic pan |
| `/rf fov <value\|+\|-\|reset>` | Adjust field of view |
| `/rf save <1-3>` / `/rf load <1-3>` | Save or load camera preset slots |
| `/rf actioncam on\|off` | Toggle ActionCam mode |
| `/rf shoulder <-5..5>` | Adjust ActionCam shoulder perspective offset |
| `/rf note <text>` | Attach descriptive note to the next shot log entry |
| `/rf log [n]` | Display recent shot log entries |
| `/rf minimap [show\|hide\|reset]` | Toggle or reset minimap icon |
| `/rf menu` | Open the action ring (labelled icons: Shoot, Photo, Grid, Poses, Timer, Tip) |
| `/rf clip [hint on\|off]` | How to get shots on the macOS clipboard; toggle the once-per-session reminder |
| `/rf button` | Toggle floating quick-shot button |
| `/rf options` | Open interface configuration panel |
| `/rf reset` | Emergency restore of all UI and camera CVars |

Keybindings can be customized under **Game Menu > Options > Keybindings > AddOns > reFrame**.

---

## Companion CLI (Optional)

Located in `companion/`, `reframe-companion` is a zero-dependency Python 3.9+ CLI for indexing captures, parsing shot logs, and converting screenshots into cropped, web-ready formats using macOS `sips`.

```bash
cd companion
./reframe-companion status
./reframe-companion scan
./reframe-companion --jpg --crop scan
```

### Clipboard (macOS)

```bash
./reframe-companion watch --clipboard     # every new screenshot -> clipboard as a PNG image (Cmd-V into X, Discord, ...)
./reframe-companion clip --verify         # copy the newest screenshot now and print `clipboard info`
./reframe-companion launchd               # print a LaunchAgent plist that runs `watch --clipboard` at login
./reframe-companion launchd --write       # write it to ~/Library/LaunchAgents (then `launchctl bootstrap gui/$(id -u) <plist>`)
```

JPG/TGA screenshots are converted to PNG with `sips` and placed on the clipboard with
`osascript` (`«class PNGf»`). The watcher waits until WoW has finished writing a file before copying it.
In game, the first capture of each session prints a one-line reminder (turn it off with `/rf clip hint off` or in Options).

**Limitations.** WoW addons run in a sandbox and cannot write to the system clipboard, so nothing works purely
in-addon; reFrame cannot even detect whether the companion is running. On macOS, the companion watcher copies each
new screenshot to the clipboard as an image. Windows would need a separate PowerShell companion: `Set-Clipboard`
can't put images on the clipboard, so it would have to use `[System.Windows.Forms.Clipboard]::SetImage()`; none exists yet.

---

## Testing & Packaging

- **Unit / Harness Tests**:
  ```bash
  lua5.1 tests/harness.lua
  python3 tests/test_companion.py
  ```
- **Build Release Package**:
  ```bash
  ./package.sh
  ```
  Produces `dist/reFrame-<version>.zip`.

---

## License

MIT License. See [LICENSE](LICENSE) for details.
