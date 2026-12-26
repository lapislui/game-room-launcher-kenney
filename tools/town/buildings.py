"""Builds the town's drawn buildings and trees: timber and stone, steep roofs,
lanterns, banners. Each has the same name, footprint and front as the Kenney
model it stands in for, so lots and hitboxes don't change.

    python3 tools/town/buildings.py     needs numpy and pillow

Writes assets/models/drawn/<kit>/<name>.glb and the shared town.png / town_night.png.
"""
import numpy as np

from kit import Model, save_pictures

# Plaster, stone, timber and cloth, kept deep so you and Synvy stand out.
CREAM, SAND, CLAY, OCHRE, SAGE, DUSK, ROSE = "cbb48c", "bfa27a", "a8694c", "b98a45", "8a946c", "6b6a88", "a8706a"
STONE, STONE_LIGHT, STONE_DARK = "817b7e", "98918f", "696469"
WARM, WARM_LIGHT, WARM_DARK = "8d7a68", "a39079", "746353"
WOOD, WOOD_LIGHT, WOOD_DARK, IRON, GOLD = "4e3326", "7a5237", "352420", "2a2930", "c79a3e"
WHITE = "7a5237"  # the boards along a roof's edge
METAL, DARK = IRON, IRON
ROOFS = {"navy": ("2c3654", "3b4a6e"), "red": ("6e2c2b", "8a3f37"), "grey": ("41404e", "555464"), "teal": ("274a4c", "37625f"), "brown": ("5a3a2c", "74503a")}
LEAF, LEAF_LIGHT = "3a5c3a", "5f7d45"
UNIT = 8.0  # metres to one unit in the files


def window(m, x, y, z, w, h, frame, glass="pane", bars=1, sill=True, depth=0.08, shutters=None, across=2):
    """Leaded glass facing +z; middle of its bottom at x, y, on a wall at z."""
    if glass == "shop":  # only round the edge: you see through these in the shops you can walk into
        for s in (-1, 1):
            m.box(x + s * (w / 2 + 0.045), y - 0.07, z + depth / 2, 0.09, h + 0.14, depth, frame)
            m.box(x, y - 0.07 if s < 0 else y + h, z + depth / 2, w, 0.07, depth, frame)
    else:
        m.box(x, y - 0.07, z + depth / 2, w + 0.18, h + 0.14, depth, frame, "k")
    f = z + depth + 0.01
    a, b, c, d = x - w / 2, x + w / 2, y, y + h
    m.poly([(a, c, f), (b, c, f), (b, d, f), (a, d, f)], glass)
    s, t = min(w * 0.30, h * 0.4), min(w * 0.12, 0.2)
    f += 0.006
    m.poly([(a + w * 0.12, c + h * 0.18, f), (a + w * 0.12 + t, c + h * 0.18, f), (a + w * 0.12 + t + s, c + h * 0.85, f), (a + w * 0.12 + s, c + h * 0.85, f)], glass + "_shine")
    for i in range(bars):
        m.box(a + w * (i + 1) / (bars + 1), c, f, 0.055, h, 0.04, frame, "ktb")
    for i in range(1, across + 1):
        m.box(x, c + h * i / (across + 1) - 0.02, f, w, 0.045, 0.035, frame, "klr")
    if sill:
        m.box(x, y - 0.19, z + 0.13, w + 0.36, 0.12, 0.26, STONE_LIGHT, "k")
        m.box(x, y + h + 0.06, z + 0.09, w + 0.30, 0.11, 0.18, WOOD, "k")
    if shutters:
        sw = min(0.42, w * 0.36)
        for side in (-1, 1):
            sx = x + side * (w / 2 + 0.12 + sw / 2)
            m.box(sx, y - 0.04, z + 0.045, sw, h + 0.08, 0.09, shutters, "k")
            for k in (0.18, 0.76):
                m.box(sx, y + h * k, z + 0.095, sw, 0.07, 0.03, WOOD_DARK, "k")


def stones(m, wide, y0, y1, z, seed, tints=(STONE_LIGHT, STONE_DARK), gaps=(), much=0.42):
    """Blocks standing a little out of a plain stone wall facing +z."""
    rng = np.random.default_rng(seed)
    rows = max(1, int(round((y1 - y0) / 0.42)))
    high = (y1 - y0) / rows
    for r in range(rows):
        x = -wide / 2 - rng.uniform(0, 0.4)
        while x < wide / 2:
            w = rng.uniform(0.5, 0.95)
            a, b = max(x + 0.03, -wide / 2 + 0.02), min(x + w - 0.03, wide / 2 - 0.02)
            y = y0 + r * high
            if b - a > 0.2 and rng.random() < much and not any(a < g1 and b > g0 for g0, g1 in gaps):
                c, d, f = y + 0.03, y + high - 0.03, z + 0.025
                cut = 0.05
                m.poly([(a + cut, c, f), (b - cut, c, f), (b, c + cut, f), (b, d - cut, f), (b - cut, d, f), (a + cut, d, f), (a, d - cut, f), (a, c + cut, f)], str(rng.choice(tints)))
            x += w


def corners(m, w, d, y0, y1, tint):
    """Big stones up the four corners."""
    n = max(1, int(round((y1 - y0) / 0.48)))
    h = (y1 - y0) / n
    for i in range(n):
        s = 0.62 if i % 2 else 0.40
        for a in (-1, 1):
            for b in (-1, 1):
                m.box(a * (w / 2 - s / 2 + 0.05), y0 + i * h + 0.02, b * (d / 2 - 0.36 / 2 + 0.05), s, h - 0.04, 0.36, tint, "" if i in (0, n - 1) else "")


def flowers(m, x, y, z, w, seed):
    rng = np.random.default_rng(seed)
    m.box(x, y, z, w, 0.2, 0.26, WOOD, "k")
    for i in range(int(w / 0.22)):
        px = x - w / 2 + 0.14 + i * 0.22
        m.blob(px, y + 0.24, z, 0.13, LEAF, rows=4, cols=6)
        m.blob(px + rng.uniform(-0.04, 0.04), y + 0.34, z + 0.07, 0.065, str(rng.choice(["a8405a", "c79a3e", "d8c6c0", "6d5a96"])), rows=4, cols=5)


def timbers(m, wide, y0, y1, z, bays, wood, seed, glazed=None, spec=None, floor_glass=0.95, high=1.35, deep=0.10, plain=False):
    """One storey of timber frame on a wall facing +z: posts, rails, braces, and
    a window in the bays named in `glazed`."""
    rng = np.random.default_rng(seed)
    step = wide / bays
    for y in (y0 + 0.10, y1 - 0.10):
        m.beam((-wide / 2, y), (wide / 2, y), z, 0.22, wood, deep + 0.02)
    for i in range(bays + 1):
        x = np.clip(-wide / 2 + step * i, -wide / 2 + 0.11, wide / 2 - 0.11)
        m.beam((x, y0 + 0.2), (x, y1 - 0.2), z, 0.2, wood, deep)
    style = rng.integers(0, 3)
    for i in range(bays):
        a, b = -wide / 2 + step * i + 0.1, -wide / 2 + step * (i + 1) - 0.1
        x = (a + b) / 2
        if glazed is None or i in glazed:
            wy, wh = y0 + floor_glass, min(high, y1 - y0 - floor_glass - 0.42)
            shut = spec.get("shutters") if step > 1.9 else None
            window(m, x, wy, z, min(step * 0.52, 1.5), wh, WOOD_DARK, "pane" if rng.random() < 0.65 else "dim", 1, True, shutters=shut)
            m.beam((a, wy - 0.27), (b, wy - 0.27), z, 0.14, wood, deep)
            if floor_glass > 0.6 and not plain:
                m.beam((a, y0 + 0.2), (b, wy - 0.33), z, 0.13, wood, deep - 0.02)
                m.beam((b, y0 + 0.2), (a, wy - 0.33), z, 0.13, wood, deep - 0.03)
            if rng.random() < spec.get("flowers", 0.4):
                flowers(m, x, wy - 0.12, z + 0.32, min(step * 0.52, 1.5) + 0.1, seed + i)
        elif plain:
            m.beam((a, y0 + 0.2), (b, y1 - 0.2) if i % 2 else (b, y1 - 0.2), z, 0.15, wood, deep - 0.02) if i % 2 else m.beam((b, y0 + 0.2), (a, y1 - 0.2), z, 0.15, wood, deep - 0.02)
        elif style == 0:
            m.beam((a, y0 + 0.2), (x, y1 - 0.25), z, 0.15, wood, deep - 0.02)
            m.beam((b, y0 + 0.2), (x, y1 - 0.25), z, 0.15, wood, deep - 0.03)
        else:
            mid = (y0 + y1) / 2
            m.beam((a, mid), (b, mid), z, 0.14, wood, deep)
            m.beam((a, mid), (x, y1 - 0.2), z, 0.14, wood, deep - 0.02)
            m.beam((b, mid), (x, y1 - 0.2), z, 0.14, wood, deep - 0.03)
            m.beam((x, y0 + 0.2), (a, mid), z, 0.14, wood, deep - 0.02)
            m.beam((x, y0 + 0.2), (b, mid), z, 0.14, wood, deep - 0.03)


def gable(m, span, y, rise, z, wall, wood, glass=True):
    """The pointed end of a roof, facing +z, with its timbers."""
    h = span / 2
    m.poly([(-h, y - 0.01, z), (h, y - 0.01, z), (0, y + rise - 0.05, z)], wall)
    at = lambda x: y + (rise - 0.1) * (1 - abs(x) / h)
    m.beam((-h, y + 0.1), (h, y + 0.1), z, 0.22, wood, 0.12)
    for s in (-1, 1):
        m.beam((s * h * 0.97, y + 0.12), (0, y + rise - 0.22), z, 0.2, wood, 0.11)
        x = s * h * 0.42
        m.beam((x, y + 0.2), (x, at(x) - 0.1), z, 0.16, wood, 0.10)
        m.beam((s * h * 0.80, y + 0.2), (x, y + rise * 0.36), z, 0.14, wood, 0.08)
    cross = y + rise * 0.52
    if glass and rise > 2.2:
        window(m, 0, y + 0.55, z, min(h * 0.42, 1.0), rise * 0.30, WOOD_DARK, "pane", 1, True, across=1)
        m.beam((0, cross + 0.2), (0, y + rise - 0.2), z, 0.16, wood, 0.10)
    else:
        m.beam((0, y + 0.2), (0, y + rise - 0.2), z, 0.16, wood, 0.10)
    m.beam((-h * 0.46, cross), (h * 0.46, cross), z, 0.16, wood, 0.11)


def turned(m, along, build):
    """Runs `build` with the model turned a quarter if the ridge runs the other way."""
    keep = m.place.copy()
    if along == "x":
        m.place = m.place @ np.array([[0, 0, 1, 0], [0, 1, 0, 0], [-1, 0, 0, 0], [0, 0, 0, 1.0]])
    build()
    m.place = keep


def roof(m, w, d, y, rise, kind, along, wall, wood, over=0.45, glass=True):
    """Tiles and both gable ends."""
    tiled(m, -w / 2, w / 2, -d / 2, d / 2, y, rise, kind, along, over)
    span, deep = (w, d) if along == "z" else (d, w)
    for way in (0, np.pi):
        keep = m.place.copy()
        a = way + (np.pi / 2 if along == "x" else 0)
        c, s = np.cos(a), np.sin(a)
        m.place = m.place @ np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1.0]])
        gable(m, span, y, rise, deep / 2, wall, wood, glass)
        m.place = keep


def shifted(m, x, y, z):
    """Moves the place everything's put by x, y, z; returns the old place."""
    keep = m.place.copy()
    move = np.eye(4)
    move[:3, 3] = (x, y, z)
    m.place = m.place @ move
    return keep


def dormer(m, x, y, z, w, back, kind, wall, wood):
    """A little gabled window standing out of a roof; its front at z."""
    keep = shifted(m, x, y, z)
    m.box(0, -0.8, -back / 2, w, 2.0, back, wall, "kb")
    window(m, 0, 0.1, 0, w * 0.52, 0.85, WOOD_DARK, "pane", 1, True, across=1)
    for s in (-1, 1):
        m.beam((s * (w / 2 - 0.08), -0.6), (s * (w / 2 - 0.08), 1.2), 0, 0.15, wood)
    tiled(m, -w / 2, w / 2, -back, 0.0, 1.2, w * 0.55, kind, "z", 0.22, 0.12)
    m.poly([(-w / 2, 1.19, 0), (w / 2, 1.19, 0), (0, 1.2 + w * 0.53, 0)], wall)
    m.beam((-w / 2, 1.22), (w / 2, 1.22), 0, 0.14, wood)
    m.place = keep


def turret(m, x, z, y0, y1, r, wall, kind, wood):
    """A round corner tower with a pointed hat."""
    low, light = ROOFS[kind]
    m.lathe([(0.12, y0 - 1.2), (r * 0.5, y0 - 0.75), (r, y0)], STONE, 12, x, z)
    m.lathe([(r, y0), (r, y1)], wall, 12, x, z)
    for y in (y0, (y0 + y1) / 2 - 0.1, y1 - 0.2):
        m.lathe([(r + 0.02, y), (r + 0.08, y + 0.02), (r + 0.08, y + 0.2), (r + 0.02, y + 0.22)], wood, 12, x, z)
    for a in np.arange(12) / 12 * 2 * np.pi + np.pi / 12:
        keep = shifted(m, x, 0, z)
        c, s = np.cos(a), np.sin(a)
        m.place = m.place @ np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1.0]])
        k = int(round((a - np.pi / 12) / (np.pi / 6)))
        f = r * np.cos(np.pi / 12)
        if k % 2 == 0:
            y = y0 + 0.75
            while y + 1.2 < y1:
                window(m, 0, y, f - 0.03, r * 0.30, 1.05, WOOD_DARK, "pane", 0, True)
                y += 2.6
        m.place = keep
    tall = r * 3.1
    rows = 7
    for i in range(rows):
        a, b = i / rows, (i + 1) / rows
        ra, rb = (r + 0.38) * (1 - a) ** 1.12, (r + 0.38) * (1 - b) ** 1.12
        m.lathe([(ra * 0.86, y1 + tall * a - 0.06), (ra, y1 + tall * a - 0.04), (max(rb, 0.03), y1 + tall * b - 0.02)], low if i % 2 else light, 12, x, z)
    finial(m, x, y1 + tall, z)


def finial(m, x, y, z, flag=None):
    m.tube((x, y - 0.2, z), (x, y + 0.9, z), 0.045, 0.015, GOLD, 5)
    m.blob(x, y + 0.15, z, 0.13, GOLD, rows=5, cols=7)
    if flag:
        m.poly([(x, y + 0.85, z), (x + 0.95, y + 0.68, z), (x + 0.7, y + 0.55, z), (x + 0.95, y + 0.36, z), (x, y + 0.42, z)], flag)
        m.poly([(x, y + 0.85, z), (x + 0.95, y + 0.68, z), (x + 0.7, y + 0.55, z), (x + 0.95, y + 0.36, z), (x, y + 0.42, z)][::-1], flag)


def chimney(m, x, z, y0, y1, seed):
    m.box(x, y0, z, 0.85, y1 - y0, 0.75, WARM, "b")
    for turn, deep in ((0, 0.375), (np.pi / 2, 0.425), (-np.pi / 2, 0.425), (np.pi, 0.375)):
        keep = shifted(m, x, 0, z)
        c, s = np.cos(turn), np.sin(turn)
        m.place = m.place @ np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1.0]])
        stones(m, 0.72, y0, y1 - 0.05, deep, seed, (WARM_LIGHT, WARM_DARK), much=0.6)
        m.place = keep
    m.box(x, y1, z, 1.05, 0.16, 0.95, STONE_DARK)
    for s in (-1, 1):
        m.lathe([(0.14, y1 + 0.16), (0.11, y1 + 0.55), (0.15, y1 + 0.6)], CLAY, 8, x + s * 0.22, z)


def lantern(m, x, y, z, size=1.0):
    """An iron lantern hanging from a point at y."""
    r = 0.13 * size
    m.tube((x, y, z), (x, y - 0.12 * size, z), 0.012, 0.012, IRON, 4, False)
    m.lathe([(0.02, y - 0.08 * size), (r * 1.5, y - 0.22 * size), (r * 1.35, y - 0.25 * size)], IRON, 6, x, z)
    m.lathe([(r, y - 0.58 * size), (r * 1.15, y - 0.24 * size)], "lamp", 6, x, z)
    for i in range(6):
        a = i / 6 * 2 * np.pi
        m.tube((x + np.sin(a) * r * 1.02, y - 0.58 * size, z + np.cos(a) * r * 1.02), (x + np.sin(a) * r * 1.18, y - 0.24 * size, z + np.cos(a) * r * 1.18), 0.012, 0.012, IRON, 4, False)
    m.lathe([(0.0, y - 0.68 * size), (r * 0.7, y - 0.64 * size), (r * 1.15, y - 0.58 * size), (r * 1.1, y - 0.55 * size)], IRON, 6, x, z)


def bracket(m, x, y, z, out):
    """An iron arm out of the wall with a curl under it."""
    m.box(x, y, z + out / 2, 0.05, 0.05, out, IRON, "k")
    spots = [(x, y - 0.42 + 0.42 * np.sin(t), z + out * 0.62 * (1 - np.cos(t))) for t in np.linspace(0, np.pi / 2, 6)]
    for a, b in zip(spots, spots[1:]):
        m.tube(a, b, 0.018, 0.018, IRON, 4, False)
    m.box(x, y - 0.5, z + 0.02, 0.12, 0.62, 0.05, IRON, "k")


def star(m, x, y, z, r, tint, points=4, back=False):
    n = points * 2
    p = [(x + np.sin(i / n * 2 * np.pi) * r * (1 if i % 2 == 0 else 0.36), y + np.cos(i / n * 2 * np.pi) * r * (1 if i % 2 == 0 else 0.36), z) for i in range(n)]
    for i in range(n):
        tri = [(x, y, z), p[(i + 1) % n], p[i]]
        m.poly(tri[::-1] if back else tri, tint)


def guild_sign(m, x, y, z, tint, kind):
    """A round board on an iron arm, with a mark on each side."""
    bracket(m, x, y, z, 1.15)
    for dz in (0.42, 0.88):
        m.tube((x, y, z + dz), (x, y - 0.22, z + dz), 0.012, 0.012, IRON, 4, False)
    cy, cz, r = y - 0.68, z + 0.65, 0.5
    m.tube((x - 0.05, cy, cz), (x + 0.05, cy, cz), r, r, WOOD_LIGHT, 14)
    m.tube((x - 0.06, cy, cz), (x + 0.06, cy, cz), r * 0.86, r * 0.86, tint, 14)
    keep = shifted(m, x, cy, cz)
    for way in (1, -1):
        hold = m.place.copy()
        m.place = m.place @ np.array([[0, 0, way, 0], [0, 1, 0, 0], [-way, 0, 0, 0], [0, 0, 0, 1.0]])
        if kind == "star":
            star(m, 0, 0, 0.068, 0.33, GOLD)
        elif kind == "cup":
            m.box(0, -0.18, 0.066, 0.3, 0.3, 0.01, GOLD, "k")
            m.box(0.2, -0.1, 0.066, 0.09, 0.16, 0.01, GOLD, "k")
        elif kind == "moon":
            t = np.linspace(-2.2, 2.2, 9)
            for a, b in zip(t, t[1:]):
                q = [(-np.cos(a) * 0.32, np.sin(a) * 0.32), (-np.cos(b) * 0.32, np.sin(b) * 0.32), (0.1 - np.cos(b) * 0.27, np.sin(b) * 0.27), (0.1 - np.cos(a) * 0.27, np.sin(a) * 0.27)]
                m.poly([(u, v, 0.068) for u, v in q][::-1], GOLD)
        else:  # hammer
            m.box(0, -0.3, 0.066, 0.08, 0.5, 0.01, GOLD, "k")
            m.box(0, 0.1, 0.07, 0.4, 0.18, 0.01, GOLD, "k")
        m.place = hold
    m.place = keep


def banner(m, x, y, z, w, tall, tint, mark="star"):
    """Cloth hung down a wall, pointed at the bottom, edged in gold."""
    m.tube((x - w / 2 - 0.1, y, z + 0.1), (x + w / 2 + 0.1, y, z + 0.1), 0.035, 0.035, GOLD, 6)
    for g, c, dz in ((0.0, GOLD, 0.06), (0.06, tint, 0.075)):
        a, b = x - w / 2 + g, x + w / 2 - g
        m.poly([(a, y - tall + 0.35 + g * 0.4, z + dz), (x, y - tall + g * 1.5, z + dz), (b, y - tall + 0.35 + g * 0.4, z + dz), (b, y, z + dz), (a, y, z + dz)], c)
    star(m, x, y - tall * 0.42, z + 0.085, w * 0.32, GOLD)


def ivy(m, x, z, y0, y1, seed, spread=0.5):
    """Leaves climbing a wall that faces +z."""
    rng = np.random.default_rng(seed)
    for _ in range(int((y1 - y0) * 9)):
        t = rng.random() ** 1.3
        y = y0 + (y1 - y0) * t
        px, r = x + rng.normal(0, spread * (1 - t * 0.6)), rng.uniform(0.10, 0.20)
        a = rng.uniform(0, np.pi)
        spots = [(px + np.cos(a + k * np.pi * 2 / 5) * r, y + np.sin(a + k * np.pi * 2 / 5) * r * 0.9, z + 0.13 + rng.uniform(0, 0.05)) for k in range(5)]
        m.poly(spots, str(rng.choice([LEAF, LEAF_LIGHT, "4b6c3c"])))


def barrel(m, x, z, h=0.95, r=0.32, y=0.0):
    m.lathe([(r * 0.82, y), (r, y + h * 0.35), (r, y + h * 0.65), (r * 0.82, y + h)], WOOD_LIGHT, 10, x, z)
    m.lathe([(r * 0.82, y + h), (0.0, y + h - 0.02)], WOOD, 10, x, z)
    for k in (0.16, 0.76):
        m.lathe([(r * 0.93, y + h * k), (r * 0.98 + 0.015, y + h * (k + 0.04)), (r * 0.98, y + h * (k + 0.08))], IRON, 10, x, z)


def crate(m, x, z, s, tint=WOOD_LIGHT, y=0.0):
    m.box(x, y, z, s, s, s, tint, "b")
    for a in (-1, 1):
        m.box(x, y + s / 2 - 0.05 + a * (s / 2 - 0.05), z, s + 0.05, 0.1, s + 0.05, WOOD)
        for b in (-1, 1):
            m.box(x + a * (s / 2 - 0.03), y, z + b * (s / 2 - 0.03), 0.1, s, 0.1, WOOD, "tb")


def goods(m, x, z, seed):
    """Barrels and crates by a wall."""
    rng = np.random.default_rng(seed)
    barrel(m, x, z)
    crate(m, x + 0.72, z + 0.04, 0.6)
    if rng.random() < 0.6:
        for i in range(5):  # apples
            m.blob(x + 0.55 + (i % 3) * 0.17, 0.66, z - 0.08 + (i // 3) * 0.2, 0.1, "8a2f2a" if i % 2 else OCHRE, rows=4, cols=6)
    m.lathe([(0.0, 0), (0.2, 0), (0.26, 0.4), (0.2, 0.62), (0.1, 0.7), (0.13, 0.76)], CLAY, 9, x + 0.3, z + 0.5)


def awning(m, x, y, z, w, out, tint, other="f4ece0", drop=0.55):
    """Striped cloth with a scalloped edge."""
    n = max(4, int(round(w / 0.55)))
    for i in range(n):
        a, b = x - w / 2 + w * i / n, x - w / 2 + w * (i + 1) / n
        c = tint if i % 2 == 0 else other
        m.poly([(a, y - drop, z + out), (b, y - drop, z + out), (b, y, z), (a, y, z)], c)
        m.poly([(b, y - drop - 0.02, z + out), (a, y - drop - 0.02, z + out), (a, y - 0.06, z), (b, y - 0.06, z)], c)
        mid, r = (a + b) / 2, (b - a) / 2
        arc = [(mid + np.cos(t) * r, y - drop - np.sin(t) * 0.22, z + out) for t in np.linspace(0, np.pi, 6)]
        m.poly(arc[::-1], c)
        m.poly([(p[0], p[1], p[2] - 0.02) for p in arc], c)


def tiled(m, x0, x1, z0, z1, y, rise, kind, along="x", over=0.35, thick=0.16, hip=0.0):
    """A pitched roof of rounded tile rows; the ridge runs along x (or z)."""
    low, light = ROOFS[kind]
    if along == "z":
        keep = m.place.copy()
        turn = np.array([[0, 0, 1, 0], [0, 1, 0, 0], [-1, 0, 0, 0], [0, 0, 0, 1.0]])  # x -> -z, z -> x
        m.place = m.place @ turn
        tiled(m, -z1, -z0, x0, x1, y, rise, kind, "x", over, thick, hip)
        m.place = keep
        return
    a, b, f, k = x0 - over, x1 + over, z1 + over, z0 - over
    mid = (z0 + z1) / 2
    run = f - mid
    drop = rise * over / (z1 - mid)
    e, r = y - drop, y + rise
    ha, hb = a + hip, b - hip
    for side in (1, -1):
        edge = mid + side * run
        rows = max(3, int(np.hypot(run, r - e) / 0.42))
        for i in range(rows):  # each course steps out a little, so the ink finds it
            t0, t1 = i / rows, (i + 1) / rows
            p = [(a + hip * t0, e + (r - e) * t0 + thick, edge + (mid - edge) * t0), (b - hip * t0, e + (r - e) * t0 + thick, edge + (mid - edge) * t0),
                 (b - hip * t1, e + (r - e) * t1 + thick - 0.07, edge + (mid - edge) * t1), (a + hip * t1, e + (r - e) * t1 + thick - 0.07, edge + (mid - edge) * t1)]
            lip = [(p[0][0], p[0][1] - 0.09, p[0][2]), (p[1][0], p[1][1] - 0.09, p[1][2]), p[1], p[0]]
            for shape, tint in ((p, low if i % 2 else light), (lip, low)):
                m.poly(shape if side > 0 else shape[::-1], tint)
        under = [(a, e, edge), (b, e, edge), (hb, r - 0.05, mid), (ha, r - 0.05, mid)]
        m.poly(under[::-1] if side > 0 else under, WOOD)
        front = [(a, e, edge), (b, e, edge), (b, e + thick, edge), (a, e + thick, edge)]
        m.poly(front if side > 0 else front[::-1], low)
    for end, top, way in ((a, ha, -1), (b, hb, 1)):
        if hip:
            p = [(end, e + thick, k), (end, e + thick, f), (top, r + thick - 0.07, mid)]
            m.poly(p if way < 0 else p[::-1], light)
            q = [(end, e, k), (end, e, f), (end, e + thick, f), (end, e + thick, k)]
            m.poly(q if way < 0 else q[::-1], low)
        else:
            for side in (1, -1):  # the board along the gable
                edge = mid + side * run
                q = [(end, e, edge), (end, r - 0.05, mid), (end, r + thick, mid), (end, e + thick, edge)]
                m.poly(q if (way > 0) == (side > 0) else q[::-1], WHITE)
    m.tube((ha, r + thick - 0.02, mid), (hb, r + thick - 0.02, mid), 0.13, 0.13, light, 8)
    for x in (ha, hb):
        m.blob(x, r + thick, mid, 0.17, GOLD, rows=5, cols=7)


def shop(w, h, d, spec, seed):
    """A stone shop with timber floors above and a steep roof."""
    m = Model()
    rng = np.random.default_rng(seed)
    front = d / 2 - 0.1
    wall, wood, kind = spec["wall"], spec.get("wood", WOOD), spec["tile"]
    warm = spec.get("warm")
    stone, tints = (WARM, (WARM_LIGHT, WARM_DARK)) if warm else (STONE, (STONE_LIGHT, STONE_DARK))
    ground, first = 3.2, spec.get("first", 4.80)  # first: where the stone ends
    floors = max(0, int(round((h - first - 2.9) / 3.0)))
    top = first + 3.0 * floors
    W, D = w - 0.2, d - 0.2
    half = W / 2
    # The ground floor. No front wall behind the glass: some of these you can walk into.
    door, pier = 2.1, 0.45
    m.box(0, 0, 0, W, ground, D, stone, "tbf")
    m.box(0, ground, 0, W, first - ground, D, stone, "b")
    for side in (-1, 1):
        a, b = door / 2, half - pier
        x, ww = side * (a + b) / 2, b - a
        m.box(side * (half - pier / 2), 0, front - 0.12, pier, ground, 0.26, stone, "tb")
        m.box(side * door / 2, 0, front - 0.06, 0.2, ground - 0.35, 0.26, wood, "tb")
        m.box(x, 0, front - 0.1, ww, 0.6, 0.24, stone, "b")
        window(m, x, 0.68, front - 0.12, ww - 0.12, 1.86, wood, "shop", max(1, int(ww / 0.9)), True)
        keep = shifted(m, x, 0, 0)
        stones(m, ww - 0.1, 0.04, 0.46, front + 0.02, seed + side + 3, tints, much=0.6)
        m.place = keep
    m.box(0, 2.62, front - 0.1, 2 * half, ground - 2.62, 0.24, wood, "tb")
    window(m, 0, 0.12, front - 0.2, door - 0.25, 2.4, wood, "shop", 1, False, across=3)
    for s in (-1, 1):  # knees under the beam over the door
        m.beam((s * (door / 2 - 0.05), 2.0), (s * (door / 2 - 0.62), 2.6), front - 0.02, 0.16, wood, 0.1)
    m.box(0, 0, front + 0.35, door + 0.3, 0.10, 0.7, STONE_LIGHT, "b")
    corners(m, W, D, 0, first - 0.1, tints[0])
    for turn, wide, deep in ((np.pi, W, D / 2), (np.pi / 2, D, W / 2), (-np.pi / 2, D, W / 2)):
        m.at(0, 0, 0, turn)
        n = max(1, int(round(wide / 4.2)))
        spots = [-wide / 2 + wide * (i + 0.5) / n for i in range(n)]
        stones(m, wide - 1.2, 0.05, first - 0.1, deep, seed + int((turn + 4) * 10), tints, [(x - 0.85, x + 0.85) for x in spots], 0.34)
        for x in spots:
            window(m, x, 1.35, deep, 1.05, 1.3, WOOD_DARK, "dim", 1, True)
        m.at()
    # The board the shop's name goes on.
    m.box(0, 3.55, front + 0.06, w - 0.5, 1.1, 0.16, spec["board"], "k")
    for y in (3.48, 4.65):
        m.box(0, y, front + 0.09, w - 0.4, 0.10, 0.24, GOLD, "k")
    for s in (-1, 1):
        m.box(s * (w / 2 - 0.3), 3.5, front + 0.10, 0.14, 1.2, 0.26, wood, "k")
    awning(m, 0, 3.42, front, w - 0.5, 1.05, spec["cloth"], spec.get("cloth2", "bba77f"))
    for side in (-1, 1):
        bracket(m, side * (door / 2 + 0.35), 3.0, front, 0.85)
        lantern(m, side * (door / 2 + 0.35), 3.0, front + 0.82, 1.2)
    # Timber floors, standing out over the street.
    out = 0.30 if floors else 0.0
    face = front + out
    bays = max(3, int(round(W / 2.3)))
    if floors:
        m.box(0, first, out / 2, W + 0.1, top - first, D + out, wall, "b")
        for i in range(bays + 1):  # the beam ends that carry it
            x = np.clip(-half + W * i / bays, -half + 0.15, half - 0.15)
            m.box(x, first - 0.2, face - 0.1, 0.2, 0.2, 0.6, wood, "k")
    for f in range(floors):
        y = first + f * 3.0
        glazed = {i for i in range(bays) if (i + f) % 2 == 0 or bays < 4}
        timbers(m, W + 0.1, y, y + 3.0, face, bays, wood, seed * 3 + f, glazed, spec)
        for turn, wide, deep in ((np.pi, W + 0.1, D / 2), (np.pi / 2, D, half + 0.05), (-np.pi / 2, D, half + 0.05)):
            m.at(0, 0, 0, turn)
            n = max(2, int(round(wide / 2.7)))
            timbers(m, wide, y, y + 3.0, deep, n, wood, seed + f + int((turn + 4) * 7), {i for i in range(n) if i % 2 == 0}, {"flowers": 0.0}, plain=True)
            m.at()
    along = spec.get("ridge") or ("z" if W <= D + 1.2 else "x")
    span = W if along == "z" else D
    rise = float(np.clip(h - top + 0.9, 2.7, span * 0.62))
    keep = shifted(m, 0, 0, out / 2)
    roof(m, W + 0.1, D + out, top, rise, kind, along, wall, wood, 0.5)
    if along == "x":
        n = max(1, int(round(W / 5.2)))
        half_deep = (D + out) / 2
        for i in range(n):
            x = -half + W * (i + 0.5) / n
            t = 0.30
            dormer(m, x, top + rise * t + 0.15, half_deep * (1 - t) + 0.25, 1.9, half_deep * 0.62, kind, wall, wood)
    m.place = keep
    ridge = top + rise
    cx = (half * 0.45) * (1 if seed % 2 else -1)
    chimney(m, cx, -D * 0.22, top + rise * 0.25, ridge + 0.55, seed)
    if spec.get("turret"):
        side = spec["turret"]
        turret(m, side * (half - 0.25), front - 0.15, first + 0.1, top + 1.3, 1.15, wall, spec.get("turret_tile", kind), wood)
    if spec.get("sign"):
        side, mark = spec["sign"]
        guild_sign(m, side * (half - 0.7), min(6.4, top - 0.3) if floors else 5.6, face if floors else front, spec["board"], mark)
    if spec.get("banner") and floors:
        side = spec["banner"]
        banner(m, side * (half - 1.1) if W > 9 else side * (half - 0.62), top - 0.35, face + 0.12, 0.95 if W > 9 else 0.75, 2.5 + 1.2 * (floors > 1), spec["cloth"])
    if spec.get("ivy"):
        side = spec["ivy"]
        ivy(m, side * (half - 0.3), front + 0.02, 0.2, min(top, 7.5), seed, 0.42)
    if spec.get("goods"):
        goods(m, spec["goods"] * (half - 0.8) - (0.5 if spec["goods"] > 0 else 0), front + 0.45, seed)
    for side in (-1, 1):  # pots by the wall
        if spec.get("goods") != side:
            x = side * (half - 0.5)
            m.lathe([(0.0, 0), (0.17, 0), (0.26, 0.42), (0.22, 0.42), (0, 0.36)], CLAY, 9, x, front + 0.42)
            bush(m, x, 0.72, front + 0.42, 0.34, seed + side)
    return m


def bush(m, x, y, z, r, seed, tints=(LEAF, LEAF_LIGHT, "4b6c3c"), n=26):
    """A soft lump with leaves sticking out all over."""
    rng = np.random.default_rng(seed)
    m.blob(x, y, z, r, tints[0], 0.95, 0.0, rows=6, cols=9)
    leaves(m, x, y, z, r, 0.95, n, tints, rng, r * 0.34)


def leaves(m, x, y, z, r, tall, n, tints, rng, size):
    """Small pointed leaves over a lump, light ones towards the top. They take
    the lump's own roundness, so the shadow falls across them in one piece."""
    for _ in range(n):
        v = rng.normal(size=3)
        v /= np.linalg.norm(v)
        if v[1] < -0.55:
            continue
        side = np.cross(v, rng.normal(size=3))
        side /= np.linalg.norm(side)
        up = np.cross(v, side)
        at = np.array([x, y, z]) + v * r * (1, tall, 1) * rng.uniform(0.96, 1.08)
        s = size * rng.uniform(0.7, 1.25)
        p = [at - side * s * 0.45, at - up * s * 0.4 + v * s * 0.12, at + side * s * 0.45, at + up * s + v * s * 0.25]
        k = v[1] * 0.6 + rng.uniform(-0.45, 0.45)
        tint = tints[1] if k > 0.42 else tints[2] if k > -0.10 else tints[0]
        order = [(0, 1, 2), (0, 2, 3)]
        if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), v) < 0:
            order = [(0, 2, 1), (0, 3, 2)]
        m._add(p, [v] * 4, order, tint)


def clock(m, y, z, r):
    m.tube((0, y, z - 0.1), (0, y, z + 0.08), r * 1.14, r * 1.14, GOLD, 20)
    m.tube((0, y, z), (0, y, z + 0.10), r, r, "d9c9a4", 20)
    for i in range(12):
        a = i / 12 * 2 * np.pi
        m.beam((np.sin(a) * r * 0.74, y + np.cos(a) * r * 0.74), (np.sin(a) * r * 0.9, y + np.cos(a) * r * 0.9), z + 0.10, r * 0.07, WOOD_DARK, 0.02)
    m.beam((0, y), (r * 0.42, y + r * 0.30), z + 0.11, r * 0.10, IRON, 0.03)
    m.beam((0, y), (-r * 0.2, y + r * 0.72), z + 0.11, r * 0.07, IRON, 0.04)


def tower(w, h, d, spec, seed):
    """A tall stone tower: a clock and a spire, or a wizard's with a crystal on top."""
    m = Model()
    rng = np.random.default_rng(seed)
    kind, crystal = spec["tile"], spec.get("crystal")
    stone, tints = (WARM, (WARM_LIGHT, WARM_DARK)) if spec.get("warm") else (STONE, (STONE_LIGHT, STONE_DARK))
    S = w - 1.0
    body = h * 0.66
    m.box(0, 0, 0, w, 5.2, d, stone, "b")
    m.box(0, 5.2, 0, w - 0.3, 0.35, d - 0.3, STONE_LIGHT, "b")
    m.box(0, 5.5, 0, S, body - 5.5, d - 1.0, stone, "b")
    corners(m, w, d, 0, 5.2, tints[0])
    corners(m, S, d - 1.0, 5.6, body, tints[0])
    for turn, wide, deep in ((0, w, d), (np.pi, w, d), (np.pi / 2, d, w), (-np.pi / 2, d, w)):
        m.at(0, 0, 0, turn)
        z = deep / 2
        stones(m, wide - 1.4, 0.1, 5.1, z, seed + int((turn + 4) * 5), tints, [(-3.2, 3.2)] if turn == 0 else [], 0.32)
        if turn == 0:
            window(m, 0, 0.12, z - 0.05, 2.0, 2.9, WOOD, "shop", 1, False, across=3)
            for s in (-1, 1):
                window(m, s * 2.3, 0.9, z - 0.05, 1.5, 2.2, WOOD, "shop", 1)
                bracket(m, s * 1.3, 3.6, z, 0.8)
                lantern(m, s * 1.3, 3.6, z + 0.76, 1.4)
        else:
            for s in (-1, 1):
                window(m, s * wide * 0.22, 1.5, z, 1.2, 1.9, WOOD, "dim")
        z = deep / 2 - 0.5
        inner = wide - 1.0
        stones(m, inner - 1.3, 5.8, body - 0.2, z, seed + 9 + int((turn + 4) * 5), tints, [(-2.7, 2.7)], 0.5)
        y = 6.6
        while y + 2.9 < body - (5.4 if not crystal else 0.6):
            for s in (-1, 0, 1):
                window(m, s * inner * 0.23, y, z, 1.0, 1.75, WOOD_DARK, "pane" if rng.random() < 0.6 else "dim", 1)
            m.box(0, y + 2.45, z + 0.06, inner - 0.6, 0.16, 0.14, STONE_LIGHT, "k")
            y += 3.4
        if not crystal:
            clock(m, body - 2.9, z + 0.02, 1.7)
        banner(m, 0, 14.6 if h > 30 else 9, z + 0.14, 1.7, 5.2, spec["cloth"])
        for i in range(7):  # teeth round the top
            m.box(-inner / 2 + inner * (i + 0.5) / 7, body + 0.5, z + 0.28, inner / 7 * 0.62, 0.7, 0.36, STONE_LIGHT, "b")
        for i in range(9):
            m.box(-inner / 2 + inner * (i + 0.5) / 9, body - 0.35, z + 0.22, 0.3, 0.5, 0.44, STONE_DARK, "k")
    m.at()
    m.box(0, body, 0, S + 0.9, 0.5, d - 0.1, stone, "")
    for a in (-1, 1):
        for b in (-1, 1):
            turret(m, a * (S / 2 + 0.05), b * (d / 2 - 0.45), body - 1.6, body + 2.4, 1.0, stone, kind, STONE_DARK)
    r = S * 0.36
    neck = body + 3.4
    m.lathe([(r, body + 0.4), (r, neck)], stone, 12)
    low, light = ROOFS[kind]
    if crystal:
        m.lathe([(r + 0.5, neck), (r + 0.7, neck + 0.3), (r + 0.1, neck + 0.5), (0, neck + 0.5)], GOLD, 12)
        y = neck + 3.2
        for i in range(4):  # the four claws that hold it
            a = i / 4 * 2 * np.pi + 0.4
            s = np.array([np.sin(a), 0, np.cos(a)])
            for t0, t1 in zip(np.linspace(0, 1, 6), np.linspace(0, 1, 6)[1:]):
                p = [s * (r * (0.9 + 0.35 * np.sin(t * 2.6)) * (1 - 0.35 * t)) + (0, neck + 0.4 + 4.2 * t, 0) for t in (t0, t1)]
                m.tube(p[0], p[1], 0.22 * (1.1 - t0), 0.22 * (1.1 - t1), GOLD, 6, False)
        for i in range(6):  # and the crystal
            a, b = i / 6 * 2 * np.pi, (i + 1) / 6 * 2 * np.pi
            p, q = (np.sin(a) * 1.3, y, np.cos(a) * 1.3), (np.sin(b) * 1.3, y, np.cos(b) * 1.3)
            m.poly([p, q, (0, y + 3.0, 0)], "crystal_light" if i % 2 else "crystal")
            m.poly([q, p, (0, y - 2.0, 0)], "crystal" if i % 2 else "crystal_light")
    else:
        tall = h - neck
        for i in range(12):
            a, b = i / 12, (i + 1) / 12
            ra, rb = (r + 0.7) * (1 - a) ** 1.15, max((r + 0.7) * (1 - b) ** 1.15, 0.04)
            m.lathe([(ra * 0.9, neck + tall * a - 0.1), (ra, neck + tall * a - 0.05), (rb, neck + tall * b)], low if i % 2 else light, 12)
        finial(m, 0, h, 0, spec["cloth"])
    return m


def house(w, h, d, spec, seed):
    """A family house: stone below, timber above, a steep roof and a porch."""
    m = Model()
    wall, wood, kind = spec["wall"], spec.get("wood", WOOD), spec["tile"]
    W, D = w - 0.7, d - 0.9  # room for the eaves
    front = D / 2
    two = h > 7.6
    low = 3.0
    top = 5.75 if two else low
    warm = spec.get("warm")
    stone, tints = (WARM, (WARM_LIGHT, WARM_DARK)) if warm else (STONE, (STONE_LIGHT, STONE_DARK))
    m.box(0, 0, 0, W + 0.14, 0.4, D + 0.14, tints[1], "b")
    base = low if two else 1.15
    m.box(0, 0.4, 0, W, base - 0.4, D, stone, "b")
    m.box(0, base, 0, W + (0.24 if two else 0.0), top - base, D + (0.24 if two else 0.0), wall, "" if two else "b")
    corners(m, W, D, 0.4, base, tints[0])
    side = 1 if seed % 2 else -1
    px, gx = side * W * 0.2, -side * W * 0.25
    # Front: the porch, its door and the garden window.
    m.box(px, 0, front + 0.75, 2.4, 0.18, 1.5, STONE_LIGHT, "b")
    m.box(px, 0.18, front + 0.4, 2.0, 0.17, 0.8, STONE_LIGHT, "b")
    m.box(px, 0.36, front + 0.05, 1.45, 2.2, 0.14, wood, "k")
    m.box(px, 0.40, front + 0.09, 1.15, 2.05, 0.12, spec["door"], "k")
    for k in (0.75, 1.95):
        m.box(px, k, front + 0.16, 1.1, 0.09, 0.03, IRON, "k")
    window(m, px, 1.55, front + 0.12, 0.36, 0.36, wood, "pane", 1, False, 0.05, across=1)
    m.blob(px + 0.4, 1.35, front + 0.2, 0.05, GOLD, rows=4, cols=6)
    for a in (-1, 1):
        m.box(px + a * 1.05, 0.18, front + 1.15, 0.17, 2.45, 0.17, wood, "b")
        m.beam((px + a * 1.0, 2.05), (px + a * 0.5, 2.6), front + 1.12, 0.12, wood, 0.08)
    tiled(m, px - 1.2, px + 1.2, front - 0.1, front + 1.25, 2.62, 1.05, kind, "z", 0.2, 0.1)
    m.poly([(px - 1.2, 2.6, front + 1.25), (px + 1.2, 2.6, front + 1.25), (px, 3.65, front + 1.25)], wall)
    m.beam((px - 1.2, 2.66), (px + 1.2, 2.66), front + 1.25, 0.15, wood)
    m.beam((px, 2.7), (px, 3.5), front + 1.25, 0.12, wood, 0.07)
    lantern(m, px + 0.75, 2.6, front + 1.0, 1.0)
    window(m, gx, 1.25, front, W * 0.26, 1.35, wood, "pane", 2, True, shutters=spec.get("shutters"))
    flowers(m, gx, 0.92, front + 0.3, W * 0.26, seed)
    stones(m, W - 0.9, 0.45, base - 0.1, front, seed, tints, [(px - 0.9, px + 0.9), (gx - W * 0.13 - 0.7, gx + W * 0.13 + 0.7)], 0.45)
    for turn, wide, deep in ((np.pi, W, D / 2), (np.pi / 2, D, W / 2), (-np.pi / 2, D, W / 2)):
        m.at(0, 0, 0, turn)
        stones(m, wide - 0.9, 0.45, base - 0.1, deep, seed + int((turn + 4) * 9), tints, [(-wide * 0.24 - 0.8, -wide * 0.24 + 0.8), (wide * 0.24 - 0.8, wide * 0.24 + 0.8)] if two else [], 0.4)
        for i in (-1, 1):
            window(m, i * wide * 0.24, 1.25, deep, 1.0, 1.2, wood, "dim" if i > 0 else "pane")
        m.at()
    bays = max(3, int(round(W / 2.1)))
    if two:
        for turn, wide, deep in ((0, W + 0.24, D / 2 + 0.12), (np.pi, W + 0.24, D / 2 + 0.12), (np.pi / 2, D + 0.24, W / 2 + 0.12), (-np.pi / 2, D + 0.24, W / 2 + 0.12)):
            m.at(0, 0, 0, turn)
            n = bays if turn in (0, np.pi) else max(3, int(round(D / 2.2)))
            timbers(m, wide, low, top, deep, n, wood, seed + int((turn + 4) * 3), {i for i in range(n) if i % 2 == 0}, spec if turn == 0 else {"flowers": 0.0}, 0.85, 1.25, plain=turn != 0)
            m.at()
    else:
        for turn, wide, deep in ((0, W, D / 2), (np.pi, W, D / 2), (np.pi / 2, D, W / 2), (-np.pi / 2, D, W / 2)):
            m.at(0, 0, 0, turn)
            for y in (base + 0.08, top - 0.1):
                m.beam((-wide / 2, y), (wide / 2, y), deep, 0.2, wood, 0.07)
            for x in (-wide / 2 + 0.1, 0.0, wide / 2 - 0.1):
                m.beam((x, base), (x, top), deep, 0.18, wood, 0.06)
            m.at()
    along = spec.get("ridge", "x")
    span = W if along == "z" else D
    rise = float(np.clip(h - top + 0.7, 2.6, span * 0.58))
    grow = 0.24 if two else 0.0
    roof(m, W + grow, D + grow, top, rise, kind, along, wall, wood, 0.5)
    if along == "x":
        dormer(m, gx, top + rise * 0.28 + 0.1, D / 2 * 0.72 + 0.3, 1.7, D * 0.3, kind, wall, wood)
    chimney(m, -side * W * 0.28, -D * 0.2, top + rise * 0.2, top + rise + 0.5, seed)
    if spec.get("ivy"):
        ivy(m, -side * (W / 2 - 0.35), front + 0.12, 0.3, top - 0.3, seed, 0.4)
    if seed % 3 == 0:
        barrel(m, side * (W / 2 - 0.4), front + 0.4)
    return m


def tree(h, kind, seed):
    """Heaps of leaves on a bent trunk."""
    m = Model()
    rng = np.random.default_rng(seed)
    tints = {"rose": ("96586a", "b9808d", "a5697a"), "green": ("3a583a", "5d7a44", "496a3d")}[kind]
    bark, dark = "5b4034", "412d27"
    top = h * 0.46
    lean = rng.uniform(-0.2, 0.2, 2)
    mid = np.array([lean[0], top * 0.55, lean[1]])
    tip = np.array([lean[0] * 0.2, top, lean[1] * 0.2])
    m.tube((0, 0, 0), (0, 0.22, 0), 0.30, 0.19, bark, 8, False)
    m.tube((0, 0.22, 0), mid, 0.19, 0.15, bark, 8, False)
    m.tube(mid, tip, 0.15, 0.11, bark, 8, False)
    for i in range(4):  # roots
        a = i / 4 * 2 * np.pi + 0.3
        m.tube((0, 0.16, 0), (np.sin(a) * 0.5, -0.05, np.cos(a) * 0.5), 0.12, 0.05, dark, 5, False)
    r = h * 0.17
    spots = [(0, h - r * 1.1, 0, r), (0, h * 0.70, 0, r * 1.05)]
    for ring, (y, out, n) in enumerate(((0.56, 1.12, 6), (0.74, 0.82, 5))):
        for i in range(n):
            t = i / n * 2 * np.pi + ring * 0.5 + rng.uniform(-0.25, 0.25)
            spots.append((np.cos(t) * r * out, h * (y + rng.uniform(-0.04, 0.04)), np.sin(t) * r * out, r * rng.uniform(0.62, 0.84)))
    for i, (x, y, z, s) in enumerate(spots):
        if i > 1:
            m.tube(tip, (x, y, z), 0.07, 0.03, bark, 4, False)
        m.blob(x, y, z, s, tints[0], 0.82, 0.0, rows=6, cols=10)
        leaves(m, x, y, z, s, 0.82, 105, tints, rng, 0.185)
    return m


def look(wall, tile, **more):
    return {"wall": wall, "tile": tile, **more}


CITY = {
    "building-a": ((0.884, 1.293, 0.94), look(CREAM, "red", cloth="7a2a2c", board="3a2320", sign=(1, "cup"), goods=-1, shutters="6e2c2b", warm=True)),
    "building-c": ((0.884, 0.893, 1.09), look(SAND, "brown", cloth="7a3f2c", board="3a2320", sign=(1, "cup"), ridge="z", warm=True, ivy=-1)),
    "building-d": ((0.84, 1.293, 0.9), look(SAGE, "teal", cloth="2f5552", board="1f3230", sign=(-1, "star"), shutters="2f5552", ivy=1)),
    "building-e": ((1.64, 0.893, 1.008), look(DUSK, "navy", cloth="4a3468", board="241c38", sign=(-1, "moon"), goods=1, turret=1, wood=WOOD_DARK)),
    "building-g": ((0.97, 1.693, 0.922), look(CREAM, "teal", cloth="35583f", board="1f3428", sign=(1, "star"), shutters="35583f", ivy=-1, flowers=0.7)),
    "building-h": ((0.884, 1.293, 1.008), look(SAND, "navy", cloth="2f4468", board="1b2338", sign=(1, "star"), banner=-1, shutters="2f4468")),
    "building-i": ((1.24, 1.68, 1.302), look(CREAM, "navy", cloth="2c3654", board="1b2338", banner=-1, turret=1, wood=WOOD_DARK)),
    "building-j": ((2.084, 1.693, 1.34), look(CLAY, "navy", cloth="2c3654", board="241c22", turret=-1, banner=1, goods=1, shutters="2c3654", warm=True, flowers=0.7)),
    "building-k": ((2.084, 1.47, 0.942), look(OCHRE, "red", cloth="6e2c2b", board="3a2320", sign=(1, "hammer"), goods=-1, shutters="4e3326", ivy=1)),
    "building-l": ((1.37, 2.27, 1.402), look(ROSE, "grey", cloth="6e2c2b", board="2a2028", turret=1, banner=-1, shutters="41404e")),
    "building-n": ((2.32, 2.48, 1.82), look(CREAM, "navy", cloth="2c3654", board="1b2338", turret=1, banner=-1, wood=WOOD_DARK)),
}
# Ours alone: no Kenney model behind it (TownPlan's "guild" kit).
OWN = {"guild/guild": ((1.8, 1.62, 1.38), look(CREAM, "red", cloth="2c3654", board="1b2338", sign=(1, "star"), banner=-1, turret=-1, turret_tile="navy", goods=1, shutters="6e2c2b", warm=True, flowers=0.6))}
TOWERS = {"building-skyscraper-b": ((1.36, 4.48, 1.36), look(None, "navy", cloth="2c3654", crystal=True)),
          "building-skyscraper-d": ((1.28, 5.47, 1.388), look(None, "red", cloth="7a2a2c", warm=True))}
HOMES = {
    "a": (1.3, 0.834, 1.028), "c": (1.286, 1.034, 1.028), "d": (1.756, 1.238, 1.028), "e": (1.3, 1.138, 1.028), "h": (1.3, 0.738, 0.916),
    "i": (1.286, 0.738, 1.028), "j": (1.37, 1.038, 0.916), "k": (0.921, 1.15, 1.02), "l": (1.034, 1.049, 1.02), "o": (1.27, 1.138, 1.028),
    "p": (1.24, 0.918, 0.99), "q": (1.24, 0.918, 0.886), "r": (1.028, 1.141, 1.02)}
HOME_LOOKS = [
    look(CREAM, "navy", door="6e2c2b", shutters="2f4468"), look(SAND, "red", door="35583f", shutters="6e2c2b", warm=True, ivy=True), look(ROSE, "grey", door=WOOD_LIGHT, shutters="41404e"),
    look(CREAM, "teal", door="2f5552", shutters="2f5552", warm=True), look(SAGE, "brown", door="6e2c2b", shutters="5a3a2c", ivy=True), look(OCHRE, "red", door="2c3654", shutters="4e3326", warm=True),
    look(DUSK, "navy", door=WOOD_LIGHT, wood=WOOD_DARK, shutters="2c3654")]


def main():
    done = []
    for name, (size, spec) in CITY.items():
        done.append((name, shop(*(np.array(size) * UNIT), spec, 11 + len(done)).write(f"kenney_city_commercial/{name}.glb", UNIT)))
    for name, (size, spec) in TOWERS.items():
        done.append((name, tower(*(np.array(size) * UNIT), spec, 5).write(f"kenney_city_commercial/{name}.glb", UNIT)))
    for i, (key, size) in enumerate(HOMES.items()):
        w, h, d = np.array(size) * UNIT
        spec = dict(HOME_LOOKS[i % len(HOME_LOOKS)])
        if w < d + 0.6:
            spec["ridge"] = "z"
        done.append(("type-" + key, house(w, h, d, spec, i + 1).write(f"kenney_city_suburban/building-type-{key}.glb", UNIT)))
    for name, h, kind in (("tree-large", 0.767, "rose"), ("tree-small", 0.567, "green")):
        done.append((name, tree(h * UNIT, kind, 3).write(f"kenney_city_suburban/{name}.glb", UNIT)))
    for name, (size, spec) in OWN.items():
        done.append((name, shop(*(np.array(size) * UNIT), spec, 24).write(f"{name}.glb", UNIT)))
    import props
    import boats
    import wild
    import works
    done += props.build() + works.build() + boats.build() + wild.build()
    save_pictures()
    for name, (triangles, low, high) in done:
        print(f"{name:24} {triangles:6} triangles  {low} .. {high}")


if __name__ == "__main__":
    main()
