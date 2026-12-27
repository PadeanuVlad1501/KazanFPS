# KazanFPS — Large Maps (`Freight District` & `Ballistic District`)

Branch: `feature/large-maps`  
Godot version: `4.8.stable.official.6b1d9928d` (Standard, GDScript, Compatibility renderer, Windows)  
Asset provenance: 100% original procedural 64×64 nearest-filtered textures (`res://assets/environment/large_map_materials.gd`) and batched low-poly static geometry (`res://maps/shared/map_geometry_builder.gd`). Zero external/third-party assets, zero custom shaders, zero real-time shadow maps, zero heavy postprocessing.

---

## Scene Paths & Integration Quick Reference

| Map | Scene Path | Root Script / Class | Footprint | Target Modes |
|---|---|---|---|---|
| **Freight District** | `res://maps/freight_district.tscn` | `res://maps/freight_district/freight_district.gd` (`FreightDistrictArena`) | `100 × 84 m` (8,400 m²) | FFA, 2v2 TDM |
| **Ballistic District** | `res://maps/ballistic_district.tscn` | `res://maps/ballistic_district/ballistic_district.gd` (`BallisticDistrictArena`) | `90 × 74 m` (6,660 m²) | Ballistic (2v2 PvPvE), standalone FFA/TDM compatible |

### Standalone Previews (Playable Without Lobby / Opus Branch)

Open in Godot and press **F6**, or run from repository root:

- **Freight District Preview + Walkabout**: `res://tests/maps/freight_preview.tscn`  
  Keys `1–5` switch landmark cameras; `Tab` toggles a live `KazanPlayer` walkabout (`WASD`, mouse look, `Shift` sprint, `Space` jump, `Ctrl` crouch/slide).
- **Ballistic District Preview + Walkabout**: `res://tests/maps/ballistic_preview.tscn`  
  Keys `1–6` switch landmark cameras; `Tab` toggles a live `KazanPlayer` walkabout; `B` drops the player into the North Wallrun Canal to verify `FallRecovery`.

---

## 1. Freight District (`res://maps/freight_district.tscn`)

Original rural-industrial rail and freight compound inspired by classic three-lane elevated freight-yard FPS arenas, substantially larger than The Foundry (`60 × 45 m` → `100 × 84 m`, 3.1× area).

### Visual Overview & Top-Down Layout

| Overview | Top-Down Orthographic Layout |
|---|---|
| ![Freight District Overview](screenshots/freight_overview.png) | ![Freight District Top-Down](screenshots/freight_topdown.png) |

| Central Freight Street | North Rail Yard & Boxcars |
|---|---|
| ![Freight Street](screenshots/freight_street.png) | ![Freight Rail Yard](screenshots/freight_railyard.png) |

```text
                        NORTH (Z = -42) — RAIL YARD LANE (Gravel)
  +-----------------------------------------------------------------------------------+
  | [T1 NW]    [Flank]     [Switch Bunker]         [Flank]                 [T2 NE]    |
  |  (Silos)  [===Boxcar W===]          [===Boxcar E===]            [Blue Switch Hse] |
  |           ------ Track ------ [Flatbed] ------ Track ------                       |
  | [T1 Silo]           /==== [Signal Gantry Y=3.4m] ====\                            |
  |====================|============= || =================|===========================|
  | [T1 N]   [Truck]   |   [Trailer]  ||  [Crate]         |   [Cargo]      [T2 N]     |
  |                    |       [Weighbridge Hub]          |  CENTER (Asphalt Street)  |
  | [T1 S]             |   [Crate]    ||  [Trailer]       |                [T2 S]     |
  |====================|============= || =================|===========================|
  | [T1 Dock][Loading] | [ Red Brick  ||   Blue Packing ] | [Freight]      [T2 Dock]  |
  |                    | [  Barn      ==    Warehouse   ] |  Dock                     |
  |                    | [ (2-Story)  ||   (2-Story)    ] |                           |
  | [T1 SW]  [Flank]   |       [South Alley Baffle]       | [Flank]        [T2 SE]    |
  +-----------------------------------------------------------------------------------+
  WEST (X = -50, Team 1)    SOUTH (Z = +42) — WAREHOUSE LANE        EAST (X = +50, Team 2)
```

### Landmarks, Lanes & Pacing
- **North Lane — Rail Yard (`Z ∈ [-42, -16]`)**: Dual tracks, two walk-through burnt-orange boxcars (`4.4 m` wide open center doors), central olive flatbed with climbable loading ramps, elevated **Signal Gantry (`Y = 3.4 m`)** accessed via twin `21.8°` ramps, and an outer gravel flank alley with a central rail-signal sightline baffle.
- **Center Lane — Main Freight Street (`Z ∈ [-16, +16]`)**: Asphalt road flanked by staggered flatbed trailers and timber crates, anchored by the **Weighbridge Crossroads** (walk-through ground archway + elevated `Y = 3.4 m` roof deck linked by steel skybridges to both the North Signal Gantry and the South Warehouse Upper Bridge).
- **South Lane — Warehouses (`Z ∈ [+16, +42]`)**: Two full walkable two-story interiors (**Red Brick Freight Barn** West, **Blue Corrugated Packing Warehouse** East), each with 4 wide ground exits, an interior `21.8°` ramp up to a `Y = 3.4 m` overlook loft facing Freight Street, a connecting upper skybridge, and a southern back-alley flank with a central cargo sightline baffle.
- **Home Anchors**: Twin **Cream Grain Silos** + Timber Loading Dock on West (Team 1); **Blue Switch House** + Olive Cargo Container Stack on East (Team 2).
- **Contact Timing**: At baseline movement (`walk 8.0 m/s`, `sprint 12.5 m/s`), outer Team 1 / Team 2 yard spawns (`X = ±45`) reach mid-map contact (`X = ±10..0`, ~38–55 m route distance around cover/ramps) in ~4–7 s sprinting / ~8–11 s walking/flanking, with continuous cover every 12–18 m and zero dead empty corridors.

### Freight District Spawn Markers (16 Total: 8 Team 1, 8 Team 2)

Exposed both on `FreightDistrictArena.spawn_points` / `spawn_teams` (duck-type compatible with `GrayboxArena` and `MatchArena` / `LocalMatch.choose_spawn`) and as `Marker3D` children under `Spawns` with `metadata/team` (`1` or `2`) and groups `freight_spawn`, `team_1_spawn` / `team_2_spawn`. All 64 cross-team pairs have verified zero direct spawn-to-spawn LOS.

| # | Marker Name | Position `(x, y, z)` | Team | Landmark Pocket |
|---|---|---|---|---|
| 1 | `Spawn_T1_NW_Rail` | `(-45.5, 0.08, -36.0)` | 1 | NW Rail Alley |
| 2 | `Spawn_T1_West_Silo` | `(-45.5, 0.08, -19.5)` | 1 | West Twin Silos |
| 3 | `Spawn_T1_Yard_North` | `(-44.5, 0.08, -4.5)` | 1 | West Yard North of Truck |
| 4 | `Spawn_T1_Yard_South` | `(-44.5, 0.08, 6.0)` | 1 | West Yard South of Truck |
| 5 | `Spawn_T1_Barn_Dock` | `(-44.0, 0.08, 23.5)` | 1 | West Loading Dock |
| 6 | `Spawn_T1_SW_Alley` | `(-43.0, 0.08, 37.5)` | 1 | SW Back Alley |
| 7 | `Spawn_T1_NW_Flank` | `(-29.0, 0.08, -37.5)` | 1 | NW Outer Rail Flank |
| 8 | `Spawn_T1_SW_Flank` | `(-29.0, 0.08, 37.5)` | 1 | SW Back Alley Flank |
| 9 | `Spawn_T2_NE_Rail` | `(45.5, 0.08, -36.0)` | 2 | NE Rail Alley |
| 10 | `Spawn_T2_Switch_Yard` | `(45.5, 0.08, -21.5)` | 2 | East Switch House |
| 11 | `Spawn_T2_Yard_North` | `(44.5, 0.08, -4.5)` | 2 | East Yard North of Cargo |
| 12 | `Spawn_T2_Yard_South` | `(44.5, 0.08, 6.0)` | 2 | East Yard South of Cargo |
| 13 | `Spawn_T2_East_Dock` | `(44.0, 0.08, 23.5)` | 2 | East Freight Dock |
| 14 | `Spawn_T2_SE_Alley` | `(43.0, 0.08, 37.5)` | 2 | SE Back Alley |
| 15 | `Spawn_T2_NE_Flank` | `(29.0, 0.08, -37.5)` | 2 | NE Outer Rail Flank |
| 16 | `Spawn_T2_SE_Flank` | `(29.0, 0.08, 37.5)` | 2 | SE Back Alley Flank |

---

## 2. Ballistic District (`res://maps/ballistic_district.tscn`)

Original clean, sunlit modern urban tactical arena inspired by streamlined tactical-shooter urban plazas, engineered specifically for the Ballistic 2v2 PvPvE round mode (buy zones, neutral NPC courtyard, flanks, rooftop balconies, mobility abilities, containment, and fall recovery).

### Visual Overview & Top-Down Layout

| Overview | Top-Down Orthographic Layout |
|---|---|
| ![Ballistic District Overview](screenshots/ballistic_overview.png) | ![Ballistic District Top-Down](screenshots/ballistic_topdown.png) |

| Central Neutral NPC Courtyard | North Shop Promenade & Wallrun Canal |
|---|---|
| ![Ballistic Courtyard](screenshots/ballistic_courtyard.png) | ![Ballistic North Wallrun](screenshots/ballistic_wallrun_north.png) |

```text
                       NORTH (Z = -37) — SHOP PROMENADE & WALLRUN CANAL
  +-------------------------------------------------------------------------------+
  | [WR NW]          [====== WALLRUN NORTH CHASM (Canal Drop) ======]    [WR NE]  |
  |         /==Ramp==[NW Mint Shop]   [Kiosk]   [NE Mint Shop]==Ramp==\           |
  |                  [Roof Y=3.6m ]             [Roof Y=3.6m ]                    |
  |=================[Overlook]=== [WR]  ARCH  [WR] ===[Overlook]==================|
  |  TEAM 1 BUY  |             |  (N1)  (N5)  (N2)  |             |  TEAM 2 BUY   |
  |  (Cobalt     |  [Planter]  |    CENTRAL GOLD    |  [Planter]  |  (Coral       |
  |   Alpha      | [Screen]    ARCH   [Monument]  ARCH   [Screen] |   Omega       |
  |   Plaza)     |  [Planter]  |  NEUTRAL COURTYARD |  [Planter]  |   Arcade)     |
  |  T1 Spawns 4 |             |  (N3)  (N6)  (N4)  |             |  T2 Spawns 4  |
  |=================[Overlook]=== [WR]  ARCH  [WR] ===[Overlook]==================|
  |                  [=== South Rooftop Skywalk Bridge (Y=3.6m) ===]              |
  |         \==Ramp==[SW Ochre Mkt]  [Pavilion] [SE Ochre Mkt]==Ramp==/           |
  |                               [==== WR SOUTH ====]                            |
  +-------------------------------------------------------------------------------+
  WEST (X = -45, Team 1)     SOUTH (Z = +37) — MARKET ALLEY      EAST (X = +45, Team 2)
```

### Shared Integration Contract Reference (Opus / `feature/ballistic`)

All contract nodes exist directly in `res://maps/ballistic_district.tscn` (markers, `Area3D` zones, and pre-baked `NavigationRegion3D`), while `ballistic_wallrun_surface` `StaticBody3D` colliders are registered synchronously during `_ready()`.

| Group / Node | Type | Count | Coordinates / Dimensions | Purpose |
|---|---|---|---|---|
| `ballistic_team_1_spawn` | `Marker3D` | 4 | `(-40.5, 0.08, -9 / -3 / +3 / +9)` facing `+X` | Team 1 round spawns (all inside `Team1BuyZone`) |
| `ballistic_team_2_spawn` | `Marker3D` | 4 | `(+40.5, 0.08, -9 / -3 / +3 / +9)` facing `-X` | Team 2 round spawns (all inside `Team2BuyZone`) |
| `ballistic_neutral_spawn` | `Marker3D` | 6 | `(±10, 0.08, ±9.5)` and `(0, 0.08, ±9.0)` | Central neutral NPC spawns (all on baked NavMesh & inside `NeutralCourtyardZone`) |
| `ballistic_team_1_buy` | `Area3D` | 1 | Center `(-38, 3, 0)`, `BoxShape3D(13, 6, 27)` | Protected Team 1 buy plaza (`collision_mask = 2`) |
| `ballistic_team_2_buy` | `Area3D` | 1 | Center `(+38, 3, 0)`, `BoxShape3D(13, 6, 27)` | Protected Team 2 buy arcade (`collision_mask = 2`) |
| `ballistic_neutral_zone` | `Area3D` | 1 | Center `(0, 3.5, 0)`, `BoxShape3D(29.2, 7, 27.2)` | Neutral NPC patrol/containment boundary |
| `ballistic_wallrun_surface` | `StaticBody3D` | 8 | See table below (`collision_layer = 1`) | Safe, smooth, cyan-chevron wallrunnable panels |
| `CentralNavRegion` | `NavigationRegion3D` | 1 | `res://maps/ballistic_district/central_navmesh.tres` | Pre-baked NavMesh (`81` vertices, `79` polygons) covering `X∈[-15.2,+15.2], Z∈[-14.2,+14.2]` |

#### Wallrun Surface Panels (`ballistic_wallrun_surface`)
1. `Wallrun_NorthChasm` — `(0.0, 2.2, -36.70)`, size `(20.0, 4.2, 0.45)` — spans the North Express Canal shortcut.
2. `Wallrun_NW_Rollout` — `(-34.0, 2.0, -36.70)`, size `(11.0, 3.6, 0.45)` — Team 1 north flank rollout wall.
3. `Wallrun_NE_Rollout` — `(+34.0, 2.0, -36.70)`, size `(11.0, 3.6, 0.45)` — Team 2 north flank rollout wall.
4. `Wallrun_NW_Courtyard` — `(-9.2, 1.9, -14.48)`, size `(9.6, 3.2, 0.36)` — North courtyard outer wall (west of arch).
5. `Wallrun_NE_Courtyard` — `(+9.2, 1.9, -14.48)`, size `(9.6, 3.2, 0.36)` — North courtyard outer wall (east of arch).
6. `Wallrun_SouthAlley` — `(0.0, 2.0, +36.70)`, size `(16.0, 3.6, 0.45)` — South market alley outer express wall.
7. `Wallrun_SW_Courtyard` — `(-9.2, 1.9, +14.48)`, size `(9.6, 3.2, 0.36)` — South courtyard outer wall (west of arch).
8. `Wallrun_SE_Courtyard` — `(+9.2, 1.9, +14.48)`, size `(9.6, 3.2, 0.36)` — South courtyard outer wall (east of arch).

#### Mobility, Boundaries & Fall Recovery
- **Ability-Optional Baseline**: Every rooftop balcony (`Y = 3.6 m`), overlook, and flank route is fully traversable on foot via `22.7°` ramps and safe ground walkways without requiring purchased abilities.
- **Ability Skill Routes**: Double-jump stepping awnings (`Y = 2.25 m`, `2.11 m` clearance underneath so standing players walk right under) allow rapid vertical entry onto shop rooftops; 8 cyan-chevron wallrun panels (including the 14 m North Wallrun Canal shortcut) reward Wallrun and Dash purchases.
- **No Map Escape**: Continuous `14.5 m` urban perimeter skyline facades plus a `Y = 14.8 m` sky containment collider (`SkyContainmentCeiling`) prevent any double-jump / dash / wallrun combo from leaving the playable volume.
- **Fall Recovery Helper**: Map-local `FallRecovery/CanalFallRecovery` (`Y = -2.8 m`) and `FallRecovery/GlobalFallRecovery` (`Y = -5.5 m`) `Area3D` triggers detect falling `CharacterBody3D` instances and snap them to the nearest safe deck recovery point (`recovery_points`) with zeroed velocity.

---

## Integration Instructions for Lobby / Mode Registration (Opus)

1. **Map loading (avoid hard `preload` until merged)**:
   ```gdscript
   const FREIGHT_PATH := "res://maps/freight_district.tscn"
   const BALLISTIC_PATH := "res://maps/ballistic_district.tscn"
   ```
   Use `ResourceLoader.exists(path)` and `load(path)` when registering maps in the lobby.
2. **FFA / TDM (`LocalMatch`)**:
   - Both maps expose `spawn_points: Array[Transform3D]` and `spawn_teams: Array[int]` directly on the scene root (matching `GrayboxArena` and `MatchArena`), so `LocalMatch.choose_spawn()` works out of the box if `arena` is typed as `Node3D` or duck-typed via `arena.spawn_points` / `arena.spawn_teams` (or once `MatchArena` lands on `main`, both scripts can optionally extend `MatchArena` in one line).
3. **Ballistic Mode**:
   - Instantiate `res://maps/ballistic_district.tscn` and add it to the match tree.
   - Query `get_tree().get_nodes_in_group(...)` for:
     - Spawns: `&"ballistic_team_1_spawn"`, `&"ballistic_team_2_spawn"`, `&"ballistic_neutral_spawn"`
     - Zones: `&"ballistic_team_1_buy"`, `&"ballistic_team_2_buy"`, `&"ballistic_neutral_zone"`
     - Wallrun colliders: check `collider.is_in_group(&"ballistic_wallrun_surface")` on wall collision contacts
   - Neutral NPCs can immediately query `NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true)` using the pre-baked `CentralNavRegion`.
4. **Re-baking Central NavMesh (if geometry is ever edited)**:
   ```powershell
   godot --headless --path . --script res://maps/ballistic_district/bake_central_navmesh.gd
   ```

---

## Geometry Budgets, Automated Tests & Measured Performance

### Static Geometry & Rendering Budgets (Verified via `test_large_maps.gd`)

| Map | Solids (`StaticBody3D`) | Material Batches (`MeshInstance3D`) | Total Triangles | Lights (Shadowless) | Postprocessing |
|---|---:|---:|---:|---:|---|
| **Freight District** | 152 | 14 | 2,960 | 5 (1 Dir + 4 Omni) | None |
| **Ballistic District** | 136 | 14 | 2,508 | 4 (1 Dir + 3 Omni) | None |

### Automated Regression Results (Godot `4.8.stable.official.6b1d9928d`)

Commands executed cleanly on `feature/large-maps`:

```powershell
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_all.gd
godot --headless --path . --script res://tests/maps/run_large_maps_physics.gd
godot --headless --path . --script res://tests/core/core_smoke.gd
```

| Suite | Checks | Failures | Coverage |
|---|---:|---:|---|
| `res://tests/run_all.gd` (4 suites: contracts, core, weapons, `test_large_maps.gd`) | 600 | 0 | All existing suites + map footprint, spawn metadata, Ballistic contract groups, buy/neutral zone containment, NavMesh presence, budgets, materials, lights |
| `res://tests/maps/run_large_maps_physics.gd` | 124 | 0 | Spawn floor/capsule/exit checks, zero cross-team & buy-zone LOS, flank neutrality vs NPCs, all 15 NavMesh pair paths inside neutral zone, all 8 wallrun ray-hits, connected walkable networks on both maps, perimeter + sky ceiling containment, canal fall recovery, KazanPlayer ramp climb, 4-viewport shared World3D |
| `res://tests/core/core_smoke.gd` | 44 | 0 | Existing lobby/match/split-screen regression preserved |

### 4-Viewport Split-Screen Performance Benchmark (Measured on Local Hardware)

Command: `godot --path . --rendering-method gl_compatibility --script res://tests/maps/capture_maps_and_bench.gd`  
Hardware: **Intel Core i7-8550U @ 1.80 GHz, AMD Radeon R7 M460 (OpenGL 3.3 Compatibility), Windows** (1280×720 2×2 four-viewport shared `World3D`, 90 animated frames per pass after 15-frame warmup, VSync active at 60 Hz):

| Map | 4-View Scale | Avg FPS | Avg Frame (ms) | p95 FPS | p95 Frame (ms) | Max Frame (ms) |
|---|---|---:|---:|---:|---:|---:|
| **Freight District** | 50% (`shrink=2`) | **60.0** | 16.67 | 57.5 | 17.40 | 18.85 |
| **Freight District** | 100% (`shrink=1`) | **57.2** | 17.48 | 42.5 | 23.52 | 33.66 |
| **Ballistic District** | 50% (`shrink=2`) | **60.0** | 16.66 | 57.1 | 17.52 | 18.22 |
| **Ballistic District** | 100% (`shrink=1`) | **60.0** | 16.67 | 58.4 | 17.12 | 17.42 |

> Both maps hit the 60 FPS target at the default 50% potato split-screen scale (and Ballistic hits 60.0 FPS even at 100% full 4-view scale) on an older entry-level AMD Radeon R7 M460 laptop GPU, leaving huge headroom for the target RTX 4050-class laptop.

### Manual Verification Still Needed (Hardware / Post-Merge)
- Physical 2-controller and 4-controller DualShock 4 split-screen playtests on both maps once Opus merges lobby/map registration and Ballistic gameplay (`feature/ballistic`).
- Live playtest tuning of Freight District spawn-to-contact pacing with all 4 weapons (especially Reaper sprint speed and Chimera ADS lanes) and Ballistic District wallrun/dash/double-jump feel with Opus's production ability controller and live Neutral NPC bots.
- 1080p sustained 4-player combat FPS check on target RTX 4050-class hardware.
