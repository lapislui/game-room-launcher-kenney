# The hero character

Builds `assets/models/hero/hero.glb`: MakeHuman's CC0 body and clothes, given stylised proportions, plus animations moved onto its skeleton. The ladder, crawl, glide and flying moves are made in `hero.py`.

1. In a work folder, unzip each pack into its own folder under `packs/`:
   - `sys`: [MakeHuman system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html)
   - `hair01`: [Hair 01](https://static.makehumancommunity.org/assets/assetpacks/hair01.html)
   - `mpfb`: the [MPFB add-on](https://extensions.blender.org/add-ons/mpfb/) 2.0.18
   - `ual1`, `ual2`: Universal Animation Library [1](https://opengameart.org/content/universal-animation-library) and [2](https://opengameart.org/content/universal-animation-library-2), **from OpenGameArt**, where they're CC0. Don't use newer Quaternius downloads: his site's licence of 28 August 2026 doesn't allow passing the files on, and this repo is public.
2. Copy the add-on to `bl/extensions/user_default/mpfb`, make `tex/`, and `pip install bpy==5.3.1 pillow` (Python 3.13).
3. With `HERO_WORK` set to the work folder and `BLENDER_USER_RESOURCES` to its `bl/`, run `body.py`, then `hero.py`. Copy `hero.glb` over the one in `assets/models/hero/`.

Look at it in the game with `tests/tools/render_hero.gd`. The add-on is GPL, so it stays out of this repo; what it makes is CC0.

## The drawn looks

`python3 tools/hero/outfits.py [name ...]` (numpy and pillow) makes `you`, `synvy` and the costumes `web`, `suit`, `speed`, `jade`, `sorcerer` in `assets/models/hero/`. They have no animations: `Outfit` puts their meshes on `hero.glb`'s skeleton. Look at them with `tests/tools/render_outfits.gd`.

`python3 tools/pets/pets.py [name ...]` does the same for the pets, each on its own small skeleton. Look at them with `tests/tools/render_pets.gd` (`ICONS=1` makes the dial's pictures).
