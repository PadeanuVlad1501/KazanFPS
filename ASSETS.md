# Assets and art direction

## Look

Original industrial retro 3D, inspired by broad late-1990s arena FPS aesthetics: chunky silhouettes, muted steel/rust/charcoal, emissive orange or teal accents, pixelated surfaces, strong contrast and readability. No need for exact period emulation, grain overlays, complex materials or expensive shaders.

- Foundry: original arrangement of platforms, ramps, passages, open lanes and central machinery. Build from BoxMesh, CSG for prototypes, then static meshes/colliders if profiling warrants; simple grate/metal textures. No recreation of a commercial game map.
- Humans: distinct blocky helmet/body/limbs, simple motion or idle pose; color-coded and readable against background. No specific recognizable game characters.
- Reaper: custom sweeping curved blade/pole, distinct poison-green accents. Prioritize strike anticipation and short follow-through.
- Last Stand: original thick-barreled sci-fi hand cannon, angular frame and five-cylinder design; retain the imposing futuristic feel requested by the designer without copying a commercial weapon's recognizable exact model, texture, animation, names or logos.
- Moonblade: original broad blade, luminous material stripes, charge colors plus projectile cue; not a copied famous weapon model.
- Chimera: original compact rifle with stylized scope and two-mode UI. No exact licensed models.

Models may use Godot primitives, authored lightweight meshes, or licensed third-party packs; Blender is not required. Begin with graybox assets and improve only after gameplay works.

## Budget and audio

Art budgets are initial targets, not verified benchmarks: player model ~500–1500 triangles, weapon ~200–1000 triangles, tile textures 32–128 px, limited shared material variations, low-cost particles and short trails. Ambient/muzzle light should avoid expensive real-time shadows; prefer unlit/emissive effects, fake directional lighting and static lights.

Use original arcade SFX (punchy shots, reload, swish, charge stages, poison/hit and scoreboard cues); no need for background music in MVP. Prefer short original generated/synthesized or appropriately licensed samples, WAV/OGG at sensible sample rates. Avoid extracting audio, models, textures or maps from shipped games. Keep master/SFX volume control; avoid stacking four identical HUD sounds excessively. Pan shared world effects consistently or mix centrally with attenuation; personal feedback should not be replayed by every camera.

## Third-party asset policy

Make `assets/THIRD_PARTY.md` before importing any non-original asset. For each file/pack record name, author, source URL, exact license and any attribution/redistribution requirements. CC0 or self-created preferred; CC BY with complete credits acceptable; unclear, non-commercial, no-redistribution or proprietary/ripped assets are not acceptable by default. Check actual asset license, not a secondary listing. Do not commit raw downloaded archives, unnecessary full packs or files the license forbids redistributing. This repository is public; do not upload private material, game rips or personal information. No project-wide license has been approved.
