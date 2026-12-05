# Kairozen Adventure

Offline single-player 3D anime-fantasy action RPG for Android, built with **Godot 4.3 (GDScript, Mobile renderer)**.
Languages: Khmer (default) + English. All art is procedural (no external assets needed).

## ⚠️ Honest status

| Item | State |
|---|---|
| Vertical slice: Mystic Forest levels 1–5 (waves, 3 enemy types, Elder Treant boss, rewards) | **Written, NOT yet run** |
| Worlds 2–5 (levels 6–25) | Metadata only, shown as "Coming soon" |
| Godot headless validation | **Not performed** – no Godot binary was available in the authoring environment |
| Android APK export | **Not built / not tested** |
| Audio | No audio assets bundled (toggles are saved only) |
| Khmer font | Uses system font fallback; drop `NotoSansKhmer-Regular.ttf` into `assets/fonts/` for guaranteed rendering |

Expect a few GDScript typos/runtime errors on first open: open the project in Godot 4.3, read the Output/Debugger panel and fix. `python3 tools/check_keys.py` (no Godot needed) verifies localization keys, scene/script paths and bracket balance.

## Run
1. Install Godot **4.3** (standard, not .NET). 2. Import `project.godot`. 3. Press F5 (main scene `scenes/main/Boot.tscn`).

## Controls
Touch: floating joystick (left), drag right half to rotate the camera, buttons: Attack, Heavy, 2 skills, Dodge, HP/MP potion, Pause.
Keyboard (desktop testing): WASD/arrows move, Q/E rotate camera, J attack, K heavy, 1/2 skills, Space dodge, R/T potions, Esc pause. Mouse is emulated as touch.

## Features implemented (in code)
- Character select (male Kairo / female Zenna) with rotating 3D preview, stats, abilities; procedural rig with idle/run/attack/dodge/hit/death.
- Combat: 3-hit combo, heavy attack, 2 skills each, dodge i-frames, auto-targeting, damage/crit formula, HP/MP/EXP/levels, death + one revive.
- Enemies: Forest Sprite (melee), Thorn Wolf (lunge), Moss Archer (ranged), NavigationAgent3D chase (flat navmesh, direct-steer fallback).
- Boss Elder Treant: slam, root burst, charge, summons, enrage phase, HP bar, rewards.
- RPG: coins, diamonds, inventory, equipment (weapon/armor), potions, skill upgrades, offline shop (no real-money IAP).
- Screens: Main Menu, Character Select, World Select, Level Select, HUD, Inventory/Equipment, Skills, Shop, Pause, Victory, Defeat, Settings.
- Save: `user://` JSON with checksum, atomic write, `.bak` backup, corruption fallback.
- Mobile: touch-first UI, graphics presets (render scale/MSAA/shadows), pooled damage numbers, MultiMesh forest.

## Layout
`scripts/{core,player,combat,enemies,progression,inventory,save,localization,ui,worlds}`, `scenes/`, `data/*.json` (items, skills, enemies, worlds, characters, localization), `assets/` (empty placeholders), `tools/check_keys.py`.

## Android export
1. Install Android SDK/JDK 17, Godot export templates (4.3). 2. Editor Settings → Export → Android: set SDK path + debug keystore. 3. Project → Export → Add **Android**, enable *Use Gradle Build* off (simple), architectures arm64-v8a, min SDK 24, orientation landscape. 4. Export APK. Keystores/secrets must never be committed (`export_presets.cfg` is git-ignored).

## Not done yet / next steps
Run & debug in Godot; real models/animations (Mixamo/Blender) and audio; worlds 2–5 (levels 6–25) with their enemies/bosses; item drops from enemies; gamepad; real-device performance tuning.
