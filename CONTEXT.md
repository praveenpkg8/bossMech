# Session Context Log

> Instruction to future agents: append new entries to this file instead of rewriting. Each session log must be added at the end with a heading in the format `## YYYY-MM-DD HH:MM UTC` followed by concise bullet points of the changes you made. Do not delete or modify previous logs.

## 2025-11-08 02:50 UTC
- Added Repository Guidelines document and initial BossArenaBackground scene (parallax background, tilemap floor) and configured 320×180 project resolution.
- Fixed asset import/camera sizing issues; implemented PlayerHero scene with animations, controller script (movement, jump buffering, attacks), and instanced it in BossArenaBackground.
- Tuned physics defaults, smoothed player movement, added parallax controller script, ensured camera follows player, and introduced dust footstep particles with upward motion adjustments.

## 2025-11-15 11:14 UTC
- Fixed `scenes/BossKnight.tscn` animation dictionaries by adding missing commas so Godot can parse and load the boss scene.

## 2025-11-15 13:29 UTC
- Restored monitorable hitboxes in `PlayerHero` and `BossKnight` scenes so attacks register damage again.
- Added gravity handling (exported `gravity`/`terminal_velocity` and `_apply_gravity`) to `scripts/boss/boss_knight.gd`, letting the boss fall to the arena floor.

## 2025-11-15 13:47 UTC
- Adjusted boss attack offset logic by deriving the forward hitbox distance from body/attack shape widths (with optional extra spacing), keeping the swing hitbox aligned whether the boss faces left or right.

## 2025-11-15 14:25 UTC
- Added `sprite_facing_offset` handling in `boss_knight.gd` so the AnimatedSprite shifts left/right when flipping, keeping the visual body aligned with the collision shapes.

## 2025-11-15 14:42 UTC
- Replaced the single sprite offset with `sprite_left_offset`/`sprite_right_offset` exports (set to 0.5 and 2.0 in `BossKnight.tscn`) so each facing side can be tuned independently, eliminating the remaining gap between the sprite and hurtbox.

## 2025-11-15 14:43 UTC
- Temporarily set the player and boss attack hitboxes (`Hitbox` in `PlayerHero.tscn`, `AttackArea` in `BossKnight.tscn`) to `monitorable = false` to help debug collision behavior.

## 2025-11-15 15:31 UTC
- Reverted debugging changes made after 14:43 UTC: restored PlayerHero to `BossFight.tscn`, returned `boss_fight.gd` to its hero-managed state, removed the temporary boss manual-control/attack-disable code, reset hitbox monitorable flags, and trimmed the extra context entries.

## 2025-11-15 19:04 UTC
- Centered the PlayerHero camera by zeroing its local offset so the gameplay view no longer drifts downward.

## 2025-11-15 19:27 UTC
- Added CombatManager and CombatFeedback autoloads (registration APIs, hit/damage signals) to start centralizing combat flow.
- Updated PlayerHero and BossKnight scripts to register their hitboxes/hurtboxes with the manager and route hit resolution through it, preserving existing damage behaviour for now.

## 2025-11-15 19:50 UTC
- Linked attack hitboxes to actor states: player and boss only activate/resolve hits while in ATTACK state, and added debug state exports for future visualization.

## 2025-11-15 20:00 UTC
- Introduced FSM scaffolding for player and boss (windup/active/recovery/hurt states) and routed attack timing through state timers while keeping existing combat behavior.

## 2025-11-15 20:15 UTC
- Added `AttackData` resource and wired player/boss to use it (fallback to existing damage values), registering attack data with CombatManager metadata.
- Introduced attack buffering for the player and basic windup/active/recovery timing tied to attack data/state, keeping gameplay intact but ready for richer combos.

## 2025-11-15 20:34 UTC
- Added a re-usable `PhaseManager` helper and hooked BossKnight into it; boss phase thresholds and speed/damage multipliers now come from the manager, which emits phase change signals.

## 2025-11-15 20:39 UTC
- Added phase-aware attack timing to BossKnight (per-phase cooldowns and windups) and helper lookups to use them in the attack flow.

## 2025-11-15 20:41 UTC
- Added phase-specific attack pools to BossKnight with randomized selection each swing and wired the current attack data into per-phase timing/damage flow via the PhaseManager.

## 2025-11-16 06:56 UTC
- Added weighted phase-specific attack pools and telegraph signaling to BossKnight; per-phase cooldowns/windups now use the selected AttackData, and default AttackData assets are assigned to each phase in `BossKnight.tscn`.

## 2025-11-16 07:01 UTC
- Implemented basic combat feedback: CombatFeedback now plays camera shake based on AttackData feedback_id or damage, and CombatManager passes AttackData into hit resolution for effect hooks.

## 2025-11-16 08:44 UTC
- Hooked CombatFeedback to play shake + flash and now also SFX; player/boss hits carry AttackData so feedback selects light/medium/heavy/hurt sounds. Added phase attack pools to the boss scene as default AttackData assets (phase 1–3 slash).

## 2025-11-16 08:49 UTC
- Added auto-loading of default hit/parry/hurt SFX in CombatFeedback so sounds play without manual wiring if the files exist under `assets/audio/`.

## 2025-11-16 08:58 UTC
- Hardened CombatFeedback for headless runs: visual shake/flash now gated by a toggle/headless check, preventing X11 errors; defaults still load local SFX automatically.

## 2025-11-16 09:11 UTC
- Added player combat upgrades: combo attack chain with three AttackData assets, buffered chaining with reset timer, parry/dodge inputs (cooldowns and invulnerability), and stun/knockback effects via AttackData. Wired combo assets into PlayerHero scene.

## 2025-11-16 09:17 UTC
- Phase 6 start: hardened determinism hooks (fixed-seed RNG in CombatManager) and added a lightweight `tests/TestCombat.tscn`/`.gd` for damage/knockback validation. Boss attack weighting now uses the shared RNG when available.

## 2025-11-16 09:20 UTC
- Bound default parry/dodge inputs, made parry and dodge truly cancel incoming damage, and wired parry feedback to play the parry SFX when present.

## 2025-11-16 09:27 UTC
- Feedback polish (audio/telegraph): CombatFeedback now resolves its bus (defaults to Master, with SFX fallback) and keeps shake/flash optional. Added a boss telegraph label/timer in BossFight, wired to the boss telegraph signal so attacks show an onscreen cue.
