# Powers phase 1 (effects) Implementation Plan

**Goal:** every power throws and builds real shapes, with textured fire, smoke, lightning and explosions.

**Architecture:** `PowerShapes` makes the meshes in code and caches them. `PowerFx` draws particles, beams, blasts and rings in a *style* (fire, ice, rock and so on) with sprites from Kenney's Particle Pack. `Powers` knows each form's style and hands it on.

**Spec:** `docs/superpowers/specs/2026-12-24-powers-overhaul-design.md`

## Global constraints

- Damage, reach, push and collision boxes don't change; `powers_test` and `forms_test` pass untouched.
- A missing sprite falls back to the old square sparks.
- Every effect frees itself. Meshes and materials are shared, not made per shot.

## Review focus

- A sprite file is missing: old squares, no error.
- Holding a repeat-fire button: nodes don't pile up.
- A thing thrown straight up or down: no `looking_at` error.
- The Black Hole and Black Lightning stay dark, not white.

## Tasks

- [x] 1. `tests/effects_test.gd`: shapes face outwards and fit their size; every style makes particles; the fallback works; every form's shots carry the right shape; nothing is left behind.
- [x] 2. `scripts/powers/power_shapes.gd`: rock, spear, shard, disc, missile, web, crystals, slabs, floe, plate.
- [x] 3. `scripts/powers/power_fx.gd` and `shaders/power_*.gdshader`: styles, beams, lightning, blasts, rings, magic circles, slashes.
- [x] 4. Use them in `PowerBolt`, `PowerBlock`, `PowerField`, `Powers`, `PowerForms`, `Monster`.
- [x] 5. Screenshots, tests, `CREDITS.md`, `CHANGELOG.md`, README, `docs/kenney-progress.md`.
