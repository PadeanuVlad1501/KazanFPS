# Arsenal M1B — standalone verification

Pinned Godot **4.8 Standard**, build `4.8.stable.official.6b1d9928d`. From the repository root:

```sh
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_all.gd
godot --headless --path . --script res://tests/weapons/run_physics.gd
godot --headless --path . --quit-after 5
godot --headless --path . res://tests/weapons/arsenal_sandbox.tscn --quit-after 10
```

The root runner discovers `test_arsenal.gd` automatically. Its fixture tests contract calls, stage thresholds, reload, cadence, fifth shot, independent state, view layers, fresh edges, damage rejection, and cap/lifetime setup. `run_physics.gd` is separate because the frozen root runner is synchronous: it awaits real Godot physics frames, using a deliberately fast swept bolt against a 2 cm target, shooter exclusion, a thin wall, denied hits, source inactivity, expiry and match-service removal. It also checks real sandbox ray and melee occlusion. Neither suite is a substitute for core's team/health/match implementation.

## Demo (editor F6 or terminal)

Open `tests/weapons/arsenal_sandbox.tscn` and press F6, or:

```sh
godot --path . res://tests/weapons/arsenal_sandbox.tscn
```

- WASD and mouse move/aim inside the range; 1–4 select instantly (test range intentionally has **no match switch lock**). LMB fires, RMB ADS/charges, R reloads; Q resets magazines and hit log, Esc pauses/resumes and releases/recaptures mouse.
- Reaper: aim at near orange or teal target, click twice at a 0.7 s spacing; HUD prints mock damage, green sweep and poison cue. Hold RMB: no secondary effect.
- Last Stand: fire five separate shots (0.55 s apart); fifth is orange/heavy. Reload partially and confirm next shot is normal. Hold RMB to narrow spread.
- Moonblade: click for base strike. Hold RMB for ~0.45, 0.95 and 1.6 s and release; watch stage colors/cues and final bolt. Release toward the wall to see it stop.
- Chimera: hold LMB for automatic fire. Hold RMB and click for 10-round 50-HP shots; once below 10, HUD requests reload. R restores magazine after 1.7 s.
- Switch while charging/reloading/ADS; reselect and verify no release attack or free refill. Esc while charging then resume: requires new input.

This is a non-scoring test range with fixture targets and simplified free camera, not playable multiplayer.

## Integration notes

The four catalog paths are fixed. Parent each scene at the owner's camera/first-person anchor (its local -Z is forward); the ViewModel's rest/aim offsets are already camera-relative. The view rig is visual-only and assigned the context's view layer by WeaponBase. All world cues go under the context's shared projectile parent. No contract, player, project setting, core test or root runner changes. Configure/pause/clear that container on match finish/rematch as required by ARCHITECTURE: the frozen CombatService has no match-active accessor, and a bolt deliberately survives source death/swap. A denied target consumes the bolt rather than penetrating a friendly body. Rays begin at aim origin, not decorative muzzle.

All balance values come from the four `.tres` files (unchanged provisional BALANCE.md values). Visual-only decisions: recoil, stage colors, local model offsets, and bounded world cue durations. The melee hit query returns IDs only, so poison-hit VFX appear at an approximate sweep midpoint; actual poison timer/status/health and persistent target indicator remain core's job. ADS scope overlay and FOV are core-owned. Ammo is state on the scene instance, no mutable shared resources. No music, external assets or dependencies.

Headless tests do not establish GUI aesthetics, audible quality, hardware performance, Windows support, real input routing or complete multiplayer. Those need the owner/core integration playtest.

## Verification on the pinned Linux editor

- Headless editor import: successful, no script/import errors.
- Root runner: **316 checks, 0 failures** (40 bootstrap, 276 arsenal). Four bootstrap fallback-only checks are no longer applicable now that real scenes exist. Integration suite is not present on this branch.
- Async physics runner: **12 checks, 0 failures**.
- Bootstrap main-scene and standalone arsenal range headless smoke launches: exit 0.
- GUI, physical controllers, Windows export and split-screen performance not tested in this environment.
