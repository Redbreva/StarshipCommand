---
title: Starship Command
subtitle: macOS Native Edition — Version 1.0
cover: ../04_hires_combat.png
cover_alt: Defending the frontier in the Hi-Res Tactical Bridge view
palette: 172A4A 2E5D9F E3ECF7
---

A native macOS recreation of **Starship Command 2022 Edition** — Toby Nelson’s modernized overhaul of Peter Irvin’s 1983 Acornsoft BBC Micro classic — built in Swift with AppKit, AVFoundation, GameController, and CoreHaptics, with zero external dependencies.

Command a battle starship against waves of hostile raiders and cloakable cruisers across an open tactical sector. Balance your energy core across thrust, rotation, torpedoes, and shields; switch between Long-Range Scanners and 4× Shields; launch an escape capsule before destruction; and earn promotion from Star-Fleet’s awards board. Switch live (**F12**) between the **Hi-Res Tactical Bridge** and the authentic **1983 BBC Mode 4** display.

# Background

## The Original 1983 Game & 2022 Edition

*Starship Command* was written by **Peter Irvin** and published by **Acornsoft** in 1983 for the BBC Micro. Unlike most arcade shooters of its era, your starship stays fixed at the centre of the screen while stars, enemy ships, torpedoes, and explosion fragments rotate and translate around it with true inertia.

In 2022, **Toby Nelson** and collaborators released the expanded **2022 Edition**, adding **11 playable starship designs**, **6 alien ship classes** with smooth 32-orientation rotation, **8 enemy AI behaviours** across Commands 1–13+, rotational dampers enabled by default, and an enhanced career awards board. This macOS Native Edition preserves that full simulation alongside a brand-new **Hi-Res Tactical Bridge** display (**F12**).

\pagebreak

# Gallery

| ![Frontiers Title (BBC Mode 4)](../00_bbc_title.png) | ![Frontiers Title (Hi-Res)](../01_hires_title.png) | ![Combat Preparation](../02_bbc_prep.png) |
|---|---|---|

| ![Combat (BBC Mode 4)](../03_bbc_combat.png) | ![Combat (Hi-Res Bridge)](../04_hires_combat.png) | ![Green Phosphor](../05_bbc_green.png) |
|---|---|---|

| ![Amber Phosphor](../06_bbc_amber.png) | ![Shields & Explosion](../07_hires_explosion.png) | ![Scanner Static](../08_bbc_static.png) |
|---|---|---|

# How to Play

Your mission is to survive escalating waves of raiders and cruisers, managing a shared energy core between manoeuvring, firing, and defence.

## Shields, Scanners & Scanner Failure

You cannot run Long-Range / Short-Range Scanners and Shields simultaneously. **Shields** cut incoming damage by **4×**, at the cost of slower energy regeneration and blind scanners. **Auto-Changeover (C)** keeps scanners active while the sector is clear and automatically raises shields whenever an enemy enters the main screen.

Taking heavy damage can temporarily knock out your scanners with animated **scanner static** until repairs complete.

## Escape Capsules & Promotion

Your energy core regenerates slowly — faster when you slow down or drop shields. If energy drops below 1 bar, **ENERGY** flashes; below half a bar, a warning alarm sounds. Eject in an **escape capsule** (**F** port or **G** starboard) before the starship explodes!

At debriefing, Star-Fleet adds a secret random bonus to your command score: **80+ points** in a command guarantees promotion to a new starship, while **40 or fewer** guarantees retirement.

# The Screen & Function Keys

The window keeps a fixed **4:3 picture** above the clickable **12-key red BBC function-key strip**. Active toggles and **Hi-Res (F12)** light up in blue; unavailable keys dim automatically.

- **BBC Mode 4 (F12 off, default):** Authentic 320 × 256 monochrome screen upscaled with CRT scanlines and **Classic / Green / Amber** phosphor (**O**).
- **Hi-Res Tactical Bridge (F12 on):** 768 × 768 deep-space viewport paired with a 256 × 768 Bridge Instrument Console.

## Function Keys

| Key | Button | Action |
|---|---|---|
| F1 | PLAY / RESUME | Launch command or resume combat |
| F2 | SHIELDS | Cycle AUTO / ON / OFF in combat |
| F3 | ROT DAMP | Toggle rotation dampers (ON by default) |
| F4 | VEL DAMP | Toggle velocity dampers |
| F5 | RECORDS | Open Top-8 Star-Fleet Records |
| F6 | CONTROLS | Open Controls reference |
| F7 | SOUND | Toggle sound effects (ON / OFF) |
| F8 | CONTROL | Switch KEYS / JOY (controller) |
| F9 | PAUSE | Pause / resume combat |
| F10 | FULL SCRN | Toggle full screen (⌘⌃F) |
| F11 | TIMING | Toggle 30 FPS (BBC classic) / 60 FPS |
| F12 | DISPLAY | Toggle BBC Mode 4 / Hi-Res |

# Controls & Game Controllers

## Keyboard

| Action | Keys |
|---|---|
| Rotate Port (Left) / Starboard (Right) | **Z** / **←** and **X** / **→** |
| Main Thrusters / Retro Brakes | **:** **M** **↑** and **/** **,** **↓** |
| Fire 4-Round Torpedo Burst | **Return**, **N**, or **Space** |
| Launch Escape Capsule (Port / Starboard) | **F** / **G** |
| Shields ON / Scanners ON / Auto-Changeover | **B** / **V** / **C** |
| Rotation Dampers ON / OFF | **1** / **2** (or **F3**) |
| Velocity Dampers ON / OFF | **3** / **4** (or **F4**) |
| Pause / Resume | **P** (or **F9**), **Space** to resume |
| Phosphor Colour (BBC Mode 4) | **O** |
| Return to Frontiers Title | **Esc** |

## Xbox and PlayStation Controllers

Switch **F8** (or Combat Prep **9**) to **JOY**. If a controller disconnects mid-combat, keyboard control remains active immediately.

- **Left stick / D-pad:** Steer and thrust
- **RT / R2 and LT / L2:** Main thrust and retro brakes
- **RB / R1 or A / Cross:** Fire torpedo burst
- **X / B / Y:** Dampers and auto-shields
- **LB + L3 / R3:** Launch port / starboard escape capsule

# Display, Audio & Saves

- **Display Modes (F12):** Toggle live between **BBC Mode 4** (with Classic, Green, and Amber phosphor options via **O**) and the **Hi-Res Tactical Bridge**.
- **Timing (F11):** Switch between authentic **30 fps** and smooth **60 fps**.
- **Audio & Haptics:** Stereo sound effects (**F7**) and controller rumble feedback on impacts and launches.
- **High Scores:** Top-8 Star-Fleet Records are saved automatically in `~/Library/Application Support/StarshipCommand/records.json`.

# Credits

- **Original game:** *Starship Command* (1983) by **Peter Irvin**, published by **Acornsoft**.
- **2022 Edition:** **Toby Nelson** (`TobyLobster`) with Tom (`hexwab`), Adrian Nelson, Graham Nelson, and `0xC0DE`.
- **macOS Edition:** Native Swift, AppKit, AVFoundation, GameController, and CoreHaptics build with zero external dependencies.
