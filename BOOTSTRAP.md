# Bootstrap handoff

The initial project and stable interfaces are implemented on `feat/bootstrap`. This is a technical baseline, **not a playable game**.

## Engine and launch

Godot 4.8 stable Standard (tested `4.8.stable.official.6b1d9928d`), Compatibility renderer, GDScript, 60 Hz simulation. No dependencies or plugins. On Windows import `project.godot` through the Godot project manager and press F5. The diagnostic scene shows a tiny 3D blockout, an in-memory mock probe and the catalog's four slot IDs. Press Run mock contract probe to repeat it. Real player input, match rules, weapons and Foundry are deliberately absent.

From the project directory (replace `godot` with the actual executable path where necessary):

    godot --headless --path . --editor --import
    godot --headless --path . --script res://tests/run_all.gd
    godot --headless --path . --quit-after 5

## Actual bootstrap checks

- Godot imported the project and registered classes successfully on Linux, using the pinned official build.
- One bootstrap headless suite: **44 checks, 0 failures** (neutral/per-player InputFrame, fail-closed base service/context, fixed slots and placeholder instances, viewmodel layers, fresh modifier/HUD state, attack attribution, mock damage, ADS lifecycle, ammo preservation, inactive owner, spawn reset and delayed projectile service).
- Launching the diagnostic scene in headless mode for five frames exited 0 without script errors.
- Not yet tested: Windows GUI rendering, DS4 hardware, production weapons/physics, real damage, performance, local multiplayer, Foundry, export. Weapon and integration suites are reported as not present, not passed.

## Fixed class paths and ownership

`core/contracts/` holds InputFrame, DamageEvent, WeaponModifiers, CombatService, WeaponContext, WeaponBase, NullWeapon and WeaponCatalog. Read the actual scripts and [ARCHITECTURE.md](ARCHITECTURE.md) before extending them. Each weapon scene extends WeaponBase and lives at the agreed `weapons/implementations/{id}.tscn` path. Do not preload concrete scenes in core; catalog instantiates fresh scenes or safe fallback per slot.

Fixtures in `tests/core/`: BootstrapMockCombatService, BootstrapMockWeaponContext, BootstrapProbeWeapon, contract_sandbox and test_contracts. Mock queries consume pre-arranged fixture data; they are not actual physics or match validation. Gemini may reuse these fixtures or create its own tests in `tests/weapons/`. Production CombatService and WeaponContext must subclass and implement the real validation/queries; do not use mocks in a real match.

## After PR review

Both developers start from exactly the **merged** bootstrap commit. Create `feat/core-gameplay` and `feat/arsenal` then, not before. Use the existing issue assignments and [ROADMAP.md](ROADMAP.md) prompts. Core replaces the sandbox as the main entry scene when its production scene exists. Gemini does not change `project.godot`, root runner, contracts or core tests. Worktree/clone separation remains mandatory.
