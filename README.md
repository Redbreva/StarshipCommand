# Starship Command (for macOS and the web) — v1.2

A standalone recreation of **Starship Command 2022 Edition** — Toby Nelson's (`TobyLobster`) modernized 6502 overhaul of Peter Irvin's 1983 Acornsoft BBC Micro classic — written in Swift. There are two versions, made from the same source:

- **macOS:** a native Mac app, ready to [download](https://github.com/Redbreva/StarshipCommand/releases/latest). It is built with **AppKit**, **AVFoundation**, **GameController**, and **CoreHaptics**, with no third-party code.
- **Web:** the same game in a browser, on a Mac, Windows or Linux computer. You build it yourself: see [Web/README.md](Web/README.md).

Defend the frontiers of space in a battle starship against waves of eight enemy raiders and cloakable cruisers. Manage your energy core across thrust, rotation, torpedoes, and shields; toggle between **Long-Range Scanners** and **4× Shields** (or engage **Auto-Changeover**); eject in an escape capsule before destruction; and earn promotion (or a posthumous monument) from Star-Fleet's 2022 awards board.

Play in authentic **BBC Mode 4** (`320 × 256` with CRT scanlines and Classic, Green, or Amber phosphor) — the first time you play — or switch at any time to the **Hi-Res Tactical Bridge** (`1024 × 768`) with `F12`. The game remembers which you used last.

The simulation and data tables are ported directly from [`TobyLobster/StarshipCommand2022`](https://github.com/TobyLobster/StarshipCommand2022) (`starcommand_acme.asm`).

## What's New in v1.2

- **Every quick key press counts**: a short tap on the shield keys (`B`, `V`, `C`), the dampers (`1`–`4`) or the escape capsule (`F`, `G`) was often missed, as were the same actions on a controller. They now always work.

## What Was New in v1.1

- **A new title page**: your first starship over a planet (in the BBC picture, among the stars), with new lettering and the best three commanders.
- **Straight into combat**: `Space`, `F1` or the controller's `A` / `Cross` starts at once. `Return` or `B` / `Circle` opens **Combat Preparation** first, which now carries the original's story.
- **Starting no longer fires a torpedo.**
- **New app icon**: the first starship over the title's planet.

## What's in v1.0

The first release.

- **Two displays, switched live with `F12`:** the authentic BBC Mode 4 picture, with scanlines and Classic, Green or Amber phosphor, or the Hi-Res Tactical Bridge. The game starts in BBC Mode 4 the first time, then in whichever you last used.
- **Hi-Res starships and attackers made as 3D models:** all 11 starships and 6 attackers, with engine flames that grow with speed, and a title with a turning planet.
- **The whole 2022 Edition:** 11 starships, 6 attackers, 8 enemy behaviours, cloaking, shields and scanners, escape capsules, and the Star-Fleet awards board.
- **Xbox and PlayStation controllers on every screen**, from starting the game to entering your name, with rumble. Losing the controller pauses the game.
- **Function keys like the other games in the set:** `F1` play, `F2` pause, `F3` sound, `F6` key list, `F8` fly with keyboard or joystick, `F11` title.
- **Top-8 Star-Fleet Records**, saved between games.

## Gallery

| Frontiers Title (BBC Mode 4) | Frontiers Title (Hi-Res) | Combat Preparation (BBC Mode 4) |
|---|---|---|
| ![BBC Title](docs/00_bbc_title.png) | ![Hi-Res Title](docs/01_hires_title.png) | ![Combat Prep](docs/02_bbc_prep.png) |

| Combat (BBC Mode 4) | Combat (Hi-Res Bridge) | Green Phosphor |
|---|---|---|
| ![BBC Combat](docs/03_bbc_combat.png) | ![Hi-Res Combat](docs/04_hires_combat.png) | ![Green Phosphor](docs/05_bbc_green.png) |

| Amber Phosphor | Shields & Explosion (Hi-Res) | Scanner Static & Low Energy (BBC) |
|---|---|---|
| ![Amber Phosphor](docs/06_bbc_amber.png) | ![Hi-Res Explosion](docs/07_hires_explosion.png) | ![BBC Static](docs/08_bbc_static.png) |

| Debrief & Awards (Hi-Res) | Debrief & Awards (BBC Mode 4) | Star-Fleet Records |
|---|---|---|
| ![Hi-Res Debrief](docs/09_hires_debrief.png) | ![BBC Debrief](docs/10_bbc_debrief.png) | ![Records](docs/11_hires_records.png) |

## Downloads

| Release | What | Files |
|---|---|---|
| **v1.2** | Every quick key press counts (this code) | `StarshipCommand-v1.2-macOS-arm64.dmg` / `.zip` |
| **v1.1** | New title page and icon | `StarshipCommand-v1.1-macOS-arm64.dmg` / `.zip` |
| **v1.0** | Native Swift macOS app + User Guide | `StarshipCommand-v1.0-macOS-arm64.dmg` / `.zip` |

All the downloads are on the [Releases](../../releases) page (requires macOS 14 or later on Apple Silicon). The app is ad-hoc signed, not notarised: on first launch, right-click **Starship Command.app** and choose **Open** (or allow it in **System Settings › Privacy & Security**).

## Key Features

- **Two Display Modes (`F12`)**:
  - **BBC Mode 4 (default)**: faithful `320 × 256` monochrome display upscaled to `1024 × 768` with CRT scanlines and **Classic / Green / Amber** phosphor (`O`), spinning 128-star globe behind the title, 13-ship debriefing header, and animated scanner static.
  - **Hi-Res Tactical Bridge**: `768 × 768` space viewport with the eleven starships and six attackers rendered from 3D models (attackers turn through 64 pictures under a light that stays put), engine plumes, turning jets, a shield bubble, and a `256 × 768` Bridge Console. The title shows the first starship over a turning planet with clouds, an atmosphere and town lights on its night side.
- **All 2022 Edition Content**:
  - **11 playable starship designs** (up from 8 in 1983), cycling each command.
  - **6 alien ship designs** (up from 2), expanded from 5-angle arc definitions to 32 orientations (`(0,1)`, `(2,3)`, `(4,5)` pairs) with 8 AI behaviours, cloaking, cluster torpedoes, and Command 1–13+ progression (including the gentle Command 1–2 enemy speed ramp).
  - **Rotational dampers on by default** and remembered across games; velocity dampers toggleable independently.
  - **Original random bonus quirk** (`0..$3F` binary added to BCD command score) plus **2022 Star-Fleet career awards** (6 career adjectives × 10 survival promotions & 10 posthumous honours).
- **Dual Procedural Audio Sets**:
  - BBC SN76489 square/noise envelopes (`envelope1`–`4`) plus `hexwab`'s VIA Timer 2 engine rumble (`16` seamless bands).
  - Hi-Res sci-fi thrusters, photon torpedoes, shield impacts, and layered explosions.
- **Persistence & Controllers**:
  - Top-8 **Star-Fleet Records** and preferences stored in `~/Library/Application Support/StarshipCommand/`.
  - Xbox and PlayStation controller support with `CoreHaptics` rumble.

## Controls

See [`CONTROLS.md`](CONTROLS.md) for the full keyboard, function-key strip, and controller reference.

## User Guide

The illustrated PDF user guide, `StarshipCommand_UserGuide.pdf`, is packed beside the app in the release downloads. It is built from `docs/guide/StarshipCommand_UserGuide.md` by `python3 docs/guide/build_guide.py` (using `wordcraft-cli`). Edit the Markdown, not the PDF: `./package_release.sh` rebuilds it automatically.

## Building & Testing

```zsh
./run_tests.sh
./bundle_app.sh
open ~/Developer/Builds/StarshipCommand/Starship\ Command.app
```

Everything builds outside iCloud Drive in `~/Developer/Builds/StarshipCommand/` (set `STARSHIP_COMMAND_BUILD_DIR` to override). `./package_release.sh 1.2` builds the `.dmg`, `.zip`, and `SHA256SUMS` in `dist/`. `StarshipCommandApp --snapshot <dir>` renders the gallery PNGs, and `StarshipCommandApp --trace` prints a deterministic combat + debrief trace.

### The web version

`Web` builds the same game for a web browser, from the same source: see [Web/README.md](Web/README.md). It is not part of the Mac download, and the Mac app doesn't need it.

## Project Structure

| Path | What |
|---|---|
| `Sources/StarshipCommandCore/` | Pure Swift core: `Math6502.swift`, `ShipData.swift`, `EnemyData.swift`, `StarshipSim.swift`, `EnemyAI.swift`, `AwardsAndText.swift`, `BBCRenderer.swift`, `BBCFont.swift`, `SoundSynth.swift`, `Session.swift`, `Trace.swift` |
| `Sources/StarshipCommandApp/` | Native macOS host: `main.swift`, `Screen.swift`, `HiResView.swift`, `Art.swift` (the rendered pictures and the turning planet), `Painter.swift`, `Input.swift`, `Audio.swift`, `Snapshot.swift` |
| `Tests/StarshipCommandCoreTests/` | Unit tests covering sprites, 32-angle expansion, math, bonus quirk, awards, AI, audio, and trace |
| `Sources/StarshipCommandApp/Resources/` | The rendered starships, attackers and planet maps |
| `Blender/` | `Starships.blend`: the eleven starships, the six attackers and the title's planet, ready to edit |
| `tools/ship_art/` | The scripts that built those models; `render.sh` renders the game's pictures from the Blender file |
| `Web/` | The web version |
| `assets/` | App icon (`AppIcon.png`) |
| `docs/` | 1024-px gallery screenshots and `guide/` (`StarshipCommand_UserGuide.md`, `build_guide.py`) |
| `run_tests.sh`, `bundle_app.sh`, `package_release.sh` | Test runner, `.app` bundler, and release packager |
