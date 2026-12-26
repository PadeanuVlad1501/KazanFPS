# KazanFPS — shared agent instructions (Codex and all contributors)

Read README.md, GAME_DESIGN.md, ARCHITECTURE.md, BALANCE.md, ROADMAP.md, TESTING.md and ASSETS.md before changing code. GEMINI.md further scopes the weapon worker. Gameplay requirements come from GAME_DESIGN; architecture defines integration; BALANCE is provisional. If in conflict, ask the owner before changing a confirmed requirement.

## Working rules

- Windows native, pinned Godot 4 Standard, GDScript and Compatibility renderer. No remote compute, WSL dependency, Unity/Blender requirement, services, add-ons or networking for MVP.
- Start from the agreed merge-base. Work only in your feature worktree/clone. Do not write to main, merge your own PR, reset someone else's branch, or edit another worker's owned files without explicit coordination.
- Small readable typed scripts and reusable scenes/resources. Prefer actual working test scenes over elaborate systems. Give gameplay/controls/rendering priority over decorative assets.
- Never commit secrets, caches, downloaded copyrighted game assets, unapproved binaries or private user details. Keep original art and track asset provenance.
- Document changed design decisions, tests run, untested cases, expected merge conflicts and known flaws in PR. Do not fabricate test results. Don't hardcode BALANCE values in multiple places.
- Fix actual defects, not tests by deleting coverage. No fake functions or hidden dependencies; intentional bootstrap mocks must be named and documented.
- If stuck on a shared contract, open a GitHub issue/PR proposing a precise signature change. Do not silently diverge.
- Finish a small acceptance milestone, report status, and request playtest before building extensive extras. Limit changes to MVP.

## Codex scope

### Phase 0 — first, alone (feat/bootstrap)

1. Initialize Godot 4 project with the Windows-compatible Compatibility renderer. Record exact version in README.
2. Create directories and parseable core/contracts scripts specified in ARCHITECTURE.md: InputFrame, WeaponBase, WeaponContext, WeaponModifiers, DamageEvent, CombatService contract, weapon catalog. Implement a NullWeapon and mock context, a small executable contract test and test runner.
3. Add a minimal test scene and registration strategy without preloading future Gemini scenes. Verify import/parse and headless tests on the pinned version.
4. Commit/PR to main. **Stop here until the human merges this baseline.** Share commit SHA, tests and instructions to Gemini. No parallel arsenal work based on guesses.

### Phase 1 — feat/core-gameplay (after bootstrap merge)

Own core/, player/, ui/, assets/characters/, tests/core/ and project settings.
- Implement per-device join/rebind registry, input adapter, CharacterBody3D movement including sprint/crouch/jump/slide, camera look and modest controller aim assist.
- Implement shared world with independent SubViewports, player HUD, health/status/regen/spawn protection, weapon controller and 60 s switch lock.
- Implement combat service/context (world queries, damage, team policy), FFA/TDM match setup, score, spawn/rematch, pause/disconnect.
- Use placeholder weapons implementing the frozen interface to validate end-to-end before Gemini PR. No production weapon implementations in Codex-owned files.
- Test two and four simulated device inputs; ask human to confirm physical controllers and display routing. Report what cannot be verified without hardware.
- PR for review; do not merge on your own.

### Phase 2 — integration / Foundry

After both feature PRs are reviewed and merged by the human, create feat/integration-map from updated main. Wire the real catalog, build original Foundry arena with geometry/collision/spawns, test each weapon in real gameplay and fix cross-component bugs through agreed ownership. Export Windows build only when requested. Coordinate changes to weapon data with Gemini. Stop when MVP acceptance is reached rather than adding bots/online features.

## Handoff

For each PR: summary, owned paths, exact commit and Godot version, steps to reproduce, test commands/log summary, hardware manual testing needed, known gaps, contract changes (none unless approved). Include quick instructions for launching a two-player match. If no Godot exists on machine, ask for installation or provide truthful blocked status; don't write "tested" without running.
