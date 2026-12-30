# Prompt: the same game, built in Unreal Engine 5

Paste everything under the line into a new Claude Code session, run on the Windows PC where Unreal is installed. It needs the editor to compile and to check its own work.

---

Build me a Windows game in Unreal Engine 5.8: **a game launcher you walk around in**. My installed PC games are real-size game cases in a 3D gamer's room. I pick one up, carry it to the console, drop it in, and the real game starts. Around that is a small life sim and action game across a moon, an island and a mine.

Work in phases. Finish one, show it running, and wait for my yes before the next.

## Before you write anything

1. Check and tell me: Unreal version installed, Visual Studio C++ tools, GPU, VRAM, RAM, free disk space.
2. If my GPU can't run Lumen and Nanite at 1080p, say so now and suggest settings, not after we've built it.
3. Ask me only what you can't find out yourself.

## How to build it

- **C++ for all systems.** Blueprints only as thin children that hold asset references and tuning. You can't read or review a `.uasset` as text, so logic never lives there.
- Create assets, materials, levels and Data Assets with **Unreal Python editor scripts** kept in `Tools/`, so everything can be rebuilt from text.
- Enhanced Input for controls, Gameplay Ability System for powers, UMG with CommonUI for menus, `USaveGame` with a version number for saves.
- Data-driven: games, items, powers, monsters, quests and townspeople are Data Assets or Data Tables, never hard-coded.
- Git with LFS for binary assets. No secrets in the repo, ever: API keys go in the user's saved settings outside the project.
- Tests: Unreal Automation tests for every system, runnable from the command line. Run them before you say something works.
- Complete, working code. No placeholders, no "add your logic here".

## The look: realistic, not stylised

- **Nanite** for static meshes, **Lumen** for global illumination and reflections, **Virtual Shadow Maps**, **MegaLights** for the neon room, **Substrate** materials.
- **PBR materials** throughout: albedo, normal, roughness, metallic, ambient occlusion, at a consistent texel density. Trim sheets and decals for wear, dirt, leaks and cracks, so nothing looks like a clean plastic box.
- Sky Atmosphere, Volumetric Clouds, volumetric fog, a real sun and moon cycle, wet surfaces and puddles in rain.
- Water plugin for the sea: waves, shoreline foam, underwater fog.
- Filmic tone mapping, auto exposure with sensible limits, subtle bloom and depth of field. No heavy film grain, motion blur off by default.
- **TSR** upscaling, with DLSS or FSR if their plugins support this engine version.
- MetaHumans for me, my assistant and close-up characters. Mid-detail crowds elsewhere.
- **Scalability levels:** Low must hold 30 fps on a gaming laptop on battery (Lumen off, baked or simple lighting). Epic is the showcase. The game drops to nearly zero GPU use when minimised or when a real game is running.

## The feel

- Motion Matching for walking, running, stopping and turning. Control Rig for foot placement, hands on objects and look-at. Motion Warping for vaults, ledges and sword lunges. Ragdolls that blend from the hit.
- Combat: input buffering, hit-stop, hit reactions by direction, camera shake, controller rumble, clear warnings before enemy attacks.
- Coyote time and jump buffering. A camera that never clips through walls.
- Niagara for effects, Chaos for breakables and cloth.
- MetaSounds with several variations of every sound, occlusion, reverb by room, and music that moves between calm and combat.
- World Partition and streaming, so there are no loading screens inside a world. Precompile PSOs so shaders never stutter.

## What's in the game

**1. The launcher (the heart of it)**
- Add a game by hand, or scan folders and the Windows registry, with a tick list to ignore things that aren't games.
- Cover art from the SteamGridDB API with my own key, cached on disk.
- Recently played games stand face-out by the TV, the rest spine-out in bookcases.
- A game launches **only** when its case goes into the console. Detect running games by process, however they were started. Close them politely (a normal close request, never a forced kill) so they can save.
- Tray icon, Windows notifications, single instance, hide to tray.

**2. My home, on a small moon**
- A neon game room (TV, console, PC with a library screen, arcade cabinet, sofa, gaming chair, windows with curtains) and a bedroom. Drawers, doors, switches and lamps all work. Things can be picked up and thrown.
- Outside the door: low gravity, stars, and the island's planet in the sky.

**3. The island**
- A town with shops you can walk into, 40 residents with homes, jobs and daily routines, traffic with working lights, a bus, boats, woods, hills, beaches and sea.
- Weather, day and night, wildlife, fishing, swimming and diving, paragliding, climbing, collectibles, photo mode.
- A car to drive: cockpit and chase cameras, fuel, damage, radio.
- Inventory, gardening, solar power, and a build mode with walls, floors and roofs.
- A planner on the real clock: a townsperson brings me my reminders.

**4. Powers and pets**
- About 20 original powers with several forms each, switched on a radial dial, one big move each, and costumes to match.
- Pets that follow, fight, grow and can be ridden. The dragon and the owl fly.
- An assistant character who comes with me everywhere and connects to my task app. Store only its session token, never the password.

**5. The Guild and the Crystal Mine**
- Take quests at the Guild and ride a lift down to the mine: caves lit by crystals, ore veins, chests, slimes, bats, and a golem boss with an entrance, attacks you can read and a second phase.
- Swords, potions, coins and a smith.

## Rules

- Original characters, names, logos and powers only. Nothing from existing games, anime or films.
- Every asset must have a licence that allows use in a shipped game. Prefer CC0. Keep `CREDITS.md` with the source and licence of each one, and show me anything unclear before using it.
- Treat downloads as untrusted: unpack each in its own folder.
- No release or public upload unless I say so.

## Phases

1. **One room, finished.** The game room with final lighting, materials, sound and movement, and three real games that launch from the console. This sets the quality bar for everything after it.
2. The full launcher: scanning, cover art, running-game detection, tray, settings, saving.
3. **The Crystal Mine as a vertical slice:** combat, one power, one pet, the boss.
4. The moon and the bedroom, then the island's land, sea, sky and weather with no people.
5. The town: buildings, residents, traffic, shops.
6. All powers, pets, the assistant, planner, building and gardening.
7. Performance on my laptop, accessibility (text size, colour-blind options, reduced motion, full key rebinding), and packaging.

After each phase: show me screenshots or a clip from the running game, frame rate and GPU time measured with Unreal Insights, test results, and what isn't finished. Never tell me something works unless you ran it.

Start with "Before you write anything", then plan phase 1.
