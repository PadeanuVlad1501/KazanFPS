# Balance — initial playtest values

The weapon behaviors and 60 s weapon-swap cooldown are requirements in GAME_DESIGN.md. Everything below is an initial proposal unless explicitly marked required. Values are not validated; adjust via resources instead of source-code constants. Document observed results and changes in PRs. Units: meters, seconds, HP; movement speeds in m/s. Calculations assume clear hits and no regeneration.

## Match, movement, health

| Parameter | Initial |
|---|---:|
| FFA and TDM kill limit (default, adjustable) | 25 |
| Respawn delay (adjustable) | 3 s |
| Time limit (optional) | off |
| Spawn protection | 1.0 s; ends on successful attack |
| Max base HP (required) | 100 |
| Reaper overhealth (required) | 50 |
| Regen delay | 5 s after latest actual damage |
| Regen rate | 15 HP/s, fill base then eligible bonus |
| Swap cooldown (required) | 60 s |
| Walk / sprint / crouch | 8 / 12.5 / 4 |
| Reaper walk / sprint / crouch | 14 / 22 / 5.5 |
| Jump initial upward speed | 7.2 |
| Gravity | 22 m/s² |
| Ground acceleration / braking / air acceleration | 75 / 100 / 20 m/s² |
| Slide duration / reuse delay | 0.65 / 1.2 s |
| Slide speed | 1.15x equipped sprint cap, then decelerate |
| Character capsule radius / full height | 0.35 / 1.8 m |
| Controller deadzone | 0.18 |
| Controller yaw/pitch max | 220 / 160 deg/s |
| Controller assist starting strength | 0.25 (0–1) |
| Assist cone / max distance | 5 degrees / 25 m; visible enemies only |

Playtest iteration: more responsive acceleration/braking, slightly faster movement and jump, slide-to-jump cancellation only with safe standing clearance. Ground acceleration scales with sprint cap for Reaper; its existing weapon-specific speeds and HP are unchanged. Slide cooldown remains 1.2 s; airborne movement is still limited. Values are provisional until human controller playtesting.

Match setup proposed options: kill limit 5–100, time limit off or 1–30 min, respawn 1–10 seconds. Tune for two players before four. Aim assist is gentle rotational slowdown when close to exposed opposing targets, never moves aim automatically at zero stick input.

## Reaper

| Parameter | Initial |
|---|---:|
| Range | 6 m |
| Sweep full angle | 100 degrees |
| Damage per victim | 30 |
| Attack cooldown (required) | 0.7 s |
| Poison | 2 HP/s for 3 s, refresh not stack |
| Swipe animation | 0.25 s |

## Last Stand

| Parameter | Initial |
|---|---:|
| Cylinder / pellets per shot (required) | 5 / 5 |
| Normal pellet damage | 9 |
| Fifth-shot pellet damage | 13 |
| Normal / ADS spread half-angle | 8 / 4 deg |
| Shot interval | 0.55 s |
| Reload time | 1.5 s |
| Effective max ray distance | 35 m |
| ADS FOV | 55 deg (baseline 75 deg vertical; tune in split-screen) |

Normal full-pellet shot: 45 HP, boosted: 65 HP. No headshot multipliers in MVP. Farther and moving shots should be less reliable.

## Moonblade

| Parameter | Initial |
|---|---:|
| Melee base damage | 35 |
| Melee range / full angle | 3.2 m / 100 deg |
| Stage 1 threshold / damage | 0.45 s / 40 |
| Stage 2 threshold / damage | 0.95 s / 45 |
| Stage 3 threshold / projectile damage | 1.6 s / 60 |
| Attack recovery | 0.65 s |
| Projectile speed / max lifetime | 28 m/s / 2 s |

Stage bonuses +5/+10 and projectile release at stage 3 are requirements. Tune thresholds and projectile strength to make charging a meaningful tradeoff.

## Chimera

| Parameter | Initial |
|---|---:|
| Magazine / sniper ammo cost (required) | 40 / 10 |
| Rifle damage / fire rate | 9 HP / 10 rounds/s |
| Rifle spread half-angle | 3 deg |
| Sniper damage (required vs standard target) | 50 HP regardless of hit location |
| Sniper shot interval | 0.8 s |
| Reload time | 1.7 s |
| Range hip / sniper | 60 / 100 m |
| ADS FOV | 35 deg |

A normal target takes 12 rifle body hits (108 HP) or 2 sniper hits (100 HP); Reaper takes 17 rifle hits (153 HP) or 3 sniper hits. No deliberate headshot advantage in MVP.

## Playtest goals

- Can each weapon win at its intended range? Does a Reaper sprint actually feel controllable with DS4? Lower speed/adjust acceleration before extending range.
- Check time-to-kill, hit readability, perceived ADS benefit, charge risk/reward, and whether the one-minute lock creates interesting commitment rather than frustration.
- Record matchup, settings, approximate FPS and subjective issues; adjust one or two related variables at a time. Don't claim balance from arithmetic alone.


## Ballistic mode (provisional, resource-driven)

Values live only in `core/ballistic/ballistic_defaults.tres` (rounds, economy, weapon prices, NPCs) and `core/ballistic/ability_catalog.tres` (ability prices/timings); the full table is in [docs/ballistic.md](docs/ballistic.md). No weapon stat changes: Ballistic reuses the arsenal above unchanged and only prices it (Last Stand free, Moonblade 550, Reaper 650, Chimera 800). Ballistic disables regeneration by default (`regeneration_enabled = false`). Neutral sentries: 60 HP, 12 HP telegraphed bolt (0.8 s wind-up, 1.8 s cooldown, 26 m), 18 m aggro, 4.5 m/s. All untested on hardware.
