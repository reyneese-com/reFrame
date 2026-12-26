<p align="center">
  <img src="assets/logo-curseforge-400.png" width="160" alt="reFrame logo" />
</p>

# reFrame

![Version](https://img.shields.io/badge/version-0.3.0-7fd4ff)
![WoW Retail](https://img.shields.io/badge/WoW_Retail-12.1.7_(120107)-blue)
![WoW Forever](https://img.shields.io/badge/WoW_Forever-1.60.1_(16001)-teal)
![License](https://img.shields.io/badge/license-MIT-green)

A clean, safety-first **photo mode addon for World of Warcraft** (Retail & WoW Forever), paired with an optional zero-dependency macOS Python companion for shot indexing, cropping, and clipboard capture.

Built by [Reyneese](https://reyneese.com).

---

## Features

- **Photo Mode (`/rf`)** — Hides UI elements, applies max zoom-out, stabilizes camera motion, and opens a wide, soothing photographer HUD with an icon Shoot button.
- **Composition Grids & Live Tips** — Rule of Thirds, Golden Ratio (Phi), Diagonal, Center crosshair, Cinema letterbox (2.39:1), and aspect crop frames (16:9, 4:5, 1:1) — each with a contextual framing tip in the HUD.
- **Capture Timestamp Imprint (`/rf stamp`)** — Optional date, local time, and timezone stamp shown during screenshot capture and hidden immediately afterward.
- **Warcraft-Font Logo Watermark (`/rf wm`)** — Optional resizable text watermark (defaults to `reyneese.com`, customizable text, Warcraft font, and size `12–72pt`) applied cleanly during capture.
- **Camera Presets & Motion** — Slow cinematic horizontal pans, FOV stepping, ActionCam shoulder offsets, and 3 savable camera angle slots (`/rf save 1-3`, `/rf load 1-3`).
- **43 Animated Poses** — Built-in emote pose palette synchronized with delayed shutter captures (no combat usage).
- **Minimap Action Ring (`/rf menu`)** — Minimap icon with a 6-button labelled radial menu (Shoot, Photo, Grid, Poses, Timer, Tip). The floating quick-shot button defaults to off.
- **Shot Log** — Records zone, subzone, coordinates, server time, lighting phase, overlay, emote, character, and optional caption note for every screenshot.

---

## Safety & Compatibility

- **Supported clients (`reFrame.toc`)**:
  - **WoW Retail:** `12.1.7` (`120107`) — plus `120105`, `120100`, `110100`, `110007`
  - **WoW Forever:** `1.60.1` (`16001`)
- **Combat & crash safe:** Automatically exits photo mode on combat (`PLAYER_REGEN_DISABLED`), death (`PLAYER_DEAD`), or zone transition (`PLAYER_ENTERING_WORLD`). All modified CVars are snapshotted in `reFrameDB.restore` and restored on exit, logout, or next login if the client crashed.
- **ActionCam opt-in:** Disabled by default (`false`) with an explicit warning when enabled.
- **Zero network / zero automation:** No `loadstring`, `RunScript`, chat spam, ads, or automated gameplay. Everything stays inside standard WoW UI APIs.

---

## Installation

### Manual Installation
1. Download the latest release (`reFrame-<version>.zip`) from [Releases](https://github.com/reyneese-com/reFrame/releases).
2. Unzip into your World of Warcraft `AddOns` folder so the path ends with `AddOns/reFrame/reFrame.toc`:
   - **Retail:** `World of Warcraft/_retail_/Interface/AddOns/reFrame`
   - **WoW Forever:** `World of Warcraft/_forever_/Interface/AddOns/reFrame`
3. Reload (`/reload`) or restart the game client.

### Developer Setup (Symlink)
To develop and test live changes in your local WoW clients without copying files:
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
| `/rf grid [name\|next\|prev\|off]` | Cycle composition overlays (`thirds`, `phi`, `center`, `diagonal`, `cinema`, `frame169`, `frame45`, `square`) |
| `/rf pose <name>` | Perform emote pose and trigger timed capture (43 animated poses, e.g. `train`, `nod`, `laydown`, `read`, `lean`) |
| `/rf emote <name>` | Perform the emote only (no shot) |
| `/rf poses` | List all available poses |
| `/rf pan [left\|right]` | Start slow cinematic pan |
| `/rf fov <value\|+\|-\|reset>` | Adjust field of view |
| `/rf save <1-3>` / `/rf load <1-3>` | Save or load camera preset slots |
| `/rf actioncam on\|off` | Toggle ActionCam mode |
| `/rf shoulder <-5..5>` | Adjust ActionCam shoulder perspective offset |
| `/rf stamp [on\|off]` | Toggle date, time & timezone imprint on captured shots |
| `/rf wm [on\|off \| text <logo> \| font <name> \| size <12-72\|+\|->]` | Configure Warcraft-font logo watermark |
| `/rf note <text>` | Attach descriptive note to the next shot log entry |
| `/rf log [n]` | Display recent shot log entries |
| `/rf minimap [show\|hide\|reset]` | Toggle or reset minimap icon |
| `/rf menu` | Open the action ring (labelled icons: Shoot, Photo, Grid, Poses, Timer, Tip) |
| `/rf clip [hint on\|off]` | Show macOS clipboard companion info; toggle the once-per-session reminder |
| `/rf button` | Toggle floating quick-shot button |
| `/rf hud` | Toggle photographer HUD visibility |
| `/rf tip` | Show a lighting/composition tip |
| `/rf options` | Open interface configuration panel |
| `/rf reset` | Emergency restore of all UI and camera CVars |

Keybindings can be customized under **Game Menu > Options > Keybindings > AddOns > reFrame**.

---

## Companion CLI (Optional, macOS)

Located in `companion/`, `reframe-companion` is a zero-dependency Python 3.9+ CLI for indexing captures, parsing shot logs, and converting screenshots into cropped, web-ready formats using macOS `sips`.

```bash
cd companion
./reframe-companion status
./reframe-companion scan
./reframe-companion --jpg --crop scan
```

### Clipboard Watcher (macOS)

```bash
./reframe-companion watch --clipboard     # every new screenshot -> clipboard as a PNG image (Cmd-V into X, Discord, ...)
./reframe-companion clip --verify         # copy the newest screenshot now and print `clipboard info`
./reframe-companion launchd               # print a LaunchAgent plist that runs `watch --clipboard` at login
./reframe-companion launchd --write       # write it to ~/Library/LaunchAgents (then `launchctl bootstrap gui/$(id -u) <plist>`)
```

JPG/TGA screenshots are converted to PNG with `sips` and placed on the clipboard with `osascript` (`«class PNGf»`). The watcher waits until WoW has finished writing a file before copying it. In game, the first capture of each session prints a one-line reminder (turn it off with `/rf clip hint off` or in Options).

**Limitations:** WoW addons run in a sandbox and cannot write to the system clipboard directly. On macOS, the companion watcher handles clipboard copying. Windows would need a separate PowerShell companion using `[System.Windows.Forms.Clipboard]::SetImage()`; none exists yet.

---

## Testing & Packaging

- **Lua harness tests** (101 assertions):
  ```bash
  lua5.1 tests/harness.lua
  # On Lua 5.3–5.5:
  lua -e 'unpack = table.unpack; math.atan2 = math.atan; dofile("tests/harness.lua")'
  ```
- **Python companion tests** (10 assertions):
  ```bash
  python3 -m unittest discover -s tests -v
  ```
- **Build release zip**:
  ```bash
  ./package.sh
  ```
  Produces `dist/reFrame-<version>.zip` with only the clean `reFrame/` addon folder.

---

## License

MIT License — see [LICENSE](LICENSE).
