# Core gameplay handoff

**PR scope:** Issue #2, branch `feat/core-gameplay`. Baseline: merged bootstrap `1cfa491a5e454851d6734e8a3b3c5567dbdeed67`. Godot `4.8.stable.official.6b1d9928d` Standard, Compatibility, 60 Hz. No shared contract changes and no real arsenal files changed.

## Run

1. Open `project.godot` in the pinned Godot editor and press F5. The production entry now opens a local lobby.
2. Each controller presses Cross to join; Enter or the Join keyboard button permits one keyboard/mouse participant. Use D-pad to select initial slot, Square to toggle team (TDM), Circle to leave before starting. The first joined slot is the match/menu owner. Owner Triangle changes mode, L1/R1 change kill target, Options starts. Laptop UI also supports adjusting mode, kill target (default 25), respawn delay, optional time limit, initial weapons, teams, vertical/horizontal two-player split, 3D render scale, and input tuning.
3. Start with two to four joined devices; TDM allows balanced 1v1 or 2v2 only. The temporary arena is a small geometric **core test graybox**, not The Foundry. If weapon scenes are missing, four clearly labeled development placeholder variants are used. They all fire a generic 25-HP test shot; Reaper slot demonstrates its real stat modifiers but NOT its production melee/poison implementation. Turn off placeholders to use safe inert fallback for missing scenes. Real scenes load automatically from the shared catalog after the arsenal merge; disable placeholders for final acceptance.
4. Controls match GAME_DESIGN.md: sticks move/look, R2 attack, L2 ADS/charge, L3 sprint, R3 crouch/slide while sprinting, Cross jump, Square reload, D-pad direct slots. WASD/mouse, Shift/Ctrl/Space/R and 1–4 keyboard equivalents. The active weapon can be changed immediately once and then every 60 s; same-slot or denied requests do not change health or timers. Options (or Escape if keyboard is owner) pauses/resumes; disconnected devices reserve their slot, an unassigned controller must press Cross to rebind the displayed slot, then resume explicitly. F3 toggles FPS/device diagnostics on laptop. On game end use Cross or the UI for rematch.
5. Input tuning menu sets controller yaw/pitch, deadzone, modest aim friction, and mouse sensitivity for the next match; core defaults are in `player/movement_defaults.tres` and `core/match/match_defaults.tres`. Physical controller mapping and feel still need human verification.

## Implemented

- Device registry and event-routed per-device input snapshots; trigger edges and blocked held-input flush on pause/rebind/death/swap. Single keyboard slot.
- Physics character movement, sprint, jump, crouch capsule and stand clearance, sprint-to-slide, controller look/visible-target friction; basic player bodies and per-owner culling.
- One shared World3D with independent SubViewport cameras and native-resolution HUDs; 2 horizontal or vertical, 3/4 in 2×2 with no viewport for unused tile; half-resolution default optional full resolution. A single shared 3D audio listener follows the live-player centroid; individual viewports do not duplicate world audio.
- Authoritative CombatService/WeaponContext using actual physics ray and visible directional melee queries; friendly fire off by default, attack/source/target validation, separate base 100 and bonus pools, regen, poison refresh/attribution, protection, death and respawn.
- Catalog-based persistent per-player weapon instances; 60 s globally locked switching; cancel ADS/actions, modifiers replaced, ammo persists across swap and resets at spawn; lock persists through death. Hit marker and per-player health/weapon/score/charge HUD.
- FFA and TDM rules including configurable target, respawn, time limit and sudden death; clear marker selection, score exactly once per eligible kill, match freeze, rematch, pause and explicit reconnect. Prototype geometric floor/cover and spawn points use real collision.

## Verification

Run in the project directory after clean import (use the actual Godot executable path on Windows):

    godot --headless --path . --editor --import
    godot --headless --path . --script res://tests/run_all.gd
    godot --headless --path . --script res://tests/core/core_smoke.gd
    godot --headless --path . --quit-after 5

On the pinned Linux Godot build the synchronous bootstrap/core suites passed **86 checks, 0 failures**; the asynchronous integration smoke passed **46 checks, 0 failures**. It uses synthetic device IDs, real Godot physics and actual production match/lobby/viewport objects. Covers independent input, movement, crouch/jump/slide, camera masks/shared world, direct hitscan and blocked LOS, directional melee query/friction, real health, pause, rebind, 5-kill FFA, timed respawn, rematch, 5-kill 2v2 and three-player layout and the shared audio listener. The synchronous runner explicitly reports that weapon and integration directories are not present on this branch. Core smoke is a separately run asynchronous test in `tests/core/`.

## Known limitations / integration gates

- No actual four production weapons, their animation/audio/VFX, real Foundry level or Windows build on this branch. Generic test weapon is not a real weapon. No actual controller hardware, physical audio output, GPU renderer or FPS measurement in the headless environment; repeat manual DS4 USB/Bluetooth and Windows playtests per TESTING.md. UI layout has been numerically inspected at the 1280×720 logical project size but not visually checked in a running GPU window.
- Match settings and sensitivity are adjustable before starting a match; sensitivity currently shared by all local slots. Mouse is needed for some detailed menu controls. UI/hit feedback and color readability are initial, not polished. No bot/networking scope.
- The graybox is only a development fixture with simple obstacle collision, not final map design. Integration should use real Foundry and test its safe spawn markers/geometry, visual layer behavior and projectile collision, audit real weapon cancellations and balance, then remove/disable placeholders for release.
- No shared interface changes, no source changes in weapon/effects/audio ownership. Review and merge separately from arsenal, ensure both PRs start from the same bootstrap. Once merged, start integration branch and run both suites plus arsenal tests; fix issues jointly through ownership.
