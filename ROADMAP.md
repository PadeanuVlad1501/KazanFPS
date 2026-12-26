# Roadmap and Git workflow

## Milestones (ordered by dependencies)

| Stage | Owner | Deliverable / gate |
|---|---|---|
| 0 Documentation | Project director | Design/architecture/balance/tests and work plan committed to main |
| 1 Bootstrap | Codex | Pinned Godot project + parseable frozen contracts + mock/null weapon + test runner; reviewed and merged |
| 2A Core gameplay | Codex | Device routing, local views, player, scoring, health, lobby/match and placeholders |
| 2B Arsenal | Gemini | Four original weapon scenes with contract tests, audio and effects; parallel with 2A after bootstrap |
| 3 Integration/map | Codex with Gemini review | Real arsenal wired, original Foundry, end-to-end tests, tuning |
| 4 Human playtest | Vlad/Alex | Two DS4s and four DS4s if available; controller feel and performance |
| 5 Deliver | Codex | Reviewed MVP on main; Windows export instructions/build if requested |

Keep early loop tiny: moving, looking, one reliable attack and scoring on a graybox arena. Then improve look/audio. Don't spend usage on polishing non-interactive art. No bots, online play or extras before all gates pass.

## Git with two independent agents

Use Git for Windows / PowerShell. Main is the integration branch; do not run two agents against the same directory. Separate physical computers may simply use two clones. Same machine: worktrees preserve separate files and branch state while sharing Git history. Do not copy .godot/import caches between clones. Private access/collaboration permissions for other people must be arranged by repository owner; repo currently public for reading; any write permissions must be explicitly granted.

### Bootstrap (Codex first)

    git clone https://github.com/PadeanuVlad1501/KazanFPS.git
    cd KazanFPS
    git switch -c feat/bootstrap
    # Codex follows AGENTS.md Phase 0
    git add <only-owned-and-reviewed-files>
    git commit -m "feat: bootstrap Godot project and shared weapon contracts"
    git push -u origin feat/bootstrap

If the remote bootstrap branch already exists, use `git fetch origin` and `git switch --track origin/feat/bootstrap` (or switch to an existing local branch). Open a PR into main; Vlad reviews and merges. No one starts incompatible interfaces in parallel.

### Parallel work (only after the bootstrap PR merges)

In the main clone, with a clean worktree:

    git switch main
    git pull --ff-only origin main
    git worktree add ../KazanFPS-Codex -b feat/core-gameplay
    git worktree add ../KazanFPS-Gemini -b feat/arsenal

Open Codex in KazanFPS-Codex, Gemini in KazanFPS-Gemini. If Gemini runs on Alex's machine instead:

    git clone https://github.com/PadeanuVlad1501/KazanFPS.git
    cd KazanFPS
    git switch -c feat/arsenal origin/main

Use worktrees OR independent clone for a branch, not both in same repo. If branch was already created remotely, track it instead of creating duplicate. Push only your branch when ready, e.g.:

    git push -u origin feat/core-gameplay
    git push -u origin feat/arsenal

Open one PR per feature into main. In GitHub Desktop the same branch discipline applies; command-line worktree management is optional but safer for simultaneous sessions on one machine. Avoid force-pushes to shared refs and direct main edits. Review contracts and run tests before merging either PR. If core/arsenal merged in sequence, sync remaining branch from updated main without overwriting other work; resolve only owned conflicts, ask if shared.

### Integration

After both feature PRs merge:

    git switch main
    git pull --ff-only origin main
    git switch -c feat/integration-map

Codex wires catalog and Foundry; resolve shared bugs via review; test full matches; PR to main. Only human merges after review. Worktree cleanup: when done and clean, `git worktree remove ../KazanFPS-Codex` (similarly Gemini); never force remove uncommitted changes.

## Entry prompts

**Codex first prompt:** "Read AGENTS.md and all linked KazanFPS specs. Work only on feat/bootstrap (create/track it if necessary). Implement Phase 0, including real parseable contracts and mock/test runner. Record exact Godot version, run available tests, commit and report. Do not start building the complete game until the bootstrap PR is merged."

**Codex phase 2A prompt:** "On feat/core-gameplay from merged bootstrap, implement your Phase 1 scope from AGENTS.md and ARCHITECTURE.md. Do not create real arsenal implementations. Use contract mock weapons, run tests and open a reviewable PR. Leave integration/map until both PRs merge."

**Gemini phase 2B prompt:** "Read GEMINI.md, AGENTS.md and all linked KazanFPS specs. Confirm same merged bootstrap commit and Godot version. Work exclusively on feat/arsenal; implement all four weapons, original lightweight models, animations, effects and weapon tests using frozen interfaces. No core changes. Run tests, commit and open a PR."

## Definition of done

Every PR includes instructions, exact version, tested/untested cases, changed files, limitations and any requested contract changes. Use [TESTING.md](TESTING.md) to verify acceptance. Project owner chooses how much polish and when to stop; don't claim 60 FPS or physical controller support without measurement.
