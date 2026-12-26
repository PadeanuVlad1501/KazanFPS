# Gemini — arsenal and combat presentation

Read AGENTS.md first (shared rules apply), then GAME_DESIGN.md, ARCHITECTURE.md, BALANCE.md, TESTING.md, ASSETS.md and ROADMAP.md. Do not start implementation until Codex's bootstrap is merged and you have the exact same Godot version and baseline commit. Create your own branch `feat/arsenal` from that commit, in an independent clone/worktree.

## Your ownership

- weapons/implementations/, weapons/data/, assets/weapons/, effects/, audio/, tests/weapons/.
- All four complete original weapons: Reaper, Last Stand, Moonblade, Chimera.
- Original low-poly viewmodels, basic ADS/reload/fire animation, stronger melee/charge animations, projectile/poison visual cues, original arcade audio, bounded effect lifetimes.
- Weapon-specific unit/integration tests using bootstrap's mock WeaponContext/CombatService; build an independent sandbox that runs without Codex's unfinished player/match code. Do not edit the shared scene or project.godot.
- Propose changes to tuning based on tests; keep BALANCE.md updated only by agreement or as a separate reviewable patch.

## Contract obligations

Implement WeaponBase lifecycle and return structured HUD and modifier state exactly as defined in ARCHITECTURE. Scene paths: weapons/implementations/reaper.tscn, last_stand.tscn, moonblade.tscn, chimera.tscn. No global input polling or shared mutable ammo state. Core calls step_input per active player, handles health, damage authorization, tags/scoring, poison timers, movement modifiers, camera ADS FOV, swapping and respawns. Gemini provides DamageEvents and visual poison-hit cues; core applies actual poison status/damage, so do not implement a second poison timer in the weapon. Use contract queries and CombatService only; no direct access to private Player HP or score. Weapon runtime ammo persists on swapping, resets on spawn only. Original models and effects: do not copy exact commercial weapon geometry, textures, logos or audio.

## Milestones

1. Minimal common scene visuals/data; implement and test Reaper sweep and poison event + modifiers.
2. Last Stand: 5 pellets / 5 rounds / 5th boosted, ADS and reload.
3. Moonblade: clean charge state machine, stages, release and swept projectile.
4. Chimera: automatic hip-fire and semi-auto 10-round-cost 50-HP sniper.
5. Add punchy SFX, animations, cheap VFX, and full weapon tests. Confirm independent instances, pause/death/swap cancellations and no friendly/wall penetration bypass through context.
6. Submit PR to main (do not merge yourself). Provide exact Godot version, commands, test outcomes, placeholders/limitations and a short demonstration script. Codex will integrate the scenes after approval.

If you need a new interface, propose a small contract change with Codex before implementing it locally. Keep all non-MVP ideas out. Do not implement core movement, match logic, HUD, actual health/poison lifecycle or map.
