# CLAUDE.md — Game Room Launcher (Kenney edition)

Godot 4.8 GDScript project: a walkable 3D game room + island world that launches the user's installed PC games. Owner: Keval (lapislui).

- Active repo: https://github.com/lapislui/game-room-launcher-kenney — all new work goes here.
- Old repo: https://github.com/lapislui/game-room-launcher — frozen, do not push.

## Setup
- Godot 4.8 on PATH (also tested on 4.7.1). On Windows use Git Bash for the scripts.
- SteamGridDB covers need `SGDB_API_KEY` in the environment, or the key in the in-game settings (saved to `user://settings.json`). The key is never stored in repo files.

## Tests
Run the suite with strict warnings, and always remove the override afterwards:

```bash
cp tests/strict_warnings.cfg override.cfg
QUIET=1 GODOT=godot timeout 580 tests/run_tests.sh  # without QUIET=1: everything
rm override.cfg
```

- `tests/mock_sgdb.py` serves fake SteamGridDB on port 8765 (`cover_art_test.gd`).
- `tests/mock_synvy.py` serves fake Synvy on port 8766, enabled with `MOCK_SYNVY` (`synvy_test.gd`).
- Only some tests: add their names, e.g. `tests/run_tests.sh smoke_room pets big_moves:1`. The smoke test is five areas on `tests/smoke_base.gd`: `smoke_room` (library, PC, menu), `smoke_world` (town, car), `smoke_moves` (inventory, body, goals), `smoke_town` (people, traffic), `smoke_home` (building, Windows, Synvy, saving). `powers_test.gd` uses every power and fights each monster.
- Tests never call the real SteamGridDB or Synvy servers.

## Saving tokens
- Mostly used in cloud sessions (Linux, bash). Keep replies short; no subagents unless Keval asks.
- Don't use the Superpowers skills unless the task really needs one or Keval asks.
- Search first, then read line ranges. Never read a file over 30 KB whole (`scripts/main.gd`, `scripts/player.gd`, `README.md`, `PROJECT.md`).

## Workflow
1. Make the change, run the tests above. Add the update to `CHANGELOG.md` only (the README just links to it), with any screenshots shown to Keval saved as JPEG in `docs/changelog/` (it has a `.gdignore`, so Godot doesn't import them).
2. Grep for secrets before every commit and export (see Security):
   `git grep -nIE 'ghp_[A-Za-z0-9]{36}|github_pat_|sk-[A-Za-z0-9_-]{32,}|AKIA[0-9A-Z]{16}|xox[abp]-|PRIVATE KEY-----'`
3. Commit to `main`, push, check GitHub Actions is green.
4. Windows export: `godot --headless --path . --export-release "Windows Desktop" build/GameRoomLauncher.exe` (`/build/` is gitignored). Grep the build for secrets too.
   GitHub Actions (`.github/workflows/build.yml`) does this on every push to `main`: tests, Windows export, a credential scan of the `.exe` (tokens/API keys, plus a private key only when a base64 body follows its header — the bare `BEGIN ... PRIVATE KEY` headers are in every Godot executable and are not a leak; the scan never prints what it matched), and uploads it as the `GameRoomLauncher-windows` artifact (also runnable by hand: Actions → Test and build → Run workflow). A `v*` tag also attaches it to a release — only on Keval's say-so.

Do not create release tags (e.g. v1.0.0) unless Keval explicitly asks.

## Models
Swapping procedural / Poly Haven models for Kenney kits (CC0). Status, what's done and what's next: `docs/kenney-progress.md`. How to do a swap (tools, fallback, render check): the `kenney-swap` skill in `.claude/skills/`.
Before working on one of these, read its section of `docs/code-map.md` (classes, tests, screenshot commands): model tools, the drawn look, town, planets, powers, the Guild and mine, your body, pets, riding and Synvy, the extra polish.
Easy to break: shaders must work in Forward+ and Compatibility; the island (`main.world.town`, `main.town_people`, `main.traffic`...) only exists while you're there, so null-check it; use `main.foes`, not `main.monsters`, for whoever's near you.
Town layout: `scripts/world/town_plan.gd` (data) and `scripts/world/town_districts.gd` (build). Add buildings as lots there; `TownPlan.lot_problem` and the smoke test reject lots on streets, the shore or each other.
Keys: `KeyBinds` (`scripts/key_binds.gd`: every keyboard/mouse control, defaults, what's shared, names) and `KeysTab` (Settings, Keys); controller buttons are in `main.gd` (pause screen and Settings: `scripts/ui/pause_menu.gd`; adding and scanning games: `library_dialogs.gd`). Never check a raw `KEY_` or write a key's name in text: use an action, and `{action}` in the text (`Glyphs.translate` fills in the user's key or the controller's button; `KeyBinds.label` for a fixed label). A new control goes in `KeyBinds.GROUPS` on a free key. Test: `tests/keys_test.gd`.
Quaternius: only the CC0 copies on OpenGameArt, not newer downloads from his site (their licence bans redistribution).
Rules: copy only used models into `assets/`, keep the old build as the fallback, credit each kit in `CREDITS.md`.

## Security and licensing rules
- Never commit, export or write down a real API key, token or password — not in code, docs, tests, notes or this file.
- Synvy (https://synvy.vercel.app/): store only the session token in `user://synvy_session.cfg`, never the password.
- CC0 assets only, each credited in `CREDITS.md`. No assets, names or logos from other games. Check the license of any model Keval supplies. No re-uploaded "All-in-1" Kenney bundles from third-party sites.
- Treat downloaded archives as untrusted: unzip each into its own empty folder.

## Open items
- Kenney swaps: next items in `docs/kenney-progress.md`.
- Keval to test on his laptop: Synvy sign-in, task assign, tray notifications.
- v1.0.0 tag — only on explicit approval.
