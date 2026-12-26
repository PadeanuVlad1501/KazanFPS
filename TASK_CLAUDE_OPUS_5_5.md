# KazanFPS — parallel sprint 2026-12-26
This is the new sprint assignment, superseding older worker assignments for this sprint only. Read AGENTS.md, ARCHITECTURE.md, TESTING.md, ASSETS.md and inspect current main before coding. Godot pinned version, GDScript, Compatibility, Windows, 2–4 local split-screen players sharing one simulation. Preserve Foundry, existing weapons, controls and audio. No new weapons or global weapon rebalance this sprint. Original assets only; references are inspiration, not copied layouts/assets. Separate branch and PR, never merge yourself; no unrelated refactors. Run available headless regression tests and document actual results and manual four-player checks. Coordinate any shared contract changes before relying on them. Do not overwrite another agent's files.

# Claude Opus 5.5 — BALLISTIC
Branch feature/ballistic from updated main. Own gameplay, player ability integration, neutral NPCs, economy, HUD, lobby/mode and map registration. Gemini owns new maps. Use temporary test arena/fixtures until map PR lands; do not edit Gemini map files.

## Mode design (provisional tunable defaults)
Apex Arenas-inspired round-based 2v2 with bounty economy and PvPvE. Four local players, one life per round except purchased self-revive. Best of 9 (first to 5), 25s buy phase, 150s combat, 5s round end. Team elimination wins; timeout resolves by surviving players, then total remaining health fraction, otherwise draw. Draws do not award round wins; cap total rounds with a draw if necessary. Starting credits 1000 per player, round stipend 500, win bonus 150, player kill 250, neutral kill 100, bounty bonus 300. Credits persist across rounds, reset on new match. Purchases are individual, weapons and abilities last one round by default; no real money. Free starter pistol or cheapest existing suitable weapon; reuse existing arsenal and data-driven prices. No new weapon models or global balance changes. Buy only during buy phase, per-slot UI and input; reject insufficient funds, duplicate non-stackable purchases and out-of-phase actions atomically. No weapon fire or enemy damage during buy phase. Preserve FFA/TDM behavior.

## Bounty
Each player gets one opposing target per round (balanced deterministic assignment; both enemies covered in 2v2). Award bonus once for credited kill of own target. Display target and reward on owner HUD, optionally periodically reveal approximate target location (off by default for split-screen fairness). Do not reassign dead targets mid-round. Neutral kills never count as player bounty. Prevent duplicate payouts from poison, delayed projectiles, revive or simultaneous deaths; central authoritative ledger.

## Purchasable abilities (initial prices, tune in resources)
- Double jump 350: one extra airborne jump, reset on grounded.
- Dash 400: directional burst, 6s cooldown, collision-safe.
- Wallrun 500: eligible walls, max 1.5s, wall jump, cooldown/reattach guard; no infinite climbing.
- Extra health 450: +25 max HP, separate from weapon bonus health; no stacking exploit.
- Self revive 1800: once per round, 5s vulnerable channel, downed state, interruption by damage, revive to 30 HP; round cannot stall indefinitely, resolve team wipe correctly when revive is pending.
- Kill reload 300: next reload within 5s of player kill 30% faster; no stacking.
- Minor lifesteal 350: restore 10 HP after credited player kill, capped at max; no neutral farming.
- Phase shift 700: 2s invulnerability, cannot shoot/interact while phased, 25s cooldown; no clipping or leaving arena; clear on lifecycle transitions.
- Decoy 450: primitive copy of player model runs straight forward until obstacle or 5s expiry, no damage/collision blocking, 20s cooldown; visible to opponents, not a valid scoring target.
Use data-driven ability catalog, per-player runtime state, cooldowns in simulation time, independent input routing. Provide two configurable active ability slots; passive abilities separate, avoid conflict with existing controller bindings. HUD shows credits, bounty, phase/round, abilities and cooldowns. Clean reset on death/round/rematch; pause freezes timers. Keep abilities Ballistic-only by default.

## Neutral NPCs
At least four central hostile bots per round, attack either team on proximity/line of sight, patrol within central zone, return to zone if target leaves, simple navigation and telegraphed ranged attacks. Use bounded AI updates and shared world, no per-viewport AI. No respawn within round initially. Integrate with central damage service and stable non-player target IDs, not slots 1–4; preserve friendly-fire rules and weapon hit attribution. NPC kills reward only actual credited player once, NPC kills of players award no player credits. NPCs must not count toward team elimination. No new player weapons needed. Use original primitive visuals.

## Map contract (shared with Gemini)
Proposed res://maps/freight_district.tscn and res://maps/ballistic_district.tscn; use existing spawn conventions plus Node3D groups ballistic_team_1_spawn, ballistic_team_2_spawn, ballistic_neutral_spawn; Area3D groups ballistic_team_1_buy, ballistic_team_2_buy, ballistic_neutral_zone; collision bodies ballistic_wallrun_surface; NavigationRegion3D for NPCs. Coordinate changes in PR. Register Freight District for FFA/TDM and Ballistic District for Ballistic; avoid hard preload until scenes exist. Test with fixture and clearly label unavailable production maps. Own lobby integration.

## Implementation order / acceptance
1. Round state machine, economy, bounty and tests.
2. Ability framework, movement/passives, phase/decoy/revive and tests.
3. Neutral NPCs, damage integration, HUD and map registration.
4. Regression and integration. Test 2v2 four independent controllers, purchases, kill attribution, simultaneous kills, timeout, self-revive, neutral rewards, cooldown/pause, round reset, no ability leakage into FFA/TDM, existing audio and weapon regressions. Use current contracts; propose minimal changes if needed, document compatibility. Open PR with test output, tuning table, controls and remaining blockers.