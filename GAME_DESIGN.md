# KazanFPS — Game Design v0.1

**Purpose:** a fast, readable and satisfying original couch arena FPS. Playability outranks invented tuning values. Keep all non-essential numbers editable, test on controllers, and revise using playtest evidence. Requirements in this document outrank the provisional numbers in BALANCE.md.

## 1. Match loop and menus

- One local simulation, 2–4 human players. Primary experience: two players, each with a DualShock 4. Support one keyboard/mouse participant as an alternative, not one keyboard per player.
- On the join screen each physical device claims exactly one slot. Players can leave before starting; display device and player color. Configure mode, kill limit, respawn delay and optional time limit; choose initial weapon for each player. Start only with at least two joined players and a valid mode.
- FFA: individual kills, 2–4 participants, first player to the selected kill limit wins. Default 25.
- TDM: balanced 2v2 for four participants; a two-player 1v1 team match is allowed for testing/flexibility; block uneven three-player TDM. Default 25 team kills. Friendly fire off by default. Allow changing teams before starting.
- Death -> short respawn countdown (initially 3 s) -> safe spawn with full health and the current weapon. Do not count suicides or environmental deaths as kills. A match winner and final scoreboard freeze combat; offer rematch or lobby.
- No AI bots, networking, accounts, progression, loot or campaign in MVP.
- Optional time limit defaults off. If time expires, highest score wins; tied scores use sudden death (next eligible scoring kill). Avoid duplicate scores and duplicate match-end events.

## 2. Player

- Very simple original low-poly human silhouettes; color/shape distinguish players and teams. No elaborate skeletal animation required.
- FPS movement: walk, sprint, jump, crouch, slide. Responsive acceleration/deceleration, gravity, collision, air control limited enough to remain readable. Crouch collider changes safely; don't stand inside ceilings. Slide starts from sprint and has a cost/cooldown; cancel safely.
- Standard 100 HP. Reaper adds a separate 50 HP overhealth pool and a large movement bonus while equipped. Damage depletes bonus pool first; removing Reaper removes its remaining bonus immediately without changing ordinary HP or healing ordinary HP.
- Out-of-combat regeneration after a configurable delay. Incoming damage (including poison) resets delay. Regen restores base HP, then available equipped overhealth; never exceed current maxima.
- All four slots exist from spawn; select by 1/2/3/4 or mapped D-pad. Initial weapon choice is free before combat. Successful changes are immediate and trigger a global **60-second weapon-swap cooldown**. During cooldown reject different slots, show time remaining; selecting the current slot does nothing. First in-match change may be made immediately; after that lock lasts across deaths, neither death nor reselect clears it. Rematch resets lock.
- Unequip old modifiers, apply new ones once; no stacking, no refill of inactive magazines, no bypass via switching during reload/charge. Reaper grants its separate bonus pool on successful equipment, never on a failed or same-slot request.
- Mouse/keyboard and controller sensitivity options, configurable deadzone and mild controller-only aim assist. No snapping through walls or automatic tracking; prioritize user input.

## 3. Arsenal

Each weapon is an intentional playstyle; art remains original. All ammunition values, timings and damage live in data resources. Normal gun animations may be basic; melee swipe/charge and impact feedback deserve more attention. Rays/projectiles are fictional game mechanics.

### Slot 1 — Reaper (mobility/poison)
- Long curved melee implement, one short sweeping harvest-like motion.
- Directional cone/sweep, nominal range 6 m (within 5–7 m), blocked by solid geometry; hit each victim at most once per swing. May hit multiple visible opponents. Cooldown 0.7 s.
- Poison on hit, short damage-over-time effect; refreshed, not stacked, by further hits, cleansed on death.
- While equipped: 50 overhealth and high movement speed. Initial tuning: normal equipped movement 14 m/s, sprint cap 22 m/s; adjust upward toward 30 only if testing supports it.
- Secondary attack: none in MVP. No ammo/reload.

### Slot 2 — Last Stand (scatter revolver)
- Original oversized futuristic five-chamber hand cannon: angular silhouette, heavy barrel and chunky rear frame. The brief calls for a powerful sci-fi revolver look; do not copy any existing game's model, textures, logos or distinctive exact silhouette.
- 5 rounds per cylinder. Each shot fires exactly 5 hitscan pellets with configurable spread. All pellets have one hit per ray; a wall blocks pellets.
- The fifth shot of a full cylinder has boosted damage and conspicuous feedback. Partial reload restores a full cylinder and resets shot count; no trick that yields stronger fifth shots early.
- Hold secondary for aim-down-sights, with a tighter pellet spread and FOV reduction. Primary is semi-auto (one shot per deliberate trigger press). Reload fills cylinder after animation/time. Infinite reserve, no passive regen.

### Slot 3 — Moonblade (charged energy blade)
- Original large luminous sword with a readable silhouette and custom magical-energy VFX.
- Primary press: uncharged melee swipe. Hold secondary to charge; release secondary to execute the reached stage automatically:
  - Below stage 1: baseline melee attack.
  - Stage 1: melee base +5 damage.
  - Stage 2: melee base +10 damage.
  - Stage 3: release a single original energy projectile instead of a melee swing.
- Show stages with color, light/sound and HUD; no release input needed after releasing secondary. Holding caps at stage 3; no auto-fire.
- No primary attacks while charging. Cancel charge on swap, death, disconnect, pause/match end; require fresh press after resume. Projectile collides with first eligible world/player hit, despawns after lifetime, no wall penetration, no ammo.
- The implementation takes the broad charge-and-projectile concept, not a reconstruction of another game's sword, animations or effects.

### Slot 4 — Chimera (rifle/sniper hybrid)
- 40-round magazine; infinite reserve, manual reload.
- Hip-fire is full-auto, relatively low damage; recoil, spread and cadence keep sustained fire distinct.
- Hold secondary to enter ADS/sniper mode. Each sniper shot costs exactly 10 rounds and is semi-auto; if fewer than 10 rounds remain, don't fire and show reload prompt. Normal targets at 100 HP require two body hits; no headshot multiplier in sniper mode (50 damage anywhere). A full 150 HP Reaper takes three clean sniper hits before regeneration.
- ADS scope is per-player UI (no extra render camera). ADS and reload cancel safely on switch/death. Both modes use the same persistent magazine.

## 4. Controls

| Action | DualShock 4 | Keyboard/mouse |
|---|---|---|
| Move / look | Left stick / right stick | WASD / mouse |
| Primary | R2 | LMB |
| ADS / charge | L2 | RMB |
| Sprint | L3 | Shift |
| Crouch / slide | R3 | Ctrl |
| Jump | Cross | Space |
| Reload | Square | R |
| Direct select | D-pad Up/Right/Down/Left = 1/2/3/4 | 1/2/3/4 |
| Join/confirm | Cross | Enter |
| Pause | Options | Esc |

Per-player input isolation is mandatory. Pause affects the entire local match; entering pause disables gameplay input, and resuming requires fresh attack/charge edges.

## 5. The Foundry

Original industrial arena. Start with procedural/geometric blockout (~60 x 45 m, adjustable). Multiple levels, short ramp routes, open mid lanes and sightlines, side corridors for melee, dense central cover, some elevated platforms with at least two access routes. Avoid dead ends, invisible walls, unreachable spawns and excessive clutter. Keep map generation simple and rendering inexpensive: textured primitives, industrial silhouettes, simple baked or static lights, low-res textures, readable contrasting materials. No real-world recreation or third-party game level.

## 6. Feedback

Every player has independent HUD: HP/overhealth, crosshair, weapon, magazine, swap cooldown, charge stage, hit marker, score and respawn countdown. Global lobby/match result separate from per-player views. Use punchy original arcade sound effects, short muzzle flashes, melee trails, poison indicator, boosted-shot and reload cues, projectile telegraph. Cap simultaneous effects and sounds. No screen-shake that makes split-screen unusable; per-player adjustment and disable option.

## 7. MVP acceptance

Two DS4 controllers can join, select loadouts, move/aim/shoot independently, use all weapons, score, die, respawn and play a complete adjustable FFA match. Four-DS4 split-screen and a full 2v2 match also work, with stable performance and readable HUD. Testing must prove the weapon lock and health/modifier lifecycle cannot be bypassed. See TESTING.md.
