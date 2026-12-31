# Changelog

Every update to the Game Room Launcher, newest first. Screenshots are renders from the project, kept in [docs/changelog/](docs/changelog/). The player's guide is [README.md](README.md); the project overview is [PROJECT.md](PROJECT.md).

## Friends beam up to the moon with your reminders — December 2026

![Asha with a reminder, in the game room and in the yard](docs/changelog/moon_friends.jpg)

When you're on the moon and something on your planner is coming up, a friend from the island beams up beside you to tell you: 10 minutes before, and again when it's due.

- It's the friend you picked for that item, or whoever is free. Two reminders at once bring two friends.
- They also go through what else is on your planner today, including to-dos without a time and Synvy tasks with a due time.
- Walk off and they appear next to you again. If an alarm is ringing they stay until you dismiss it (E) or snooze it (Z).
- They never land in furniture or behind a wall, and they wait while you're in a menu, asleep or playing a PC game.

## Better models on High, far trees, and looking after you — December 2026

![High: the woods, and the game room](docs/changelog/better_models.jpg)

- **Real trees on High:** six new trees with bark, branches and thousands of leaves that stir in the wind and let the light through, all made for this game (`tools/nature/trees.py`). Bushes to match; ferns and rocks are photo-scanned ones.
- **Photo-scanned furniture on High:** sofa, coffee table, desk, tables, plants, benches, radio, fan, boxes and barrels (Poly Haven, CC0). The bed and drawers get real wood grain and woven cloth.
- **The woods reach the horizon** in every graphics mode: far trees are flat pictures that turn to face you, instead of fading away.
- **Aim assist on a controller:** powers bend towards a target you just missed (within 5 degrees, never through walls), and looking slows a little as you pass over one. Settings, General. Mouse aiming is untouched.
- **Saves are never lost:** a save from an older version is brought up to date as it loads. One that's too new or broken is kept as a copy, not written over.
- **Problem reports:** if the game stops without closing properly, it writes a report with your PC's details and the end of the log, and tells you next time. Settings, Save a problem report, makes one any time. Nothing is sent; your name, keys and tokens are taken out.

## A realistic look on High — December 2026

![Balanced on the left, High on the right](docs/changelog/realistic_high.jpg)

**Settings, Graphics, High** now looks lifelike instead of drawn. Battery saver and Balanced stay drawn, and you can switch while you play.

- **Real surfaces:** photographed brick, wood, asphalt, grass, sand and rock (Poly Haven, CC0) with their relief and shine. Plain colours get fine grain and wear.
- **Real light:** it bounces, corners and feet have soft shadows, floors reflect, and the sun's shadows soften with distance. Film colours, no ink lines.
- **A lifelike sky and sea,** and skin, cloth, hair and metal on the characters.
- It needs a strong graphics card. The models are the same simple shapes, so it's still not a match for a big Unreal game up close.

## Extra polish (experimental) — December 2026

![Off on the left, on on the right: feet, a golem burning away, marks on the ground, puddles](docs/changelog/polish_off_on.jpg)

Finishing touches, all behind one switch: Settings, General, **Extra polish (experimental)**. Turn it off and on to compare.

- **Hits land.** The blade, your body and the monster stop for a moment, a swing that would just miss carries you a step closer, and what you beat burns away.
- **Marks on the ground:** slime splats, scorch marks and cracks, which fade. (They need the normal renderer, not the Compatibility one.)
- **Feet and hands that reach:** your feet stand on steps and slopes, both hands take the hilt overhead, and Synvy's hands hold her tablet.
- **Light bounces round your rooms** instead of one flat tint.
- **Music that follows the fight:** the mine has its own piece, and the battle music comes in over it and leaves again (Juhani Junkala, CC0).
- **Puddles** spread on the streets in the rain and dry afterwards. The sun flares when you look at it.
- **Kinder jumps:** one just after an edge, or just before landing, still counts.
- The picture blurs behind menus, and its colours split when you're hurt. Cars change pitch as they pass.
- Buildings hide what's behind them, so there's about 20% less to draw in town.

## Riding, and Synvy with you — December 2026

![Riding the dragon with Synvy](docs/changelog/ride-dragon.jpg)

- **Ride your pets.** Outdoors, look at yours and press E. You steer it; the dragon and the owl fly, the others jump, and left click is its attack. The small ones grow to carry you.
- **Synvy comes everywhere:** at your side, flying when you fly, behind you on your pet, next to you in the car, down in the mine. Press . for her menu, or . twice to have her on your back. She still waits on her bench if you ask her to.
- **No more gates.** L takes you to the island and home again from anywhere, and so does Teleport's Worlds form (it was World Gate).
- **Your moon is in the island's sky,** day and night, slowly turning, with the light of your house on it. The planet turns too, and you can see it from the gaming chair.
- Both new keys can be changed in Settings, Keys.

![Piggyback, the wolf, the moon over the island and the planet from the gaming chair](docs/changelog/synvy-and-skies.jpg)

## The rest of the town — December 2026

![The quay with its crane and lighthouse, and the ferry](docs/changelog/rest-of-town.jpg)

- **Everyone in town is dressed for it:** the other 34 people have robes, capes, mantles and jerkins to suit their jobs.
- **Every working vehicle is a motor carriage:** the lorry, delivery vans, police, ambulance, fire engine, bin lorry and the bus.
- **The harbour:** a galleon for a ferry, sailing and fishing boats, a timber crane, a stone lighthouse and plank crates.
- **The working side of town:** the fire and police stations, warehouse, factory, depot, windmill and water tower, the fuel station, crossing lights, bus shelters and bins.
- **The island's wild trees, rocks and bushes** are drawn to match.
- **Fixed:** you can see into the shops you can walk into again (a board sat behind the glass), and the carriages' bonnets are no longer hollow.

![Townspeople, the working carriages and the bus](docs/changelog/town-people-carriages.jpg)

## The first dungeon — December 2026

![The Golem's Hall, the Bat Hall, the way in and the Ore Cave](docs/changelog/crystal-mine.jpg)

- **The Crystal Mine:** five rooms under the town, with crystals in the walls, rails and lanterns. Crystal slimes, cave bats, and a golem asleep at the bottom. It wakes when you come near, slams the floor, throws crystals and calls its slimes at half health. Beat it and its chest opens.
- **The Adventurers' Guild** on Park Avenue, opposite the park (marked on the map). Maeve gives you quests and sells potions; Bram makes swords; the lift at the back goes down to the mine. Joining gets you an iron sword and a potion.

![The Guild: outside, the counter, the forge, and talking to Maeve](docs/changelog/guild.jpg)

- **Swords:** iron, steel, crystal and golemheart, each made from the last one plus coins and what you find. Left click swings, three blows in a row, the third harder. They work on the forest's monsters too.
- **Three quests, then bounties** that keep coming. Your quest shows at the top left, with what you pick up.
- **Chests, ore and crystal veins** (E, or hit them), coins, and things monsters drop. They fly to you.
- **Potions** for health, speed and strength, and a scroll that takes you home from anywhere.
- Your powers and pets work down there. Knocked out, you're carried back to the lift, and the golem's whole again. With monsters off in Settings the mine is empty and its chests are open.
- The mine is built when you go down and freed when you leave, so your moon is as light as before.

![The Crystal Golem](docs/changelog/crystal-golem.jpg)

## Choose your own keys — December 2026

![The Keys tab in Settings, and the hints in the room with changed keys](docs/changelog/keys.jpg)

- **Every keyboard and mouse control can be changed** in Settings, Keys: click a key, press the one you want. Each control has a spare second key, and mouse buttons work too (4 and 5 as well).
- **The hints follow:** the bar at the bottom, prompts, the car, powers, the phone, item descriptions and the Controls page all name the keys you chose.
- A key that's taken swaps with the one you're changing, and it says so. Esc always opens the menu, so you can't lock yourself out. "Put every key back" undoes it all.
- Controllers keep their buttons. The hints no longer run under the hotbar in a small window.

## A fantasy town, first street — December 2026

![You, Synvy and people from town outside the Game Shop, with your motor carriage](docs/changelog/fantasy-street.jpg)

- **The town is a fantasy town now, to go with your capes:** timber and stone houses, steep tiled roofs, corner turrets, hanging signs, banners, ivy, cobbled streets and stone pavements. The two skyscrapers are a clock tower and a wizard's tower with a crystal.

![Main Street, the tower, the houses and the night](docs/changelog/fantasy-town.jpg)

- **Deeper colours and warmer light:** navy, brick red, cream and gold; the grass, sky and stalls are no longer neon.
- **Lanterns** on iron posts, and strings of lights and pennants over Main Street.
- **Cars are motor carriages:** spoked wheels, brass, crystal lamps. Yours is black and red with gold. They drive as before.
- **Six people in layered clothes like yours:** Tom, Lina, Officer Kim, Meera, Zara and Yuki have capes, coats with gold edges, folded boots and fuller hair. Everyone stands more loosely.
- Still to do: the other 34 people, the truck, delivery van, police and other working vehicles, the fuel station, traffic lights, the industrial zone and harbour, wild trees.

## A drawn town, part 1 — December 2026

![You, Synvy and people from town outside the Game Shop, with your car](docs/changelog/anime-street.jpg)

- **The whole game is drawn like you and Synvy:** flat colours, hard shadows and ink lines round everything, painted grass and roads, a blue sky with drawn clouds and purple nights. Turn the ink lines off in Settings (Ink lines round everything).

![Main Street, the suburbs, the park and the night](docs/changelog/anime-town.jpg)

- **Shops, flats and houses are new:** striped awnings, lanterns, balconies with washing, tiled roofs, vending machines, cherry trees.

![All 40 people from town](docs/changelog/anime-people.jpg)

- **All 40 people in town have their own face, hair and clothes for their job.**
- **Ten new cars,** small and rounded. Yours is black and red with gold lines.
- **It's lighter:** 178 MB of graphics memory in the game room instead of 576, and 250 MB in town instead of 696.
- Reflections, bounce light and corner shading are gone from High graphics, as drawn things don't shine.
- Still in the old shapes: the bus, ambulance, fire engine, bin lorry and boats, the industrial zone, street lamps and benches, forest trees, furniture, menus and monsters.

## Your look, Synvy's look, two new heroes and pets — December 2026

![You and Synvy, drawn like the pictures, on the moon](docs/changelog/looks.jpg)

- **You look like your picture now:** messy black hair, round glasses, black and red headphones, a dark cape and cloak with gold edges, a slate tunic and brown bracers. Turn the glasses or headphones off in Settings.
- **So does Synvy:** long blonde hair, the red outfit with gold lines and the long gloves. She sits on her bench reading her tablet and waves when you come by.
- Cloaks and hair swing, eyes blink, and everything has a drawn look with ink lines.

![The five hero costumes](docs/changelog/costumes.jpg)

- **Hero powers come with a costume:** Web Slinger, Flight Suit, Super Speed and the two new heroes each have one. It goes on when you pick the power. Turn it off in Settings.

![The Light Ring's hammer and cage, the Sorcerer's bindings and eight circles](docs/changelog/heroes.jpg)

- **Light Ring:** builds things out of green light. A giant fist, a hammer, a cage, cannons, swords that find monsters by themselves, and a whole train on T. You can fly with it.
- **Sorcerer:** spinning gold circles to throw or hide behind, portals to punch or step through, a whip and bands of light, and eight circles that burn inwards on T. The cloak lifts you.
- That makes 20 powers and 58 forms.

![The red dragon, fox, wolf, owl and baby golem](docs/changelog/pets.jpg)

- **Pets.** Press , (or E on the powers dial) and pick one: a red dragon as big as a horse, a fox, a wolf, an owl or a baby golem.
- They follow you, make room when you walk into them, and come along to either planet. The dragon and owl fly with you when you fly or drive.
- **They fight for you.** The dragon breathes fire, the wolf bites and howls, the fox nips, the owl swoops and the golem slams the ground.
- Look at your pet and press E to stroke it. Stop for a while and it sits, then falls asleep. It stays asleep and costs nothing while you play a PC game.
- The dragon shrinks to fit indoors.

## Two planets — December 2026

![The house on the moon, the gate, the island in the sky and the way through](docs/changelog/planets.jpg)

- **Your house is on a small moon now.** The launcher starts there, under a glass dome and the stars, with Synvy on her bench and the island's planet in the sky.
- **Walk into the gate in the yard to go to the island.** The island house's front door, or its gate, brings you home. Teleport has a new form, World Gate, that opens one anywhere: 52 forms now.
- **The island is only there while you are.** It's built while you're in the tunnel and freed when you leave. In the game room that's 2,264 objects instead of 6,276, 197,000 triangles drawn instead of 489,000, less than half the physics work, and about 20% less memory and 14% less graphics memory.
- **Starting a game brings you home first,** so the island never runs behind it.
- Your car, garden, buildings and dropped things stay on their own planet, and gardens and batteries carry on while you're away. Old saves are sorted out by themselves. You always start in your room.
- Reminders still reach you: someone from town on the island, Synvy on the moon. Nobody knocks on the door any more.
- Knocked out by a monster, you come round by the island house's front door.

## Powers on a dial — December 2026

![The powers dial with Blue Fire pointed at, and the dial of Earth's forms](docs/changelog/power-dial.jpg)

- **O opens a dial instead of a list.** All 18 powers go round the outside, each with its own drawing. The forms of the one you point at are on the ring inside, so one click picks both. Or hold O, point and let go.
- **Hold R for a dial of your power's forms.** Point and let go. A quick tap of R is still the next form.
- **On a controller,** the left stick points at a power, the right stick at a form, and A picks. Hold D-pad right for the forms.
- Arrow keys and Enter work too, and the mouse wheel turns through the forms. Q puts powers away and Tab turns monsters on or off.

## A big move for every power — December 2026

![The Fire Dragon, Stone Giant, Great Wave, Little Moon, Sanctuary, Maw, Thunder Rings, Orbital Beam and Payback](docs/changelog/power-big-moves.jpg)

- **Press T (D-pad down on a controller) for your power's big move.** There are 18, one per power, and each takes 20 to 50 seconds to come back. The corner of the screen counts down, and a chime tells you it's ready.
- **Some fight for you:** a fire dragon that hunts monsters, a stone giant that climbs out of the ground, a fox the size of a shed, eight shadows with a king among them.
- **Some move the monsters:** a wave that carries them off, a web that reels them into one bundle, a gate that drops them out of the sky, a little moon the ground wraps round them.
- **Some keep you safe:** Sanctuary heals you and throws monsters out, Eye of the Storm blows their shots away, and Payback blocks everything for 6 seconds, then gives it all back.
- Time winds monsters back to a quarter of their health (the Rift King only loses a quarter). The rest are in [docs/powers.md](docs/powers.md) and the powers window (O).
- They only work outdoors. If there's nothing to use one on, you don't lose the wait. LMB, RMB and R are the same as before. Third of four steps: new models for the foxes and monsters are next.

## Your body casts every power its own way — December 2026

![A fire punch, a flame jet, the chant, a ground slam, calling the storm, an air push, a sweeping cut and healing](docs/changelog/power-moves.jpg)

- **19 new moves instead of one hand wave.** Punches for fire, a two-hand push for air, both fists into the ground for the heavy suit, arms to the sky for storms, a spear throw for ice and rock, a real chant for the Grand Explosion. All 51 forms have theirs.
- One-handed moves swap hands each time. Jets and beams keep your hands up as long as you hold the button, and you hang by one arm when you swing.
- Standing still, the whole body does it. While you walk or jog, only the upper body does, and your legs keep going. Your arms follow where you aim.
- **Fixed:** big blasts no longer cover the screen when they go off right in front of your eyes.
- See them in third person (V). In first person only your shadow does the moves. Damage, reach, timing and controls are the same. Second of four steps: a big third move for every power is next.

## Powers that look like what they are — December 2026

![Dragon's breath, a sandstorm, a lava pool, a lightning strike, a black hole, a hanging shield, a golem frozen in ice, a flame jet and the chest beam](docs/changelog/power-effects.jpg)

- **Every power has new effects.** Fire burns in flames and smoke instead of little squares. Lightning forks. Beams have a white-hot middle. Explosions roll out instead of being a pink ball.
- **What you throw is a real thing now:** jagged rocks, ice spears, metal blades, a spinning lava disc, finned missiles, a web. Stone walls are broken slabs, frozen monsters are stuck in ice crystals, shields are honeycomb, lava flows, whirlwinds spin, and the big spells draw a magic circle first.
- **Fixed:** the sparks where a shot lands were appearing in the middle of the map. They're where you hit now.
- Damage, reach and controls are the same. First of four steps: new body moves, a big third move for every power, and new models for the foxes and monsters come next.

## A real character — December 2026

![Your body before and after: face, standing, from behind, jogging, sprinting, crouching, crawling and flying](docs/changelog/hero.jpg)

- **Your body is a modelled person now, not boxes:** a face, hair, a jacket, jeans and shoes, with textures. Press V to see him.
- **He moves like one too.** 26 animations on a real skeleton, blending into each other: idle, walk, jog, sprint, crouch, crawl, slide, jump, landing, swim, ladder, vault, glide, sit, throwing and casting. Flying has its own pose, not the swimming one.
- His feet keep up with the ground, he turns towards where he's going, walks backwards properly, and looks where you look.
- If the model is missing, the old body is used. How he was made: [tools/hero](tools/hero/README.md).

## Power forms, monster waves and a health bar — December 2026

![Lava, dragon's breath, the Fallen Star, a black hole, a shield prison, and the Rift King's wave](docs/changelog/power-forms.jpg)

- **Powers have forms now: press R to change (D-pad right on a controller).** 18 powers, 51 forms, each with its own LMB and RMB. Fire turns into Blue Fire, Combustion and Cold Fire (lightning, and sending shots back). Water into Ice, Healing and Puppet. Earth into Sand, Metal and Lava. The powers window lists every form and how the power works; so does [docs/powers.md](docs/powers.md), with where each idea comes from.
- **Five new powers:** Four Elements (all of them at once), Time (stop it, or go back 4 seconds), Shadow Army (raise the monsters you beat), Shield (blocks most damage, until it gets angry) and Devourer (eat a monster, use what it could do).
- **Monsters come in waves.** Go near the rift and wave 1 starts. Each is bigger than the last, with 10 seconds and some health back in between. Every fifth is the Rift King. The top of the screen shows the wave and how many are left. Walk away and it stops; your best wave is saved. Rift bats are new.
- **Turning monsters off is easy to find:** Settings has its own Monsters tab (all monsters, waves, night roaming, how hard, how many at once), and the powers window (O) has an on/off button.
- **Your health bar is always on screen,** bottom right, with the number.
- **Cloud desktop setup** (`cloud-desktop/`): a script and guide for a free Linux computer on Oracle Cloud, with files, Firefox and Docker. Not connected to the game yet.
- **Fixed:** cars no longer overshoot the lights at the end of a very short stretch of road.

## Powers and monsters — December 2026

![Flame jet on the training dummies, the Grand Explosion, web swinging downtown, the rift with a golem, a wisp and a slime, flying over town, and the powers window](docs/changelog/powers.jpg)

- **Press O to pick a power.** All 13 are there from the start, with no mana and no cooldowns. LMB and RMB use the power; the bottom right corner says what each button does. Pick "No power", or press 1-9, to go back to using items. On a controller: View (the map), then X.
- **Hero powers:**
  - **Web Slinger:** hold LMB to swing, RMB to zip to where you aim or pull a loose thing to you. Jump at a wall and hold W to crawl up it.
  - **Flight Suit:** Space in the air to fly, Shift to go fast. LMB energy blast, hold RMB for a beam.
  - **Super Speed:** Shift runs at 24 m/s, even over the sea. LMB dashes, RMB slows time.
- **Bending:**
  - **Fire:** fireballs, a flame jet, a rocket jump.
  - **Water:** water blasts, fast swimming, and freezing: ice floes on the sea, or a monster on the spot.
  - **Earth:** rocks, stone walls, a pillar that lifts you, and a shockwave when you land from high up.
  - **Air:** gusts, a whirlwind, a second jump, floating down.
- **Magic:** Teleport, Gravity, Lightning, Holy Light (heals you, and names what you look at), a Familiar that fights beside you, and the Grand Explosion.
- **Monsters.** A rift hangs in the woods west of the house (it's on the map). Slimes, wisps and golems climb out when you're near, and at night a few roam the woods too. Slimes hate fire, wisps lightning, golems water. Your yard, the roads and the town are safe.
- **Health** shows when you're hurt and comes back by itself. Knocked out, you wake up at home and lose nothing.
- **Three training dummies** stand along the west fence, showing how hard you hit.
- Powers never touch people, cars or the things in your rooms. Monsters can be turned off in the pause menu's World tab.

## Getting up from the gaming chair — December 2026

- **You no longer get stuck between the gaming chair and the PC desk.** Standing up used to put you inside the desk. Now, when something is in the way in front of a seat, you get up at the nearest clear spot beside it. This goes for the sofa, bean bag, bed and benches too.

## See-through windows and game room curtains — December 2026

![Game room windows with curtains open and shut, the window over the PC desk, the clinic and police station from the street, and Pixel Mart from inside](docs/changelog/windows-and-curtains.jpg)

- **The game room has real windows.** There are three: two in the front wall and one over the PC desk, with glass you can see the garden and street through but can't walk through. The posters now hang between the windows, and extra bookcases on that wall skip them. The TV wall keeps its glowing panes on the outside.
- **Purple blackout curtains** hang on every game room window. E draws a pair open or shut. They shut by themselves at nightfall and when you start a game from the room (no glare on the TV; a game started outside the launcher leaves them be), and open in the morning. You can always change them back by hand, and the save remembers them.
- **You can see into town buildings.** The café, Pixel Mart, clinic and police station have see-through ground-floor glass. From the street you see the staff, counters and tables inside; from inside you look out through the same windows. The building no longer disappears when you walk in.

## Town life, phase 4: ambient events, town sounds and the phone — December 2026

![A busker in the park, a broken-down car, a picnic, dropped shopping, and the phone's Map, Transit and People apps](docs/changelog/town-life-phase4.jpg)

- **Ambient events** start 25 to 120 m from you every few minutes, at most two at a time:
  - **A busker** plays guitar in the park or on Main Street. Stay 20 s to listen.
  - **A broken-down car** sits in a parking spot with its bonnet up and hazards blinking. Lend a repair kit for sunflower seeds.
  - **Dropped shopping:** pick it up and hand it back for a coffee.
  - **A picnic** in the park: say hello for a sandwich.

  Events borrow residents who are free and tidy away once you're 60 m off.
- **Town sounds:**
  - engines of the nearest cars
  - café chatter while it's open
  - gulls over the harbour by day
  - the town hall bell striking the hour from 8:00 to 20:00
  - the bus's air brakes at stops and the ferry's horn

  All of them are synthesized in code.
- **The phone (K;** on a controller, Y on the island map**)** has four apps:
  - **Map:** live, with three zooms.
  - **Transit:** where the bus is heading, and ferry sailings.
  - **Events:** how far each one is, and which way.
  - **People:** where everyone is.
- **World tab** gains a town sounds volume, and events on/off with how often they happen.
- Everything stops while a game runs.

## Town life, phase 3: bus, service vehicles, boats and the ferry — December 2026

![The harbour at 10:00: the ferry moored with its gangway out, boats, and the TOWN LOOP bus on the harbour road](docs/changelog/town-life-phase3-harbour.jpg)

![The ferry at the south pier](docs/changelog/town-life-phase3-ferry.jpg)

- **Working vehicles** drive the streets on a schedule:
  - **Police** patrol 7:00 to 19:00.
  - **The ambulance** makes house calls at 10:30 and 17:00.
  - **The fire crew** runs a drill at 11:00.
  - **The garbage round** does the suburbs at 6:30.
  - **Deliveries** reach the shops at 8:00 and 13:00.

  They route to where they're going, pull in at the kerb or into a free spot, and park in bays outside their buildings.
- **The TOWN LOOP bus** runs 6:00 to 23:00 round seven stops with shelters. While it waits at a stop, look at the bus and press E to ride; stand up to get off.
- **Boats:**
  - **The ferry** sails round the island at 8:00, 12:00, 16:00 and 20:00, with a gangway at the south pier. Walk aboard and it carries you.
  - **Two fishing boats** go out at dawn and come back at 15:00.
  - **A sailboat** tacks off the south coast.
- Two traffic deadlocks fixed (side roads and left turns now accept a shorter gap after waiting).
- **World tab** gains bus, services and boats switches.

## Town life, phase 2: traffic, traffic lights and parked cars — December 2026

![A crossing by day, parked cars to borrow, the same crossing at night, and the World tab](docs/changelog/town-life-phase2.jpg)

- **Up to 20 AI cars:**
  - They drive on the right and are busier at rush hours.
  - Headlights come on after dark.
  - They keep their distance and stop for you, for people and for parked things.
  - They obey traffic lights (green 14 s, amber 3 s) and give way when turning left.
- **48 roadside parking spots.** Parked cars can be borrowed with E, and go back to their spot once you've left them 90 m behind.
- **World tab:** cars on the road, parked cars, draw distance, traffic lights on/off.

## Town life, phase 1: 40 residents with homes, jobs and routines — December 2026

![Main Street at lunch, inside the café and Pixel Mart, the suburbs and lit houses at 20:30, and the World tab](docs/changelog/town-life-phase1.jpg)

- **40 named residents**, each with a house or flat, a job or routine, and their own character model.
- **Daily routines:** they go to work, take lunch, run errands and go home at night, where their windows light up. Windows dim once it's late and go dark when they're asleep.
- **One person per staff job,** with shift hours and a service: mechanic, fuel attendant, doctor, police, barista, shopkeeper, cook, librarian and more. Opening-hours signs by the doors say OPEN or CLOSED.
- **Walk-in rooms** in the café, Pixel Mart, clinic and police front desk.
- **Cheap on your PC:** only the nearest people are drawn and moving, the rest are simulated cheaply, and the whole town stops while a game runs.
- **New World tab** in the pause menu's Settings: people out and about, daily routines, bedtime, length of a day, draw distance, most people drawn, shadows, lit windows.

## Keybinds for everything — December 2026

- T places in build mode and from the hotbar (left click still works).
- Every mouse-only action now has a keyboard twin, so a touchpad can do everything:
  - Y zooms (or middle mouse).
  - U uses what you carry (or right click).
  - [ and ] cycle the hotbar (or the mouse wheel).
- With the TV remote up close: A/D or arrows change channel, Space/Enter/T play, X stops, F is power.
- The help line and the Controls screen list them all; a test checks every action has a key.

## A planned town across the island — December 2026

- The town covers the island:
  - **Downtown** towers.
  - **Civic street:** town hall, police, fire station, hospital, school, library, post office, bank, museum.
  - **Central Park**, with a fountain and a playground.
  - A sports field.
  - **The suburbs** on South and Maple Streets.
  - An industrial zone.
  - **The harbour:** quay, three piers, lighthouse, crane, containers and boats.
- Built from Kenney City Kits (Commercial, Suburban, Industrial, Roads). The map shows the new streets and areas.
- **Clickable TV remote:** right-click to hold it up close and click its buttons. PLAY puts the game in the console and starts it, STOP asks a running game to close, PWR toggles the TV.
- **Collision audit tool** (`tests/tools/overlap_audit.gd`), plus fixes for every overlapping hitbox it found.

## Game feel — December 2026

- **Camera:**
  - The field of view widens when you sprint, slide or drive fast.
  - Hard landings and crashes shake the camera.
  - The cockpit rumbles on the road.
  - A soft vignette deepens underwater.
- **Colour grading** by time of day: warm at golden hour, cooler at night.
- **Sound spaces:** room echo indoors (bigger in the garage), and muffling underwater and in the cockpit.
- **Sparkle bursts** when you find a shell or gem and when a game goes into the console.
- **Balanced and High graphics only:** volumetric fog outdoors and dust motes in the rooms.

## Kenney models — December 2026

The Kenney edition starts: CC0 kits from https://kenney.nl replace models that were built in code or came from Poly Haven, each with the old one kept as a fallback.

- **The car:** Car Kit sports sedan.
- **Nature:** Nature Kit trees, rocks, bushes and ferns.
- **Town:**
  - City Kit buildings whose windows light up at night.
  - Street lamps, benches, bins and fuel station props.
- **Characters and food:**
  - Townspeople are Mini Characters with their own animations.
  - Caught fish come from the Survival Kit.
  - Food Kit tomatoes, lettuce and the mug.
- **Furniture:**
  - Game room: Kenney sofa, coffee table, plants, desk, keyboard, mouse, floor lamp, rug and ceiling fan.
  - Bedroom: bed, nightstand, dresser, table lamp and rug.
- **Other kits:** Retro Urban planks and bricks, and a Toy Car Kit racer to throw about.
- **CI** scans the Windows build for credentials before uploading it.

## Before the Kenney edition — December 2026

History carried over from [game-room-launcher](https://github.com/lapislui/game-room-launcher):

- **Synvy:** your task app on the bench by the front door (sign in, tasks, friends, assigning, alerts).
- **Desktop:** tray icon, Windows notifications and hide-to-tray. Townspeople bring planner reminders in person.
- **Menus and building:** title screen, pause screen and build mode.
- **Island life:** third person, photo mode, fishing, goals, collectibles, post, weather, wildlife, townspeople, the planner and music.
- **Moving about:** crawl, slide, vault, climb, ladders, lean, head bob and surface footsteps.
- **Tidy up:** H sends every loose thing floating home.
- **Controllers and moves:** controller support, crouch, swimming, paraglider, sleep and the map.
- **Inventory:** solar garden and road-trip gear.
- **Saving:** save and load of the house, island, car and player; autosave; Start over.
- **No progression:** fuel and everything else are free.
- **Driving:** the sports car (cockpit and chase cameras, headlights, radio, cargo, fuel), the fuel station and the jerrycan.
- **The island:** terrain, sea, day and night, the house exterior, the yard, garage, road, town and woods.
- **Graphics:** Battery saver by default, and no drawing while a game runs or the window is minimised.
- **The look:** neon lighting and real CC0 textures everywhere.
- **Running games:** detected, and closed from the console or TV.
- **The first phases:**
  - a walkable 3D room with physics
  - game cases that launch installed games
  - scanning for installed games
  - a hands-on room
  - cover art from SteamGridDB
  - shelves, sound, a settings menu and the Windows build
