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
