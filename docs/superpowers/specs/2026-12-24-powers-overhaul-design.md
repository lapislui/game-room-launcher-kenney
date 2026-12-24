# Powers overhaul: new moves and models

**Why:** the powers should look and feel as good as the new modelled body. Today every form has two moves, almost all share one arm wave, and what they throw is balls, cubes and see-through spheres. The fox and the monsters are stacked boxes.

**Approved by Keval on 24 December 2026**, in four phases with screenshots after each.

1. **Effects.** Real shapes for what is thrown and built (rocks, ice spears, lava discs, missiles, shields). Textured fire, smoke, lightning and explosions.
2. **Body moves.** About eight new casting animations (two-hand push, ground slam, overhead summon, spear throw, chant and so on), matched to each power.
3. **New moves.** One big third move for each of the 18 powers, on its own button with a cooldown. Examples: a fire dragon that chases monsters, a stone giant, a web that wraps a group, a monster rewound to its weakest moment.
4. **Creatures.** Animated models for the foxes and all five monsters; the shadow army copies the monsters.

**Limits:** existing moves, damage and controls stay as they are. CC0 assets or our own Blender models, credited in `CREDITS.md`. Today's looks stay as the fallback when a file is missing. No characters, names or logos from shows, comics or other games.

**Would make it a failure:** worse frame rate on a laptop, effects that hide the target, or a move that behaves differently because its look changed.

## Approaches

- **Effects first, then body, moves, creatures (picked):** effects show on every click, and phase 3's moves reuse the shapes from phase 1 and the animations from phase 2.
- **Creatures first:** fixes the blockiest models soonest, but only shows in the woods.
- **One power at a time, everything at once:** each power is finished sooner, but the game looks mixed for a long time and shared parts get rebuilt.

## Builder's calls

- Shapes are made in code where that is enough, so nothing has to be downloaded; textures come from a CC0 particle pack.
- The third move's button is chosen in phase 3 from what is free on keyboard and controller.
