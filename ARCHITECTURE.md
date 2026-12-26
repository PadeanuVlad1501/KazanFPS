# Architecture and shared contract v0.1

The bootstrap implements the shared contracts and test fixtures; production gameplay remains a specification. Codex owns the initial contract commit. Both workers must start from that merged baseline; do not independently invent competing player/weapon interfaces.

## 1. Stack and technical choices

Godot 4.8 stable Standard (`4.8.stable.official.6b1d9928d`), GDScript, Compatibility renderer, Windows native. The exact version is pinned in README; do not upgrade mid-sprint. No third-party addons by default; no Blender, Unity, network transport or external backend. Use typed GDScript where helpful, built-in scenes/resources, simple models generated in Godot, and resource-driven settings. Local simulation runs once with a fixed physics tick (initially 60 Hz), independent of render resolution.

## 2. Layout and ownership

Paths are proposed and become firm at bootstrap:

| Path | Owner | Content |
|---|---|---|
| project.godot, export_presets.cfg | Codex | Settings, root scene, input defaults, Windows export |
| core/contracts/ | Codex bootstrap; changes jointly agreed | Stable shared interface scripts and data classes |
| core/match/ | Codex | Settings, lobby/player roster, rules, scores, camera layout, spawn |
| player/ | Codex | CharacterBody3D, device input, movement, health/status lifecycle, inventory |
| ui/ | Codex | Global menus and per-player HUD |
| weapons/implementations/ | Gemini | Reaper, Last Stand, Moonblade, Chimera scripts/scenes |
| weapons/data/ | Gemini | Editable per-weapon data resources |
| effects/, audio/ | Gemini | Weapon visuals/audio, reusable bounded effect services |
| assets/weapons/ | Gemini | Original weapon meshes/textures |
| assets/characters/ | Codex | Primitive low-poly characters with team colors |
| maps/, assets/environment/ | Codex integration (after core) | Arena, spawn markers and materials |
| tests/core/, tests/integration/ | Codex | Scripted regression and integration checks |
| tests/weapons/ | Gemini | Weapon-specific tests and independent sandbox |
| tests/run_all.gd | Codex | Headless test runner |
| docs at root | Both; explicit coordination | Design/architecture/balance precede implementation |

No overlapping scene ownership. Avoid editing project.godot from the weapons branch. Never commit .godot/, exports, editor cache, or credentials. Commit .uid files and Godot asset import settings when source-controlled. Keep scenes text-format (.tscn/.tres) whenever possible.

## 3. Scene and simulation model

Recommended root:
- Main / GlobalUI (menus, lobby, pause, scoreboard)
- MatchRoot / Arena (one Node3D world, static bodies, SpawnPoint markers)
- MatchRoot / Players (2–4 CharacterBody3D instances, independent health, inventory, camera aim state)
- MatchRoot / Projectiles / WorldEffects (shared; only one physics simulation)
- SplitScreenUI / per-player SubViewportContainers, SubViewports with separate cameras and HUD overlays

Each rendered view shares the same MatchRoot World3D (explicitly bind world_3d and set own_world_3d false), not a duplicate map or duplicate simulation. Cameras follow their owner's view transform and are current only in their viewport. Player simulation, raycasts, damage and scoring occur once per physics tick. HUD reads snapshots/signals, never drives simulation. Global UI draws once.

One camera per joined slot. Two players: horizontal split by default; vertical optional. Three: 2x2 with unused tile neutral/scoreboard; four: 2x2. Never create a render viewport for an unused slot. Use integer-ish low-res scaling/nearest where possible and keep HUD at output resolution: start with ~50–70% 3D viewport resolution per tile, configurable. Aim for 60 FPS at 1080p output on target RTX 4050-class laptop, including 4-player stress tests; a goal, not a measured result.

Culling: common world layer, separate body layers per player and a separate first-person viewmodel layer per player (Godot visual masks, not physics layers). Each camera sees world, other players' bodies, its own viewmodel; hide own body and all other viewmodels. Do not parent physical colliders to viewmodels. World melee/projectile/tracer cues may be shown once to all views. Keep camera near-plane/viewmodel clipping manageable without extra render passes.

## 4. Device routing

Use a per-slot input adapter rather than global Input Map states for controller actions. Registry maps assigned physical joypad device IDs to slot IDs; input polling by device or route InputEventJoypadButton/Motion by device. Normalize sticks, triggers, deadzone and edge transitions; one device cannot operate another slot or global movement. Keyboard/mouse reserved to a single slot. The lobby may accept unassigned device join events only in lobby. Handle controller unplug by pausing match, reserving slot and offering explicit rebind/reconnect; never silently assign a new device to an opponent. All adapters flush held/edge inputs on pause/death and require fresh attack/charge presses. Allow one designated player to navigate global pause/menu. Keep axis signs/mapping configurable and verify real DS4 USB/Bluetooth.

InputFrame per physics tick (core/contracts/input_frame.gd):
- move: Vector2, look: Vector2 (stick normalized; mouse delta separately normalized by adapter).
- primary_pressed/held/released, secondary_pressed/held/released, reload_pressed, jump_pressed : bool.
- sprint_held, crouch_pressed (toggle in MVP), pause_pressed : bool.
- select_slot: int (1–4, 0 means no request).
- dt is supplied by the physics tick, not renderer frame.

Menu input exclusively routes UI; never allow a selection to fire a weapon on the same event.

## 5. Weapon integration contract — frozen before parallel work

Bootstrap creates real parseable stubs in core/contracts/ and a test mock. Exact script paths below are shared; prefer type annotations once both scripts exist, avoid circular class dependencies. The shipped base context and combat service are inert, fail-closed classes to subclass; the only active damage implementation in bootstrap is explicitly test-only. No concrete weapon preload in core scripts: discover/register implementation PackedScenes by explicit IDs, use a NullWeapon fallback until the arsenal PR is merged. Both agents can run independently.

### WeaponBase (core/contracts/weapon_base.gd)

Node3D base class instantiated once per slot, per player; weapon scene root extends it. Its state remains alive while unequipped (ammo persistence); unselected instances do not process attacks. The weapon owns ammo, fire/reload/charge timers and its visuals only, never player's HP, score, input or permanent stats. A WeaponBase may have a child ViewModel (visible only in owner view) and audio/effects. Core calls lifecycle methods:

    func equip(ctx: WeaponContext) -> void
    func unequip() -> void
    func step_input(frame: InputFrame, delta: float) -> void
    func cancel_actions() -> void
    func reset_for_spawn() -> void
    func get_modifiers() -> WeaponModifiers
    func get_hud_state() -> Dictionary

- equip stores context and enables viewmodel; unequip cancels actions/hides without refilling ammo; reset_for_spawn resets clip/active states for all weapon instances. Core calls step_input only while selected and alive, once per physics tick. Core clears charge/held edges on lifecycle changes.
- cancel_actions aborts ongoing reload/charge/ADS, never emits an attack. Do not accumulate cooldown access while dead or paused; resume from clean input. Attack/reload timers use simulation delta; no real-world delayed callbacks that fire after death.
- get_modifiers returns a fresh immutable-by-convention data snapshot (see below). Non-Reaper returns defaults. No modifying player stats in weapon code.
- HUD keys required: weapon_id (StringName), ammo (int; -1 no ammo), capacity (int; -1 no ammo), reloading (bool), ads (bool), charge_stage (int 0–3), charge_fraction (float 0–1), can_attack (bool), status_text (String). Optional presentation keys permitted, never required for core logic.
- Core can read modifiers after equip, and HUD every update. Core owns switching and rejects unavailable selections. The implemented WeaponBase exposes `context: WeaponContext`, `equipped: bool`, `weapon_id: StringName`, and `view_model_path: NodePath` (default `ViewModel`). Override lifecycle methods with `super.equip(ctx)`, `super.unequip()`, `super.cancel_actions()` and `super.reset_for_spawn()` where appropriate; if overriding `_ready()`, call `super._ready()`. Base equip assigns the supplied viewmodel visual layer (core camera cull masks isolate the owners), and base unequip clears the context. Weapon scene children must not independently simulate attacks while unequipped.

### WeaponModifiers (core/contracts/weapon_modifiers.gd)

Resource/value snapshot:
- bonus_health: float = 0
- walk_speed_override: float = -1
- sprint_speed_override: float = -1
- crouch_speed_override: float = -1

-1 means use core defaults; Reaper supplies 50, 14, 22, 5.5 from its resource initially. Core replaces the entire modifier snapshot atomically on successful switch, never incrementally stacks. Base HP preserved; remove old bonus, grant new eligible overhealth only once on equip. Same-slot/locked attempts do not change state.

### WeaponContext (core/contracts/weapon_context.gd)

Core supplies one context per player, active only while a match/player is valid. Provide these methods, implemented by core or a weapon sandbox mock:
- get_owner_id() -> int (stable slot ID 1–4)
- get_aim_origin() -> Vector3 (camera/eye position)
- get_aim_direction() -> Vector3 (normalized world forward)
- get_muzzle_transform() -> Transform3D (core default eye/forward offset; weapon visual muzzle may differ)
- get_world() -> World3D (shared authoritative physics world)
- get_projectile_parent() -> Node3D (shared world container)
- raycast(origin: Vector3, direction: Vector3, distance: float) -> Dictionary (empty on miss; hit keys position, normal, collider, target_id; exclude owner; target_id = 0 for geometry)
- melee_targets(origin: Vector3, forward: Vector3, range_m: float, half_angle_deg: float) -> Array[int] (unique visible eligible targets; world occlusion; owner excluded)
- try_apply_damage(target_id: int, hit: DamageEvent) -> bool (true iff actual damage accepted; core verifies ownership/team/alive/spawn protection)
- request_ads(enabled: bool, vertical_fov: float) -> void (owner camera only; reset on cancel/unequip)
- report_attack() -> void (call once when an attack actually executes, including miss; ends owner spawn protection)
- get_owner_view_layer_mask() -> int (only that viewmodel layer)
- is_active() -> bool (valid match and live source; projectiles that outlive a player use shared combat service below)

Core resolves physical query hit->slot; no weapons depend on private Player fields. Hitscan uses aim origin to determine reticle hit and ensure adjacent walls block it (check muzzle-to-hit obstruction if using a displaced firing origin; visual-only offset otherwise). Melee query tests range, cone and line-of-sight. Weapons call report_attack before delivering damage. All damage passes through central service; weapon code cannot directly reduce target health.

### DamageEvent (core/contracts/damage_event.gd)

Value object, no gameplay side effects on creation:
- source_id: int (owner slot)
- weapon_id: StringName (reaper, last_stand, moonblade, chimera)
- amount: float (non-negative direct damage)
- hit_position: Vector3
- poison_duration: float = 0
- poison_dps: float = 0

Direct and poison damage use the same validated health pipeline. Core owns death, damage attribution, status timers, regeneration and team rules (poison carries originating attacker/weapon, refreshes rather than stacks). Store per-target poison as one status, latest accepted poison hit replaces attribution and refreshes duration. A denied friendly-fire or invulnerable hit applies no poison. Keep damage source ID stable across respawn; source death does not invalidate already fired projectile damage while match is running.

For delayed projectiles core provides a shared CombatService (core/contracts/combat_service.gd contract, core/match/ implementation) with `try_apply_damage(target_id: int, hit: DamageEvent) -> bool` and `resolve_target_id(collider: Object) -> int`. The context exposes `get_combat_service() -> CombatService`. Gemini owns projectile scene collision/flight; it snapshots firing source, direction and damage at launch, uses service on collision, and despawns on first eligible hit, geometry, timeout or match end. Ignore shooter collision and avoid repeated callbacks/damage; use swept motion to avoid tunneling. Core may clear delayed projectiles on end/rematch; never use an inactive player context to deliver delayed hits. Weapon swap/death does not despawn existing projectile mid-match.

### Registration and weapon data

Slot IDs are stable: 1=reaper, 2=last_stand, 3=moonblade, 4=chimera. Bootstrap declares manifest resource contract in core/contracts/weapon_catalog.gd; Gemini supplies scenes with fixed paths weapons/implementations/{id}.tscn, weapon-specific .tres resources under weapons/data/. Codex registers scenes from paths with ResourceLoader.exists/load after merge; no hard dependencies before then. Each player's selected weapon and all clips are independent instances; no shared mutable Resource state between players. Resource fields hold configurable tuning, immutable while in a running match; copy runtime state to instance fields. The implemented catalog exposes `get_weapon_id(slot: int) -> StringName`, `get_scene_path(slot: int) -> String`, and `instantiate_weapon(slot: int) -> WeaponBase` (returns null for invalid slot; a new NullWeapon for a missing/invalid scene). The caller owns/parents each returned node; catalog forces stable slot ID. Visual layer 1 is world, 2–5 player bodies, 6–9 owner-only viewmodels. Core owns MatchSettings/MovementSettings resources. Keep BALANCE.md consistent with values and document deviations.

## 6. Health, lifecycle, match logic

Core HealthComponent maintains base HP + separate equipped bonus pool, last damage age, alive flag and status. Clamp health, never allow repeated death signal, reset status on spawn. Ship small typed signals, e.g. health_changed(base_hp, bonus_hp), died(victim_id, source_id, weapon_id), score_changed, weapon_changed, match_finished; production core defines these signals as `health_changed(base_hp: float, bonus_hp: float)`, `died(victim_id: int, source_id: int, weapon_id: StringName)`, `score_changed(player_id: int, score: int)`, `team_score_changed(team_id: int, score: int)`, `weapon_changed(player_id: int, slot: int)`, and `match_finished(winner_id: int)` (FFA winner ID is a slot 1–4, TDM winner ID is a team 1–2, 0 for no winner). They are not yet emitted by the bootstrap mocks. Damage authorization checks active match, target alive, valid source ID, teams, self damage policy (off by default), spawn protection. Poison tick does not double-count a kill. Score update and victory check in one path; reject all further damage after match finished.

Inventory owns active slot, remaining switch time, locks and lifecycle. Advance cooldown in simulation time (not pause); preserve over respawn. On swap cancel old, unequip, replace modifiers, equip new, display HUD. On respawn retain selected weapon and cooldown, reset all mags/charges/poison, initialize health and spawn protection. On new match reset everything. Player movement consumes modifier snapshot, not concrete weapon class.

Spawn points are authored as markers with transform/team preference. Pick a clear unoccupied marker, prefer distance/occlusion from live enemies; fallback must not overlap a player. All maps tested for valid collision/ceilings/escape. TDM teammate colors visible; self and own viewmodel visibility isolated.

## 7. Performance, logging, export

Use simple shared materials, primitive/low-poly mesh geometry, nearest-filter small textures, limited lights, bounded lifetimes for particles/projectiles/audio, pool only if profiling warrants. Avoid postprocessing, GI, realtime reflections, animated high-poly mesh, expensive per-viewport shadow maps, additional camera for scopes. No per-frame file writes or console spam. Add optional debug overlay for FPS, player slot/device, health, cooldown. Provide configurable visual scale and shadows/off preset; measure single/dual/four viewport load. Windows release via pinned editor/export templates; never commit binaries by default.

## 8. Collaboration rules

Only bootstrap/integration alters shared contracts, main project settings, root runner and global scenes. A required contract change is proposed in PR/issue first, with both agent owners notified; merge contract and rebase/merge baseline into both branches before depending on change. Never fake an implementation, claim unrun tests pass, or edit another owner's paths to silence errors. See ROADMAP.md and TESTING.md.
