# The monsters

`golem.py` makes `assets/models/monsters/golem.glb` from nothing: it builds the boulders, bakes their detail, moss and glowing cracks into textures, and adds the skeleton and moves (idle, walk, attack, hit, rise, die). No downloads.

```bash
pip install bpy==5.3.1 numpy
MONSTER_WORK=/some/folder python tools/monsters/golem.py
cp /some/folder/golem.glb assets/models/monsters/
```

`SIZE=1024` bakes a quicker, rougher one to try things out. `scripts/powers/monster_look.gd` plays it in the game; see it with `tests/tools/render_monsters.gd`.
