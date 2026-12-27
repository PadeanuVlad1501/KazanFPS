# Ballistic mode — handoff (feature/ballistic)

**Scope (sprint 2026-12-26, Claude Opus 5.5):** Ballistic gameplay, player ability integration, neutral NPCs, economy/bounty, HUD, lobby/mode and map registration. Gemini owns the new maps (`feature/large-maps`); this branch does **not** add or edit any Gemini map file. Godot `4.8.stable.official.6b1d9928d`, GDScript, Compatibility renderer, 60 Hz physics.

> [!IMPORTANT]
> Production **Ballistic District** and **Freight District** are integrated. Ballistic defaults to Ballistic District; FFA/TDM default to The Foundry. The labeled fixtures remain available for deterministic tests; map scenes are discovered by path without hard preloads.

## Run

1. F5 → lobby. Join 2 or 4 devices (Cross / Enter for keyboard). Owner Triangle cycles **FFA → TDM → Ballistic** (or pick *Ballistic (2v2 rounds)* in the Mode list). Square / Team button changes team; Ballistic needs balanced 1v1 or 2v2.
2. *Map* shows maps registered for the mode. Ballistic: Ballistic District (default) or the test fixture. FFA/TDM: The Foundry (default), Freight District and the core graybox fixture.
3. Options (owner) starts. Everyone spawns in their team buy zone with the free **Last Stand**.

## Rules (provisional defaults, `core/ballistic/ballistic_defaults.tres`)

- Round-based 2v2 (1v1 allowed for testing). One life per round except a purchased self-revive. First to 5 round wins (best of 9). Phases: **25 s buy → 150 s combat → 5 s round end**.
- Team elimination wins the round. Simultaneous wipe = draw. Timeout: more standing players, then larger summed remaining-health fraction, otherwise draw. Draws award no round win. Hard cap 13 rounds: leader wins, tied = match draw.
- Buy phase: purchases only, in your team buy zone (players are leashed to it). No weapon fire, no player/NPC damage, abilities inactive, NPCs idle. Pause/resume never reopens damage outside combat.
- Downed (self-revive) players do not count as standing at the buzzer, but a pending revive keeps the team alive until the 5 s channel resolves (no stall).
- Credits persist across rounds and reset on rematch/new match. Weapons and abilities last one round. Regeneration is **off** in Ballistic by default (tunable) so health/lifesteal matter.
- The 60 s weapon-swap lock still applies to combat swaps between owned weapons; buying a weapon equips it immediately without starting the lock (lock resets each round). No weapon stats were changed.

### Economy and bounty

| Event | Credits | Ledger key (paid once) |
|---|---:|---|
| Match start | 1000 | — |
| Round stipend (rounds ≥ 2) | +500 | `stipend:<round>:<player>` |
| Round win (each winning-team member) | +150 | `win:<round>:<player>` |
| Credited enemy player kill | +250 | `kill:<round>:<victim>` |
| Neutral sentry kill | +100 | `npc:<round>:<npc_id>` |
| Bounty bonus (own target) | +300 | `bounty:<round>:<owner>` |

`BallisticEconomy` is the single authoritative ledger: every award has a unique key, so poison ticks, delayed projectiles, revives and simultaneous deaths cannot double-pay. Purchases validate everything first (`BallisticShop.validate`) and then debit/grant atomically; failures change nothing. Kill credit comes only from the existing `died(victim, source)` attribution of the central `HealthComponent` (poison keeps its attacker). Downing a self-revive player pays nothing; whoever actually kills (including the interrupter) is credited once. NPC kills of players pay nobody.

Bounty: every player gets one opposing target per round, deterministic and balanced (each 2v2 team covers both enemies, rotating every round). Targets are never reassigned mid-round. Owner HUD shows target and reward; optional approximate location reveal (`bounty_reveal_interval`, **0 = off** for split-screen fairness).

### Shop and abilities (`core/ballistic/ability_catalog.tres`)

| Item | Price | Type | Behaviour |
|---|---:|---|---|
| Reaper / Moonblade / Chimera | 650 / 550 / 800 | weapon | Existing arsenal and modifiers, equipped for the round (`weapon_prices`) |
| Last Stand | 0 | starter | Free every round |
| Double jump | 350 | passive | One extra airborne jump, reset on landing |
| Dash | 400 | active | 22 m/s burst for 0.18 s along move input (forward if none), 6 s cooldown, `move_and_slide` so collision-safe |
| Wallrun | 500 | passive | Only on `ballistic_wallrun_surface` walls, max 1.5 s, no height gain (vy clamped ≤ 1), jump = wall-jump (push 6.5 m/s), 0.4 s reattach guard, max 2 attaches per airtime, never the same wall twice before landing |
| Extra health | 450 | passive | Max base HP 100 → 125 (absolute, cannot stack), separate from Reaper bonus pool |
| Self revive | 1800 | passive | Once per round: lethal damage → downed (immobile, no weapons/abilities, vulnerable). Survive 5 s → stand with 30 HP. Any accepted damage finishes. Falling out bypasses it |
| Kill reload | 300 | passive | Next reload started within 5 s of a credited player kill is 30 % faster; refreshes, never stacks |
| Minor lifesteal | 350 | passive | +10 base HP (clamped) per credited player kill; neutral kills never heal |
| Phase shift | 700 | active | 2 s invulnerable to players and NPCs, cannot shoot/reload/swap, normal collision (no clipping/escape), 25 s cooldown, cleared on death/round end |
| Decoy | 450 | active | Primitive copy of your body runs straight ahead (7.5 m/s) until an obstacle or 5 s; no collider, never blocks or scores, visible to all; 20 s cooldown |

Two configurable active slots; passives are separate. Cooldowns/durations advance only in the simulation tick (pause freezes them) and everything resets on death (transient effects), round start and rematch. FFA/TDM players have `abilities == null`; ability code never runs there.

## Controls

| Action | DualShock 4 | Keyboard/mouse |
|---|---|---|
| Ability slot 1 / 2 | L1 / R1 | Q / E |
| Buy menu select (buy phase) | D-pad Up / Down | Arrow Up / Down |
| Buy selected item | Triangle | F |
| Swap the two ability slots | Circle | G |
| Everything else | unchanged (GAME_DESIGN.md §4) | unchanged |

L1/R1/Triangle/Circle were unused in matches, so no existing binding moved. D-pad Up/Down still request weapon slots 1/3 during combat; during buy phase weapon switching is closed so they only drive the shop. One navigation step per physics tick per device.

## Neutral NPCs

`NeutralDirector` spawns `npc_count` (4) sentries per round at `ballistic_neutral_spawn` markers, no respawn within the round. Each `NeutralBot` (`CharacterBody3D`, collision layer 2, original primitive visuals) has a stable target ID **101+** (never 1–4) and its own `HealthComponent`.

- Patrol random points in its `ballistic_neutral_zone`; acquire the nearest visible, non-phased player inside the zone (+4 m leash) within 18 m; drop targets that leave the leash or are out of sight 2.5 s and return to the zone.
- Attack: 0.8 s telegraph (eye turns red and swells, aim locked at wind-up start so movement dodges), then a 12 HP hitscan bolt (26 m) with a world tracer; 1.8 s cooldown.
- Navigation: `NavigationServer3D.map_get_path` on the map's baked `NavigationRegion3D`; direct steering fallback if none.
- Bounded AI: think() ~6 Hz per bot, never more than 2 think calls per physics tick across all bots; per-tick work is just `move_and_slide`. One shared world, no per-viewport AI.
- Damage both ways goes through `LocalCombatService` (`try_apply_damage` for player→NPC including weapon rays, melee queries and delayed projectiles via `resolve_target_id`; `try_apply_npc_damage` for NPC→player, honouring spawn protection and phase). NPCs never count toward team elimination.

## Map contract for Ballistic District / Freight District (shared with Gemini)

Read by `core/match/scene_arena_host.gd`. Paths: `res://maps/freight_district.tscn` (FFA/TDM) and `res://maps/ballistic_district.tscn` (Ballistic). Root must be a `Node3D`.

| Element | Contract |
|---|---|
| Team spawns | `Node3D`/`Marker3D` in `ballistic_team_1_spawn`, `ballistic_team_2_spawn` (≥ 2 each; facing = marker −Z, yaw only; origin at feet) |
| Buy zones | `Area3D` in `ballistic_team_1_buy` / `ballistic_team_2_buy` with Box/Sphere/Cylinder/Capsule `CollisionShape3D` children; **must contain that team's spawns** (else a 6 m radius leash around spawn is used) |
| Neutral spawns | ≥ 4 `Node3D` markers in `ballistic_neutral_spawn` |
| Neutral zone | `Area3D` in `ballistic_neutral_zone` (patrol + leash footprint; Y ignored) |
| Wallrun | `ballistic_wallrun_surface` on the collision body (or its direct parent); only near-vertical faces are used |
| Navigation | Baked `NavigationRegion3D` covering the central courtyard (agent radius ≈ 0.5, height 1.5) |
| FFA/TDM spawns | Either `spawn_points: Array[Transform3D]` + `spawn_teams: Array[int]` on the root (existing GrayboxArena/MatchArena convention) or markers in `spawn_point`/`ffa_spawn` (team 0), `team_1_spawn`, `team_2_spawn` |

> [!WARNING]
> Put zone `Area3D`s on **collision layer 0** (monitoring not needed). Moonblade bolts query with `collide_with_areas = true` and a full mask, so an Area3D on any layer would absorb them.

The fixture (`core/ballistic/ballistic_fixture_arena.gd`) implements exactly this contract and is the reference example.

## Files

New: `core/ballistic/*` (settings + defaults, ability definition/catalog, economy, bounty, round rules, shop, player abilities, decoy, neutral bot/director, zone util, fixture), `core/match/map_registry.gd`, `core/match/scene_arena_host.gd`, `player/ability_input_frame.gd`, `ui/ballistic_hud.gd`, `tests/core/test_ballistic.gd`, `tests/core/ballistic_smoke.gd`, `maps/match_arena.gd(.uid)` (verbatim from `feat/integration-map` 2736133).

### Shared/core changes and compatibility (all additive; FFA/TDM behaviour unchanged)

- `MatchSettings.Mode.BALLISTIC` appended (FFA = 0, TDM = 1 unchanged), `map_id`, `is_team_mode()`. `MatchRules.start` applies the balanced-team rule to every team mode.
- `LocalMatch`: `arena` typed `MatchArena` and created via `MapRegistry` (Foundry production default for FFA/TDM), team colours for team modes, overridable `damage_window_open()` / `view_transform()`. `GrayboxArena extends MatchArena` — identical to the `feat/integration-map` change so those hunks merge cleanly.
- `LocalCombatService`: neutral target IDs (> 100) in `resolve_target_id`, `can_target`, `try_apply_damage`, `melee_query`; `try_apply_npc_damage`; phase-shift invulnerability check.
- `HealthComponent`: `went_down` / `revived` signals, downed channel, `heal()`; `environmental_death` bypasses revive. Inactive unless `revive_available` is set (Ballistic only).
- `KazanPlayer`: optional `abilities` hooks (null = old code path), downed movement/visuals. `PlayerInputAdapter.sample_extras()` returns a separate `AbilityInputFrame`; the frozen `InputFrame` contract is untouched. `WeaponInventory.allowed_slots` (empty = all) and `force_equip()`.
- UI: lobby mode/map selection, Ballistic result overlay, resume uses `damage_window_open()`, `PlayerHud` defers round/score text to `BallisticHud` in Ballistic, split-screen spectating for eliminated players.
- **Proposed optional hook (needs arsenal owner sign-off):** `ArsenalWeapon.scale_active_reload(factor) -> bool` (10 lines, no balance change). Kill reload is duck-typed (`has_method`), so weapons without it simply get no boost. Not added to the frozen `WeaponBase` contract.

## Verification (actual results, this machine)

Windows 10, Intel i7-8550U, AMD Radeon R7 M460 (OpenGL 3.3 Compatibility), Godot 4.8 stable console binary.

    godot --headless --path . --editor --import
    godot --headless --path . --script res://tests/run_all.gd
    godot --headless --path . --script res://tests/core/core_smoke.gd
    godot --headless --path . --script res://tests/core/ballistic_smoke.gd

See the PR description for the exact pass counts of the final run. `ballistic_smoke.gd` drives the real lobby, viewports and physics with four simulated controller IDs on the fixture: per-device shop input, atomic/duplicate/insufficient/out-of-phase purchases, buy-zone leash, buy-phase fire/damage block, pause freezing cooldowns and timers, dash, double jump, wallrun + wall-jump, phase shift, decoy, NPC telegraphed attack and bounded AI, NPC leash/return, baked-nav detour, NPC ray/melee targeting, neutral reward once, bounty/kill/poison single payout, kill reload, lifesteal, self-revive (downed, immobile, completes; interrupted; pending revive on team wipe), simultaneous trade = draw, timeout, round stipend/reset, weapon purchase + owned-only swapping under the 60 s lock, match end, rematch reset and no ability/NPC/HUD leakage into FFA/TDM afterwards.

Windowed render check (not a test): 4-player Ballistic at 1280×720, 50 % 3D scale, vsync on: ~57 FPS average / 50 FPS minimum over a ~9 s combat sample on the hardware above. Not a sustained playtest and not the RTX 4050 target laptop.

## Manual four-player checklist (hardware required — NOT yet performed)

1. Four DS4s join, form 2v2, each buys a different item with D-pad/Triangle; confirm no cross-control and the shop/HUD fits each 2×2 tile.
2. Dash, double jump and wallrun feel on DS4 along the fixture's flank dividers; confirm no wall climbing or escapes.
3. Phase shift / decoy readability for opponents; NPC telegraph readability; NPC bolt fairness.
4. Self-revive downed state readability; interrupt and completion.
5. Full match to 5 with draws/timeouts; rematch; return to lobby; FFA/TDM afterwards unchanged; audio unchanged.
6. Repeat on Ballistic District once merged (spawns, buy zones, wallrun tags, navigation, NPC containment).

## Known limitations / blockers

- Production maps pass headless lobby, spawn, match and round integration checks. Target hardware and physical-controller playtests remain outstanding.
- No physical controllers or target laptop tested; all tuning values are provisional.
- `ArsenalWeapon.scale_active_reload` is a proposed hook in an arsenal-owned file; if rejected, remove it and kill reload becomes a no-op (tests will flag it).
- Integration resolved conflicts in `local_match.gd`, `match_settings.gd`, `kazan_player.gd` and `player_hud.gd`. Foundry stays a direct MatchArena; the production district scenes use SceneArenaHost. Animation, downed/revive pose, combat HUD, health feedback and the shared 3D audio listener are preserved.
- If the maps PR defines its own `class_name MatchArena`, the duplicate class must be resolved at merge.
- NPC AI is intentionally simple (no cover use, no strafing); no NPC audio cue beyond the visual telegraph/tracer.

## Integrated production-map smoke

Run `godot --headless --path . --script res://tests/core/run_production_maps_smoke.gd` after import. It exercises Foundry, Freight in FFA and TDM, and Ballistic District through the real lobby and four simulated device IDs, including grounded team spawns, isolated Ballistic state, single audio listener, shop purchase, live weapon audio stream, neutral reward, elimination and round reset. This does not verify audible output on physical speakers.
