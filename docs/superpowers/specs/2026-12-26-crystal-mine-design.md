# The first dungeon: the Adventurers' Guild and the Crystal Mine

Keval picked "First dungeon" (26 December 2026) from the list in `2026-12-26-anime-world-design.md`.

**Why:** the town looks like a fantasy anime now, but there is nothing to do in it that feels like one.
This is one full loop: take a quest, clear the mine, open chests, make a better sword, go again.

## What's in it

- **Guild** (Park Avenue, facing the park; a walk-in room). Maeve behind the counter gives quests and sells
  potions and scrolls. Bram at the forge makes swords. The lift at the back goes down to the mine.
- **Joining** gives you an iron sword and a health potion.
- **Quests, in order:** beat 5 slimes; bring 8 crystals; beat the Crystal Golem. After that, bounties that repeat.
- **Crystal Mine:** a landing, the slime gallery, a side cave with ore and a chest, the bat hall, a rest stop, the
  golem's hall. A room's monsters come out when you walk in. Everything is back the next time you go down.
- **Crystal Golem:** slams the ground, throws a fan of shards, calls slimes at half health. Leaving a crystal heart.
- **Items:** four swords (iron, steel, crystal, golemheart), health / speed / strength potions, coins, crystals,
  iron ore, slime gel, bat wings, golem hearts, a scroll home.
- **Knocked out in the mine:** you wake at the lift with everything you had; the golem is back to full health.

## Approaches

1. A third place in `Planets` (picked). Built when you go down, freed when you leave, like the island; the island is
   freed meanwhile. Costs nothing at home. The way back takes as long as a trip to the island.
2. A cave under the island. No loading, but it would sit in memory all the time you're on the island.
3. A separate scene with its own player. Clean, but powers, pets, items and saves would all need a second copy.

## How

- `Mine` extends `World`: rooms and tunnels as circles and capsules, one height function for the floor, a ceiling
  mesh, colours painted per face (light from crystals baked in), a few real lamps.
- `MineMonsters` extends `Monsters`: rooms, loot and the golem instead of the rift's waves. `main.foes` is whichever
  of the two is where you are; everything that looked for monsters asks that.
- `Quests` (state, saved), `GuildUI` (one window: Maeve or Bram), `GuildStaff`, `QuestHud`.
- `Swordplay`: the swings; works with no power picked. Powers work in the mine too.
- Models: `tools/town/mine.py`, drawn like the town.

## Not in this one

Bows, staffs, shields, armour, rings, keys, the other three dungeons.
