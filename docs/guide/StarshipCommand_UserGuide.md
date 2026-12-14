---
title: Starship Command
subtitle: macOS Native Edition, version 1.0
cover: ../04_hires_combat.png
cover_alt: Defending the frontier in the Hi-Res Tactical Bridge view
palette: 172A4A 2E5D9F E3ECF7
---

A native macOS recreation of **Starship Command 2022 Edition** — Toby Nelson’s modernized 6502 overhaul of Peter Irvin’s 1983 Acornsoft BBC Micro classic — built in pure Swift with AppKit, AVFoundation, GameController and CoreHaptics, with zero external dependencies.

Command a battle starship against waves of eight hostile raiders and cloakable cruisers across an open tactical sector. Balance your energy core across thrust, rotation, torpedoes and shields; switch between Long-Range Scanners and 4× Shields; launch an escape capsule before destruction; and earn promotion from Star-Fleet’s 2022 awards board.

# Background

## The Original 1983 Game & 2022 Edition

**Starship Command** was written by **Peter Irvin** and published by **Acornsoft** in 1983 for the BBC Micro. Unlike most arcade shooters of its era, your starship stays fixed at the centre of the screen while stars, enemy ships, torpedoes and explosion fragments rotate and translate around it with true inertia.

In 2022, **Toby Nelson (TobyLobster)** — together with **Tom (hexwab)**, **Adrian Nelson**, **Graham Nelson** and **0xC0DE** — released an extensively optimized **2022 Edition** (`TobyLobster/StarshipCommand2022`):

- **11 playable starship designs** (expanded from 8), cycling with each command.
- **6 alien ship classes** (expanded from 2), rotated smoothly across 32 orientations via 5-angle circle-arc reflection caches.
- **8 enemy AI behaviours** plus Command 1–13+ difficulty progression and a gentler speed ramp on Commands 1 and 2.
- **Rotational dampers ON by default** and remembered across games.
- **Enhanced 2022 awards system** rating your career length and final outcome.

This macOS Native Edition reproduces the simulation, math tables, ship bitmaps, enemy arc geometry, original BCD+binary secret bonus quirk, and BBC Mode 4 layout directly from `starcommand_acme.asm`, alongside a new **Hi-Res Tactical Bridge** display (`F12`).

\pagebreak

# Gallery

| ![Frontiers Title (BBC Mode 4)](../00_bbc_title.png) | ![Frontiers Title (Hi-Res)](../01_hires_title.png) | ![Combat Preparation](../02_bbc_prep.png) |
|---|---|---|

| ![Combat (BBC Mode 4)](../03_bbc_combat.png) | ![Combat (Hi-Res Bridge)](../04_hires_combat.png) | ![Green Phosphor](../05_bbc_green.png) |
|---|---|---|

| ![Amber Phosphor](../06_bbc_amber.png) | ![Shields & Explosion](../07_hires_explosion.png) | ![Scanner Static](../08_bbc_static.png) |
|---|---|---|

# Getting Started

## Installing

1. Download **StarshipCommand-v1.0-macOS-arm64.dmg** (or the **.zip**) from the GitHub Releases page.
2. Open the `.dmg` and drag **Starship Command** onto **Applications**.
3. The app is ad-hoc signed, not notarised by Apple. On first launch, **right-click Starship Command and choose Open**, then confirm (or allow it in **System Settings › Privacy & Security**).

Starship Command requires macOS 14 (Sonoma) or later on an Apple Silicon Mac.

## Display & Function-Key Strip

The window keeps a fixed 4:3 picture above the clickable **12-key BBC function-key strip**. Active toggles and **Hi-Res** (`F12`) light up in blue; unavailable keys dim automatically.

- **BBC Mode 4 (`F12` off, default)**: Authentic `320 × 256` monochrome screen upscaled with CRT scanlines and **Classic / Green / Amber** phosphor (`O`).
- **Hi-Res Tactical Bridge (`F12` on)**: `768 × 768` deep-space viewport paired with a `256 × 768` Bridge Instrument Console.

# Controls

## Keyboard

| Action | Keys |
|---|---|
| Rotate Port (Left) / Starboard (Right) | `Z` / `←` and `X` / `→` |
| Main Thrusters / Retro Brakes | `:` `M` `↑` and `/` `,` `↓` |
| Fire 4-Round Torpedo Burst | `Return`, `N`, or `Space` |
| Launch Escape Capsule (Port / Starboard) | `F` / `G` |
| Shields ON / Scanners ON / Auto-Changeover | `B` / `V` / `C` |
| Rotation Dampers ON / OFF | `1` / `2` (or `F3`) |
| Velocity Dampers ON / OFF | `3` / `4` (or `F4`) |
| Pause / Resume | `P` (or `F9`), `Space` to resume |
| Phosphor Colour (BBC Mode 4) | `O` |
| Return to Frontiers Title | `Esc` |

## Function Keys (`F1`–`F12`)

| Key | Button | Action |
|---|---|---|
| `F1` | PLAY / RESUME | Launch command or resume combat |
| `F2` | SHIELDS | Cycle `AUTO` / `ON` / `OFF` in combat |
| `F3` | ROT DAMP | Toggle rotation dampers (`ON` by default) |
| `F4` | VEL DAMP | Toggle velocity dampers |
| `F5` | RECORDS | Open Top-8 Star-Fleet Records |
| `F6` | CONTROLS | Open Controls reference |
| `F7` | SOUND | Toggle sound effects (`ON` / `OFF`) |
| `F8` | CONTROL | Switch `KEYS` / `JOY` (controller) |
| `F9` | PAUSE | Pause / resume combat |
| `F10` | FULL SCRN | Toggle full screen (`Cmd+Ctrl+F`) |
| `F11` | TIMING | Toggle `30 FPS` (BBC 30.5 Hz) / `60 FPS` |
| `F12` | DISPLAY | Toggle **BBC Mode 4** / **Hi-Res** |

## Xbox and PlayStation Controllers

Switch `F8` (or Combat Prep `9`) to `JOY`. Use the **Left stick** or **D-pad** to steer and thrust, `RT`/`R2` and `LT`/`L2` for thrust and brake, `RB`/`R1` or `A`/`Cross` to fire, `X`/`B`/`Y` for dampers and auto-shields, and `LB` + `L3`/`R3` to launch the port/starboard escape capsule.

# Tactical Guide

## Shields, Scanners & Scanner Failure

You cannot run Long-Range / Short-Range Scanners and Shields simultaneously. **Shields** cut incoming damage by **4×**, at the cost of slower energy regeneration and blind scanners. **Auto-Changeover (`C`)** keeps scanners active while the sector is clear and automatically raises shields whenever an enemy enters the main screen.

Taking heavy damage (`≥ 60`) can temporarily knock out your scanners with animated **scanner static** until repairs complete.

## Escape Capsules & Promotion

Your energy core regenerates slowly (`12 - speed - (shields ? 4 : 0)` every 3 ticks). If energy falls below 1 bar, **ENERGY** flashes; below half a bar, a warning alarm sounds. Eject with `F` or `G` before the starship explodes!

At debriefing, Star-Fleet adds a secret random bonus (`0–63` in original BCD+binary arithmetic) to your command score: **80+ points** in a command guarantees promotion to a new starship, while **40 or fewer** guarantees retirement.
