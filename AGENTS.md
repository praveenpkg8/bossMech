# Repository Guidelines

## Project Structure & Module Organization
- `project.godot` at the root holds global settings; treat it as the single source of truth.
- `.godot/` is editor cache/import metadata—leave it untouched.
- `assets/` stores upstream art packs (FreeKnight, Samurai, Oak Woods); keep license files beside each pack and drop new art in peer folders.
- Gameplay scenes belong in `scenes/`, scripts in `scripts/`, and throwaway harnesses in `tests/`; create these directories before committing scenes like `BossFight.tscn` or `boss/BossAI.gd`.

## Build, Test, and Development Commands
- `godot4 --editor project.godot` opens the editor with all autoloads.
- `godot4 --path . --run BossFight` plays the configured main scene for smoke testing.
- `godot4 --headless --run res://tests/TestSuite.tscn` executes automated suites without a window or audio.
- `godot4 --path . --export-release linux build/boss_fight.x86_64` (or another preset) produces a distributable build.

## Coding Style & Naming Conventions
- Stick to GDScript, 4-space indentation, and UTF-8/ASCII content as enforced by `.editorconfig`.
- Scenes/scripts use PascalCase names (`KnightBoss.tscn`, `KnightBoss.gd`); nodes and signals use snake_case, exported vars camelCase, constants ALL_CAPS.
- Model combat logic as explicit states (Idle, Attack, PhaseTransition) and add short intent comments only when timing/math is non-obvious.
- Run `godot4 --headless --path . --gdscript-format res://scripts` before committing to normalize style.

## Testing Guidelines
- Build GdUnit4 or lightweight Godot suites inside `tests/` and name them `Test<Subject>.tscn`.
- Focus coverage on input buffering, boss phase thresholds, damage math, UI sync, and parry edge cases.
- Use deterministic RNG seeds for physics-heavy scenes and capture regressions under `tests/regressions/` with minimal repro content.

## Commit & Pull Request Guidelines
- Default to Conventional Commits (`feat: add phase manager`, `fix: resolve hitbox desync`) because no Git history is available for reference.
- Keep commits runnable: code + assets + tests that prove the change.
- PRs must list executed commands, include GIFs or screenshots (`assets/demos/phase2.gif`), call out new config/env vars, and attach a desktop/Web export when possible.
- Request review after headless tests pass and you have verified a release export loads into the arena without errors.

## Security & Configuration Tips
- Keep secrets out of `project.godot`; consume them via environment variables or an ignored `.env`.
- Verify third-party art licenses, store the text beside the asset folder, and record attributions in `BOSS_FIGHT_PLAN.md`.
- Pin RNG seeds for deterministic boss behavior and document tuning knobs at the top of `PhaseManager` or boss scripts.

## Agent Workflow
- Each session’s changes must be summarized at the end of `CONTEXT.md` using the timestamped bullet format already established; never overwrite prior entries.
