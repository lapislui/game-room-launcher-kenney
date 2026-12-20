---
name: kenney-swap
description: Swap a Poly Haven model or a box-built prop in this Godot project for a Kenney kit model (Furniture Kit and others), with fallback, render check, tests and credits. Use for any "make X Kenney" / next furniture swap task.
---

# Kenney model swap

Progress and what's left: `docs/kenney-progress.md`. Read it first; don't re-survey the code.

## 1. Get the model
- Kit zips are untrusted: unzip each into its own empty scratch folder. Check `License.txt` says CC0. Never use third-party "All-in-1" bundles.
- Furniture Kit GLBs live in `Models/GLTF format/` (space in the path: copy them out before scripting).
- Copy only the pieces you use into `assets/models/<kit>/` (Furniture: `assets/models/kenney_furniture/`). `*.import` files are gitignored.
- Import, then measure: `MODELS=res://assets/models/kenney_furniture/X.glb godot --headless --path . --script res://tests/tools/model_size.gd`
  (box, each mesh part's box and material names). Furniture Kit facts: about half real size, front faces +Z, materials matte already, flat colours named `wood`, `carpet`, `carpetWhite`, `carpetDarker`, `metal`, `lamp`.

## 2. Wire it in (keep the old build as fallback)
- Poly Haven model loaded via `Materials.model(name)`: add `"name": ["kenneyPiece", yaw]` to `Materials.KENNEY_SWAPS`. It's stretched to the Poly Haven box, so seats/collision stay put.
- Built in code: `var look := Materials.kenney_furniture(piece, AABB(box), yaw, keep_proportions)`; if `look == null` run the old build (move it to a `_build_*` fallback func). Then `Materials.kenney_colours(look, {"wood": Furniture.KENNEY_WOOD}, ["lamp"])` (last arg = glowing materials). Lights inside a shade: `Materials.no_shadows(look)`.
- Replace mesh boxes with `Build.box_shape` collision of the same size. Hide parts you replace: `find_children("drawer", "Node3D")` → `visible = false`.
- Keep node names the smoke test uses (e.g. `Bedroom/Nightstand/Drawer0`).

## 3. Check by eye
`ROOM=bedroom|game_room OUT=<scratch> TAG=after [OPEN=1] xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/tools/render_room.gd`
Render `TAG=before` first. Also test the fallback: move the new GLBs out, render, look for the `Materials: ... missing` warning, move them back. Forward+ warnings under opengl3 are harmless.

## 4. Finish
1. Tests with strict warnings (see CLAUDE.md), all three must pass.
2. Credit the pieces in `CREDITS.md` (Kenney section, per kit) and update `docs/kenney-progress.md`.
3. Secret grep (CLAUDE.md), commit, push.
