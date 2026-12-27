# KazanFPS

Cel mai joc. credeti-ma pe cuvant babi.

An original retro 3D arena FPS for 2–4 people sharing one Windows PC. Designed for quick, chaotic couch matches, distinct weapons and potato-friendly graphics.

**Status (integrated sprint):** local 2–4-player split-screen, the real four-weapon arsenal, animated operators and combat HUD, FFA/TDM on The Foundry and Freight District, and Ballistic on Ballistic District are integrated. Graybox and the Ballistic fixture remain labeled test options. Physical controller, audio-output, performance and Windows playtesting remain pending. See [CORE_GAMEPLAY.md](CORE_GAMEPLAY.md), [docs/ballistic.md](docs/ballistic.md) and [TESTING.md](TESTING.md).

## Start here

- [GAME_DESIGN.md](GAME_DESIGN.md) — gameplay requirements.
- [ARCHITECTURE.md](ARCHITECTURE.md) — shared technical contracts and ownership.
- [BALANCE.md](BALANCE.md) — provisional data-driven tuning.
- [ROADMAP.md](ROADMAP.md) — implementation sequence and Git workflow.
- [AGENTS.md](AGENTS.md) — general instructions and Codex assignment.
- [GEMINI.md](GEMINI.md) — Gemini assignment.
- [TESTING.md](TESTING.md) — acceptance criteria and manual checks.
- [ASSETS.md](ASSETS.md) — visual/audio direction and asset rules.
- [docs/ballistic.md](docs/ballistic.md) — Ballistic mode (rounds, economy, bounty, abilities, neutral NPCs) and the shared map contract.

## Developer setup (Windows)

1. Install Git for Windows and the official **Godot 4.8 stable Standard** editor (GDScript, not .NET; exact tested version: `4.8.stable.official.6b1d9928d`). Both developers must use this version for the first implementation sprint. [Official download](https://godotengine.org/download/archive/4.8-stable/).
2. Clone: `git clone https://github.com/PadeanuVlad1501/KazanFPS.git`.
3. Open a PowerShell terminal in the clone. No WSL, Unity, Blender, MCP, remote inference or additional service is required.
4. Follow [ROADMAP.md](ROADMAP.md): Codex bootstraps the shared project and interfaces first. When that commit is merged, create the two worker branches from the same commit.
5. Open the repository's `project.godot` in Godot (Compatibility renderer) and press F5 for the local match lobby. The original bootstrap diagnostic remains at `tests/core/contract_sandbox.tscn` (F6). See [TESTING.md](TESTING.md), [BOOTSTRAP.md](BOOTSTRAP.md), and [CORE_GAMEPLAY.md](CORE_GAMEPLAY.md).

Use feature branches and PRs; no simultaneous edits to core contracts. Do not commit generated caches, exported builds, credentials, or unlicensed assets. Repository visibility is currently public; no license has been selected for the project, so do not imply it is licensed for redistribution.

## MVP

- Two to four independently controlled players; primarily two DualShock 4 controllers.
- Local FFA and 2v2 Team Deathmatch with adjustable kill target (25 by default).
- Four selectable weapons; a full minute between successful weapon swaps.
- One original industrial arena: The Foundry.
- Split-screen, retro low-res rendering, arcade feedback, Windows target.
- No online play, bots, progression, external backend or large asset pipeline.
