# Testing and acceptance

The integrated project includes the synchronous gameplay, arsenal, Ballistic and map suites plus asynchronous shared-world and production-map tests. Physical devices, audible speaker output, target GPU performance and Windows rendering/export remain unverified. Use the same pinned Godot binary/version on both machines. From repository root (PowerShell; Godot executable available as godot or set its full path):

    godot --headless --path . --editor --import
    godot --headless --path . --script res://tests/run_all.gd
    godot --headless --path . --script res://tests/core/core_smoke.gd
    godot --headless --path . --script res://tests/core/ballistic_smoke.gd
    godot --headless --path . --script res://tests/core/run_production_maps_smoke.gd

Ballistic: `tests/core/test_ballistic.gd` (synchronous, discovered by the runner) covers the ledger, bounty, round state machine, shop validation, ability state, self-revive health, ability input routing and map registration; `ballistic_smoke.gd` (asynchronous, run separately) drives a full four-controller Ballistic match on the labeled test fixture. See [docs/ballistic.md](docs/ballistic.md).

Headless runner discovers non-recursive `test_*.gd` scripts in `tests/core/`, `tests/weapons/`, and `tests/integration/`. Each suite extends RefCounted and implements `run(tree: SceneTree) -> Dictionary` returning `{"checks": int, "failures": Array[String]}` (a plain array of messages is also accepted). Keep checks synchronous for this runner. It prints each suite and returns nonzero on failure or invalid/empty runner results. Missing suites during bootstrap are explicitly reported rather than silently pretending to be tested. If installed executable is named differently, replace godot with the actual path; use the standard editor, not export template. Test scene can be opened in Godot/F6; run lobby with F5. Add stable test fixtures and mock input/physics/damage sinks via contract; avoid extra plugins until needed. Test math/state in isolation plus full player/map integration. Headless doesn't prove GPU rendering or real gamepad mappings. `core_smoke.gd` creates the actual lobby and match scene, feeds isolated simulated controller events, checks actual Godot ray queries and shared world render layout, runs timed respawns and completes FFA and TDM. It is intentionally outside the synchronous suite discovery pattern. See CORE_GAMEPLAY.md for verified current results.

## Automated regression matrix

| Area | Acceptance |
|---|---|
| Input routing | Two and four mock IDs; each input affects only its own slot; shared keyboard limited to one; edge transitions; trigger/deadzone; reconnect retains slot; menu input never shoots |
| Viewports | N active cameras/render tiles for N slots; shared World3D and one authoritative simulation; correct HUD and cull masks; unused tile not rendering |
| Movement | Walk/sprint/crouch/slide/jump, grounded and ceiling collision; Reaper modifier replaced not stacked; no stuck crouch or infinite slide |
| Health | Base 100, equipped Reaper 50 separate, bonus first, no implicit heal on failed swap, poison resets regen delay, clamps, one death signal, reset on respawn |
| Switch | Four slots; 60 s after success, same-slot no-op, blocked attempts don't restart/clear; global across weapons; pause freezes, death cannot bypass; modifiers/ADS/charge removed; persistent mags |
| Reaper | Cooldown 0.7s, range/cone/LOS, one hit per victim per swing; poison refresh not stack, clears on death |
| Revolver | Exactly 5 rays/shot, 5-round cylinder, fifth boosted only, partial reload resets sequence, no fire while empty/reloading, ADS tighter spread |
| Moonblade | Normal primary; below/at threshold boundaries; +5/+10 melee; stage 3 exactly one projectile on release; no primary while charging; cancel cleanly; swept projectile does not tunnel |
| Chimera | 40 mag; auto cadence; ADS semi-auto 10 ammo each; fewer than 10 blocked; 50 damage everywhere; mode shares clip, reload resets correctly |
| Damage | No self or default friendly fire; spawn protection/attack cancels protection; wall/LOS; projectile hits once, can survive source death until match end; score on validated kill only |
| Match | FFA 2–4; TDM valid 1v1/2v2 only; configurable 25 default; win only once, time/tie sudden death, kill attribution, pause/disconnect/resume, safe respawn, rematch clean |
| Resources | Independent mutable player/weapon states; no shared ammo or timers; safe without Gemini scenes until merged |

## Manual tests (hardware required)

Record Windows/Godot version, CPU/GPU, controller connection method, frame rate and settings. Primary target laptop: Ryzen 7 8845HS-class CPU, 16 GB RAM, RTX 4050 Laptop-class 6 GB GPU; confirm locally. No measurements yet.

1. Connect two DS4 controllers (USB baseline, then Bluetooth if available). Lobby join one by one, choose settings/loadouts independently, run a complete FFA to a small kill limit and then default 25. Verify button mapping, analog triggers, no cross-control, sensitivity/deadzone, no ghost/double join (Steam Input/DS4Windows can create virtual duplicates; if needed disable duplicate remapping, do not disable hardware security features). Confirm mouse/keyboard + controller mixed lobby.
2. Test every weapon, ADS/charge on release, reload, cooldown HUD and rejected switching, death during charge, winning kill from poison, switch/death overhealth stripping, respawn spawn protection. Confirm effects visible to both players but first-person weapons/HUD isolated.
3. Four controllers if available: four-player FFA and 2v2 until win, balanced teams, friendly fire policy, 2x2 rendering, HUD legibility. Test three-player FFA. Unplug/reconnect controller midmatch, confirm no stolen slot; pause/resume and rematch.
4. Foundry: run all routes from every spawn, crouch under low geometry, land jumps and slides, attack behind cover, prevent falling out/overlap. Probe potential dominant sniper lane and melee spawn-camping.
5. Performance: 1080p output, 2 and 4 players, sustained combat for at least 3–5 min each. Record average FPS and obvious stutter (prefer frame-time percentile if available), settings, temperatures only if convenient, and min observed FPS. Goal near 60 FPS, no persistent slowdowns/audio stutter. If below goal lower viewport scale, shadows and effects before reducing simulation rate. Report if not tested with four physical controllers rather than claiming success.
6. Visual quality: no UI clipping, no self-body blocking camera, readable crosshair and ADS, distinct team/player models, clear poison/charge/fifth-shot cues, tolerable audio, no distracting shake.

## Release gate

- All applicable automated suites pass on clean checkout with pinned Godot.
- Physical two-controller full-match acceptance passed; four-controller support remains unverified until actual hardware test (record limitation if unavailable).
- No known core crashes, duplicate inputs, weapon modifier exploits, game-breaking collision or scoring bugs.
- Windows export opens/run tested on target machine before describing it as playable release. All asset licenses documented. User approves playability and tuning.

## Integrated sprint regression (Godot 4.8 stable, Linux headless)

| Check | Passed |
|---|---:|
| run_all.gd (six suites) | 856 |
| core_smoke.gd | 44 |
| ballistic_smoke.gd (fixture) | 115 |
| run_movement_smoke.gd | 19 |
| run_presentation_smoke.gd | 26 |
| run_sandbox_smoke.gd | 7 |
| tests/weapons/run_physics.gd | 12 |
| run_foundry_physics.gd | 188 |
| run_large_maps_physics.gd | 124 |
| run_production_maps_smoke.gd | 26 |
| **Total** | **1417** |

Zero failed checks; editor import and lobby smoke launch exited successfully. The production integration uses original repository assets; the eight documentation-only screenshots were omitted from the local test snapshot and remain unchanged in GitHub. All gameplay files/audio sources were verified by Git blob hash before the merge. Physical controllers and actual speaker output were not tested.
