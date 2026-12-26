"""Builds what's in the Crystal Mine and the Guild's room: monsters, crystals,
chests, swords, potions, loot, timber and rails.

    python3 tools/town/mine.py     needs numpy and pillow

Writes assets/models/drawn/mine/*.glb and the shared mine.png, with
mine_glow.png for the parts that shine (scripts/dungeon/mine_kit.gd).
"""
import numpy as np
from PIL import Image

import kit
from buildings import GOLD, IRON, STONE, STONE_DARK, STONE_LIGHT, WOOD, WOOD_DARK, WOOD_LIGHT, lantern
from kit import FOLDER, SLOTS, Model, rgb, write_parts

CRYSTAL = ("4fb8dc", "8fe0f2", "2f86b8", "c8f4fb")
VIOLET = ("8a62d8", "b896f0", "6040a8", "dccbfb")
AMBER = ("e08a2c", "f8c05c", "b8601c", "fde6a8")
ROCK = ("5a5470", "766f8c", "423d58", "332f46")
STEEL, STEEL_LIGHT, STEEL_DARK = "9aa6b8", "d3dce6", "5c6880"
GLOW = {CRYSTAL[0]: 0.45, CRYSTAL[1]: 0.7, CRYSTAL[2]: 0.3, CRYSTAL[3]: 0.9, VIOLET[0]: 0.45, VIOLET[1]: 0.7, VIOLET[2]: 0.3, VIOLET[3]: 0.9,
        AMBER[0]: 0.5, AMBER[1]: 0.75, AMBER[2]: 0.35, AMBER[3]: 0.95, "lamp": 1.0}


def save_pictures():
    day = np.zeros((4, SLOTS, 3), np.uint8)
    glow = np.zeros((4, SLOTS, 3), np.uint8)
    for i, tint in enumerate(kit._slots):
        day[:, i] = rgb(kit.NAMED.get(tint, tint))
        if tint in GLOW:
            glow[:, i] = np.array(rgb(kit.NAMED.get(tint, tint))) * GLOW[tint]
    Image.fromarray(day).save(FOLDER / "mine.png")
    Image.fromarray(glow).save(FOLDER / "mine_glow.png")


def write(name, *parts):
    """parts: Models, or (name, Model, where)."""
    parts = [p if isinstance(p, tuple) else (name, p, (0, 0, 0)) for p in parts]
    return name, write_parts("mine/%s.glb" % name, parts, 1.0, True, "mine.png")


def frame_of(way):
    way = np.asarray(way, float) / np.linalg.norm(way)
    side = np.cross(way, (0, 0, 1) if abs(way[2]) < 0.9 else (1, 0, 0))
    side /= np.linalg.norm(side)
    return way, side, np.cross(way, side)


def gem(m, base, way, r, long, tints, sides=6, spin=0.0, both=False):
    """A crystal: flat faces, a point at the end (and at the start, if both)."""
    way, side, up = frame_of(way)
    base = np.asarray(base, float)
    t = np.arange(sides) / sides * 2 * np.pi + spin
    ring = np.cos(t)[:, None] * side + np.sin(t)[:, None] * up
    low = base + ring * r * (1.0 if both else 0.8) + way * (long * 0.3 if both else 0)
    high = base + ring * r + way * long * 0.7
    tip = base + way * long
    for i in range(sides):
        j = (i + 1) % sides
        c = tints[(0, 1, 2)[i % 3]]
        m.poly([low[i], low[j], high[j], high[i]], c)
        m.poly([high[i], high[j], tip], tints[(1, 3, 0)[i % 3]])
        if both:
            m.poly([low[j], low[i], base], tints[(2, 0, 2)[i % 3]])


def boulder(m, x, y, z, w, h, d, seed, tints=ROCK, rows=6, cols=8, rough=0.16):
    """A chunk of rock: flat faces, lighter on top. Middle at x, y, z."""
    rng = np.random.default_rng(seed)
    rings = []
    for i in range(rows):
        v = -np.pi / 2 + np.pi * i / (rows - 1)
        turn = rng.uniform(-0.25, 0.25)
        ring = []
        for j in range(cols):
            u = -(j / cols * 2 * np.pi + turn)
            k = 1 + rng.uniform(-rough, rough) if 0 < i < rows - 1 else 1
            c = np.sign(np.cos(v)) * abs(np.cos(v)) ** 0.6
            ring.append((x + np.cos(u) * c * w / 2 * k, y + np.sign(np.sin(v)) * abs(np.sin(v)) ** 0.8 * h / 2 * (1 + (k - 1) * 0.6), z + np.sin(u) * c * d / 2 * k))
        rings.append(ring)
    pick = rng.integers(0, 3, (rows, cols))

    def tint(i, j):
        if i >= rows - 2:
            return tints[1]
        if i == 0:
            return tints[3]
        return tints[1] if i == rows - 3 and pick[i, j] == 0 else (tints[2] if pick[i, j] == 1 else tints[0])
    m.shell(rings, tint, True, False)


def cluster(seed, n, size, tints, rock=True):
    m = Model()
    rng = np.random.default_rng(seed)
    if rock:
        boulder(m, 0, 0.02 * size, 0, 1.25 * size, 0.5 * size, 1.05 * size, seed)
    for i in range(n):
        a = i / n * 2 * np.pi + rng.uniform(-0.3, 0.3)
        lean = 0.12 if i == 0 else rng.uniform(0.3, 0.75)
        long = size * (1.45 if i == 0 else rng.uniform(0.6, 1.1))
        way = (np.sin(a) * lean, 1.0, np.cos(a) * lean)
        out = 0.0 if i == 0 else rng.uniform(0.18, 0.36) * size
        gem(m, (np.sin(a) * out, 0.05 * size, np.cos(a) * out), way, size * (0.2 if i == 0 else rng.uniform(0.09, 0.15)), long, tints, 6, rng.uniform(0, 1))
    return m


def vein(kind):
    m = Model()
    boulder(m, 0, 0.42, 0, 1.35, 1.05, 1.1, 5 if kind == "crystal" else 9)
    boulder(m, 0.55, 0.2, 0.25, 0.7, 0.55, 0.6, 6)
    rng = np.random.default_rng(4)
    if kind == "crystal":
        for i, (x, y, z, r, l) in enumerate([(0.0, 0.75, 0.15, 0.16, 0.85), (-0.35, 0.6, 0.3, 0.11, 0.6), (0.38, 0.6, 0.3, 0.12, 0.62), (0.1, 0.45, 0.45, 0.09, 0.45), (-0.2, 0.75, -0.2, 0.1, 0.55)]):
            gem(m, (x, y, z), (x * 1.1, 0.9, z * 0.9 + 0.05), r, l, CRYSTAL, 6, i)
    else:
        for i in range(13):
            a, v = rng.uniform(-1.6, 1.6), rng.uniform(0.0, 1.1)
            p = np.array([np.sin(a) * np.cos(v) * 0.64, 0.42 + np.sin(v) * 0.52, np.cos(a) * np.cos(v) * 0.52])
            s = rng.uniform(0.09, 0.17)
            boulder(m, *p, s * 1.6, s * 1.3, s * 1.6, 40 + i, ("c07a3c", "eab06a", "9a5628", "7a4020"), 4, 6, 0.1)
    return m


# ------------------------------------------------------------------ monsters

def eye(m, x, y, z, w, h, iris, turn=0.0, white=True):
    """A drawn eye on the front (+z)."""
    keep = m.place.copy()
    m.place = m.place @ np.array([[np.cos(turn), 0, np.sin(turn), x], [0, 1, 0, y], [-np.sin(turn), 0, np.cos(turn), z], [0, 0, 0, 1.0]])
    oval = lambda cx, cy, a, b, dz, c: m.poly([(cx + np.cos(t) * a, cy + np.sin(t) * b, dz) for t in np.linspace(0, 2 * np.pi, 13)[:-1]], c)
    oval(0, 0, w, h, 0.0, "1c1a2c")
    if white:
        oval(0, -0.05 * h, w * 0.78, h * 0.8, 0.004, iris)
        oval(0, -0.05 * h, w * 0.4, h * 0.5, 0.008, "1c1a2c")
        oval(-w * 0.28, h * 0.38, w * 0.3, h * 0.24, 0.012, "ffffff")
    m.place = keep


def slime():
    m = Model()
    body, light, dark = "43b7b0", "8ae6d6", "2b8690"
    prof = [(0.0, 0.0), (0.52, 0.02), (0.60, 0.12), (0.585, 0.28), (0.50, 0.46), (0.36, 0.62), (0.2, 0.72), (0.0, 0.76)]
    s = np.array(prof)
    n = 18
    t = -np.arange(n) / n * 2 * np.pi
    rings = [[(np.sin(a) * r, y, np.cos(a) * r) for a in t] for r, y in s]
    m.shell(rings, lambda i, j: dark if i < 2 else (light if i >= 5 or (i == 4 and j % 9 in (1, 2)) else body), True, True)
    for x in (-0.19, 0.19):
        eye(m, x, 0.34, 0.575, 0.085, 0.125, "f0b040", x * 1.1)
    m.poly([(-0.06, 0.2, 0.612), (0.0, 0.165, 0.615), (0.06, 0.2, 0.612), (0.0, 0.185, 0.616)], "1c1a2c")
    for x in (-0.32, 0.32):  # cheeks
        m.poly([(x + np.cos(a) * 0.05, 0.22 + np.sin(a) * 0.03, 0.535) for a in np.linspace(0, 2 * np.pi, 9)[:-1]], "e58a9a")
    for x, z, r, l, w in ((0, -0.05, 0.1, 0.48, (0, 1, -0.05)), (-0.17, -0.02, 0.07, 0.32, (-0.6, 1, 0)), (0.18, -0.05, 0.075, 0.34, (0.6, 1, -0.1)), (0.02, -0.25, 0.07, 0.32, (0, 1, -0.7))):
        gem(m, (x, 0.6, z), w, r, l, CRYSTAL)
    return m


def bat():
    fur, light, dark = "5b4a78", "7d6aa0", "3c3056"
    m = Model()
    m.blob(0, 0, 0, 0.23, fur, 0.95, 0.0, rows=8, cols=12)
    m.blob(0, -0.06, 0.085, 0.165, "b7a6cf", 0.95, rows=7, cols=10)
    for x in (-1, 1):
        base = np.array([x * 0.11, 0.17, 0.0])
        for tint, k, dz in ((fur, 1.0, 0.0), ("e08a9c", 0.6, 0.012)):
            tri = [base + (-0.075 * k, 0, dz), base + (0.075 * k, 0, dz), base + (x * 0.07, 0.25 * k, dz)]
            m.poly(tri, tint)
            m.poly(tri[::-1], dark)
        eye(m, x * 0.085, 0.045, 0.222, 0.058, 0.075, "f05a6a", x * 0.35)
        m.poly([(x * 0.045 - 0.017, -0.055, 0.245), (x * 0.045, -0.105, 0.245), (x * 0.045 + 0.017, -0.055, 0.245)], "ffffff")
        m.poly([(x * 0.07 - 0.02, -0.2, 0.05), (x * 0.07, -0.3, 0.07), (x * 0.07 + 0.02, -0.2, 0.05)], dark)
    gem(m, (0, 0.19, 0.05), (0, 1, -0.2), 0.04, 0.17, VIOLET)
    wings = []
    for x in (-1, 1):
        w = Model()
        bones = [(0.0, 0.05), (0.32, 0.26), (0.72, 0.18)]
        low = [(0.70, -0.14), (0.52, -0.04), (0.42, -0.24), (0.27, -0.09), (0.16, -0.22), (0.0, -0.09)]
        fan = [(0.32, 0.26), (0.72, 0.18)] + low + [(0.0, 0.05)]
        for i in range(1, len(fan) - 1):
            tri = [(x * p[0], p[1], -0.04 * p[0]) for p in (fan[0], fan[i], fan[i + 1])]
            c = (light, fur)[i % 2]
            w.poly(tri, c)
            w.poly(tri[::-1], c)
        for p, q in list(zip(bones, bones[1:])) + [((0.32, 0.26), (0.42, -0.22)), ((0.32, 0.26), (0.16, -0.2)), ((0.72, 0.18), (0.70, -0.13))]:
            w.tube((x * p[0], p[1], -0.04 * p[0]), (x * q[0], q[1], -0.04 * q[0]), 0.018, 0.01, dark, 5)
        gem(w, (x * 0.32, 0.25, -0.01), (x * 0.1, 1, 0), 0.022, 0.1, VIOLET, 5)
        # Written half turned, so +x here is the wing on the other side.
        wings.append(("WingR" if x < 0 else "WingL", w, (-x * 0.17, 0.03, 0.0)))
    return [("Body", m, (0, 0, 0))] + wings


def golem():
    """About 3 m tall; each limb hangs from its own joint."""
    body = Model()
    boulder(body, 0, 0.62, 0, 1.75, 1.25, 1.15, 21, cols=9)
    boulder(body, 0, -0.1, 0, 1.0, 0.75, 0.8, 22)
    for x in (-1, 1):
        boulder(body, x * 0.78, 1.0, -0.02, 0.72, 0.62, 0.72, 23 + x)
    gem(body, (0, 0.55, 0.42), (0, 0, 1), 0.24, 0.3, AMBER, 6, 0.52)
    for i, (x, y) in enumerate(((-0.3, 0.75), (0.33, 0.42), (-0.24, 0.3), (0.28, 0.86))):  # cracks of light
        body.poly([(x, y + 0.13, 0.585), (x - 0.035, y, 0.585), (x + 0.02, y - 0.12, 0.585), (x + 0.04, y + 0.02, 0.585)], AMBER[0])
    rng = np.random.default_rng(3)
    for i, (x, y, z, r, l) in enumerate([(0, 1.0, -0.4, 0.2, 1.15), (-0.4, 0.95, -0.35, 0.16, 0.9), (0.42, 0.95, -0.35, 0.17, 0.95), (-0.15, 0.55, -0.5, 0.15, 0.8), (0.3, 0.5, -0.5, 0.13, 0.7),
                                         (-0.86, 1.2, -0.05, 0.12, 0.6), (0.88, 1.2, -0.02, 0.13, 0.62), (-1.0, 1.1, 0.1, 0.09, 0.4), (0.72, 1.24, 0.12, 0.08, 0.36)]):
        gem(body, (x, y, z), (x * 0.7, 1.0, z * 1.6), r, l, CRYSTAL, 6, i * 0.7)
    head = Model()
    boulder(head, 0, 0.22, 0.08, 0.72, 0.56, 0.62, 31)
    head.sweep([(0.38, 0.32), (0.47, 0.25), (0.38, 0.2), (0.2, 0.3)], -0.33, 0.33, ROCK[3])  # the brow
    for x in (-1, 1):
        head.poly([(x * 0.16 - 0.1, 0.19 if x > 0 else 0.14, 0.425), (x * 0.16 + 0.1, 0.14 if x > 0 else 0.19, 0.425), (x * 0.16 + 0.08, 0.06, 0.425), (x * 0.16 - 0.08, 0.06, 0.425)][::-1], AMBER[3])
        gem(head, (x * 0.24, 0.4, 0), (x * 0.7, 1, -0.2), 0.08, 0.42, CRYSTAL)
    gem(head, (0, 0.44, 0.05), (0, 1, -0.25), 0.1, 0.5, CRYSTAL)
    out = [("Body", body, (0, 1.25, 0)), ("Head", head, (0, 2.45, -0.18))]
    for x in (-1, 1):
        arm = Model()
        boulder(arm, x * 0.12, -0.28, 0, 0.5, 0.72, 0.52, 41 + x)
        boulder(arm, x * 0.16, -0.92, 0.06, 0.66, 0.9, 0.66, 44 + x)
        boulder(arm, x * 0.14, -1.45, 0.12, 0.74, 0.5, 0.74, 47 + x)
        for i in range(3):
            gem(arm, (x * (0.4 - 0.05 * i), -0.6 - 0.28 * i, 0.0), (x * 1.0, 0.55, -0.15 + 0.1 * i), 0.09, 0.42 - 0.07 * i, CRYSTAL)
        out.append(("ArmR" if x < 0 else "ArmL", arm, (-x * 0.95, 2.2, 0)))
        leg = Model()
        boulder(leg, 0, -0.3, 0, 0.55, 0.65, 0.55, 51 + x)
        boulder(leg, 0, -0.8, -0.06 + 0.12, 0.7, 0.45, 0.85, 54 + x)
        out.append(("LegR" if x < 0 else "LegL", leg, (-x * 0.4, 1.0, 0)))
    return out


# --------------------------------------------------------------------- items

def blade(m, y0, y1, wide, tints, tip=0.16, thick=0.018, flare=1.0):
    """A blade standing up, flat faces either side of the middle ridge."""
    edge = lambda s, y, k: (s * wide / 2 * k, y, 0)
    rows = [(y0, 1.0), (y0 + (y1 - y0) * 0.55, 0.86), (y1 - tip, 0.92 * flare)]
    for front in (1, -1):
        for s in (-1, 1):
            c = tints[0] if s * front > 0 else tints[1]
            for (a, ka), (b, kb) in zip(rows, rows[1:]):
                q = [(0, a, front * thick), edge(s, a, ka), edge(s, b, kb), (0, b, front * thick)]
                m.poly(q if s * front > 0 else q[::-1], c)
            t = [(0, rows[-1][0], front * thick), edge(s, rows[-1][0], rows[-1][1]), (0, y1, 0)]
            m.poly(t if s * front > 0 else t[::-1], tints[2] if s * front > 0 else tints[1])


def sword(kind):
    """Held at the origin, blade up."""
    m = Model()
    wrap = {"iron": WOOD, "steel": "7a2a2c", "crystal": "2c3654", "golemheart": "3a2030"}[kind]
    metal = IRON if kind == "iron" else (GOLD if kind != "crystal" else STEEL)
    m.tube((0, -0.11, 0), (0, 0.10, 0), 0.017, 0.019, wrap, 8)
    for i in range(4):
        m.lathe([(0.019, -0.085 + i * 0.048), (0.023, -0.078 + i * 0.048), (0.019, -0.071 + i * 0.048)], metal, 8)
    if kind == "iron":
        m.blob(0, -0.13, 0, 0.028, metal, rows=5, cols=8)
        m.box(0, 0.10, 0, 0.2, 0.03, 0.045, metal)
        blade(m, 0.13, 0.92, 0.062, (STEEL, STEEL_DARK, STEEL_LIGHT))
    elif kind == "steel":
        m.blob(0, -0.135, 0, 0.032, "7a2a2c", rows=5, cols=8)
        for s in (-1, 1):
            m.tube((0, 0.115, 0), (s * 0.13, 0.15, 0), 0.02, 0.013, metal, 6)
            m.blob(s * 0.135, 0.155, 0, 0.022, metal, rows=4, cols=6)
        blade(m, 0.13, 1.02, 0.072, (STEEL_LIGHT, STEEL, "f2f6fa"), 0.2)
        m.box(0, 0.16, 0, 0.012, 0.52, 0.045, GOLD)
    elif kind == "crystal":
        gem(m, (0, -0.18, 0), (0, 1, 0), 0.032, 0.09, CRYSTAL, 6, both=True)
        for s in (-1, 1):
            gem(m, (s * 0.02, 0.115, 0), (s, 0.45, 0), 0.026, 0.17, CRYSTAL)
        blade(m, 0.13, 1.08, 0.088, (CRYSTAL[1], CRYSTAL[0], CRYSTAL[3]), 0.24, 0.024, 1.08)
        gem(m, (0, 0.16, 0.0), (0, 1, 0), 0.02, 0.4, (CRYSTAL[3],) * 4, 6)
    else:
        gem(m, (0, -0.2, 0), (0, 1, 0), 0.036, 0.1, AMBER, 6, both=True)
        for s in (-1, 1):
            m.tube((0, 0.11, 0), (s * 0.12, 0.13, 0), 0.026, 0.018, metal, 6)
            m.tube((s * 0.12, 0.13, 0), (s * 0.17, 0.23, 0), 0.018, 0.004, metal, 6)
        gem(m, (0, 0.13, -0.05), (0, 0, 1), 0.04, 0.1, AMBER, 6, 0.5, True)
        blade(m, 0.14, 1.2, 0.115, ("4a4460", "2e2a40", "6a6284"), 0.28, 0.026, 1.12)
        for f in (1, -1):  # the heart's light down the middle
            z = f * 0.029
            q = [(-0.012, 0.2, z), (0.012, 0.2, z), (0.016, 0.8, z), (0, 1.02, f * 0.02), (-0.016, 0.8, z)]
            m.poly(q if f > 0 else q[::-1], AMBER[1])
    return m


def potion(tint, light, seed):
    m = Model()
    m.lathe([(0.0, 0.0), (0.05, 0.004), (0.072, 0.045), (0.062, 0.085), (0.026, 0.115)], tint, 10)
    m.lathe([(0.0625, 0.082), (0.0265, 0.1155), (0.024, 0.15), (0.032, 0.153), (0.032, 0.163), (0.0, 0.165)], "c9dbe4", 10)
    m.tube((0, 0.16, 0), (0, 0.19, 0), 0.02, 0.024, WOOD_LIGHT, 8)
    m.poly([(-0.035, 0.035, 0.066), (-0.018, 0.035, 0.072), (-0.022, 0.075, 0.066), (-0.035, 0.068, 0.06)], light)
    m.lathe([(0.027, 0.112), (0.033, 0.118), (0.027, 0.124)], GOLD, 8)
    return m


def coin():
    m = Model()
    m.tube((0, 0.06, -0.008), (0, 0.06, 0.008), 0.06, 0.06, "b98a2c", 16)
    for f in (1, -1):
        c = [(np.cos(t) * 0.047, 0.06 + np.sin(t) * 0.047, f * 0.0095) for t in np.linspace(0, 2 * np.pi, 15)[:-1]]
        m.poly(c if f > 0 else c[::-1], "f2cc5a")
        d = [(0, 0.09, f * 0.011), (-0.02, 0.06, f * 0.011), (0, 0.03, f * 0.011), (0.02, 0.06, f * 0.011)]
        m.poly(d if f > 0 else d[::-1], "b98a2c")
    return m


def loot(kind):
    m = Model()
    if kind == "crystal":
        gem(m, (-0.01, 0, 0), (0.1, 1, 0), 0.04, 0.2, CRYSTAL)
        gem(m, (0.04, 0, 0.01), (0.5, 1, 0.1), 0.026, 0.12, CRYSTAL)
        gem(m, (-0.045, 0, 0.0), (-0.5, 1, 0.1), 0.024, 0.11, CRYSTAL)
    elif kind == "ore":
        boulder(m, 0, 0.055, 0, 0.17, 0.12, 0.14, 3)
        for i, p in enumerate(((0.02, 0.09, 0.05), (-0.05, 0.07, 0.045), (0.06, 0.05, 0.03), (-0.01, 0.04, 0.065))):
            boulder(m, *p, 0.05, 0.04, 0.04, 60 + i, ("c07a3c", "eab06a", "9a5628", "7a4020"), 4, 6)
    elif kind == "gel":
        m.lathe([(0.0, 0), (0.075, 0.003), (0.085, 0.03), (0.06, 0.07), (0.0, 0.095)], "43b7b0", 12)
        m.blob(-0.025, 0.07, 0.03, 0.016, "d6fbf2", rows=4, cols=6)
    elif kind == "wing":
        w = bat()[2][1]
        m.points = [p * 0.3 + (0.1, 0.07, 0) for p in w.points]
        m.normals, m.us, m.faces, m.count = w.normals, w.us, w.faces, w.count
    elif kind == "heart":
        gem(m, (0, 0, 0), (0, 1, 0), 0.08, 0.24, AMBER, 6, 0, True)
        for i in range(4):
            a = i * np.pi / 2 + 0.4
            boulder(m, np.sin(a) * 0.075, 0.09, np.cos(a) * 0.075, 0.07, 0.1, 0.07, 70 + i)
    else:  # scroll
        m.tube((-0.11, 0.035, 0), (0.11, 0.035, 0), 0.034, 0.034, "eadcb8", 10)
        for s in (-1, 1):
            m.tube((s * 0.11, 0.035, 0), (s * 0.135, 0.035, 0), 0.02, 0.016, WOOD, 8)
        m.tube((-0.02, 0.035, 0), (0.02, 0.035, 0), 0.0365, 0.0365, "7a2a2c", 10, False)
        m.blob(0, 0.035, 0.036, 0.014, GOLD, rows=4, cols=6)
    return m


# ------------------------------------------------------------- mine and Guild

def chest(rich):
    wood, band = ("5a2f3a", GOLD) if rich else (WOOD_LIGHT, IRON)
    m = Model()
    W, D, H = 1.1, 0.7, 0.48
    for s in (-1, 1):  # four walls and a floor, so it's hollow when it opens
        m.box(0, 0.05, s * (D / 2 - 0.04), W, H - 0.05, 0.08, wood)
        m.box(s * (W / 2 - 0.04), 0.05, 0, 0.08, H - 0.05, D - 0.16, wood)
        for f in (-1, 1):
            m.box(s * 0.36, 0.03, f * (D / 2 + 0.012), 0.1, H - 0.03, 0.03, band)
            m.box(s * (W / 2 - 0.05), 0.0, f * (D / 2 - 0.05), 0.14, H, 0.14, band, "t")
    m.box(0, 0.05, 0, W - 0.1, 0.05, D - 0.1, WOOD_DARK)
    m.box(0, 0.1, 0, W - 0.18, 0.2, D - 0.18, "e0b23c", "b")  # what's in it, till you take it
    lid = Model()
    arc = [(np.cos(t) * D / 2 + D / 2, np.sin(t) * 0.27) for t in np.linspace(0, np.pi, 8)]
    lid.sweep(arc, -W / 2, W / 2, wood, WOOD_DARK)
    for x in (-0.36, 0.36):
        lid.sweep([((z - D / 2) * 1.05 + D / 2, y * 1.07 + 0.002) for z, y in arc], x - 0.05, x + 0.05, band)
    lid.box(0, -0.12, D + 0.02, 0.18, 0.22, 0.05, GOLD)
    lid.poly([(0.025, 0.0, D + 0.047), (0, 0.03, D + 0.047), (-0.025, 0.0, D + 0.047), (0, -0.07, D + 0.047)], "1c1a2c")
    if rich:
        gem(lid, (0, 0.24, D / 2), (0, 1, 0), 0.07, 0.16, AMBER)
    return [("Body", m, (0, 0, 0)), ("Lid", lid, (0, H, D / 2))]  # hinged at the back, once it's turned


def timber(wide=4.4, high=3.5):
    """An arch of beams across a tunnel, with a lantern."""
    m = Model()
    for s in (-1, 1):
        m.box(s * wide / 2, -0.5, 0, 0.3, high + 0.5, 0.32, WOOD, "b")
        m.box(s * wide / 2, 0.02, 0, 0.42, 0.22, 0.44, STONE_DARK, "b")
        m.tube((s * (wide / 2 - 0.1), high - 0.95, 0), (s * (wide / 2 - 0.95), high - 0.05, 0), 0.1, 0.1, WOOD_LIGHT, 6)
        m.box(s * wide / 2, high - 0.3, 0, 0.34, 0.1, 0.36, IRON)
    m.box(0, high, 0, wide + 0.9, 0.34, 0.36, WOOD_LIGHT)
    lantern(m, 0.7, high, 0, 1.6)
    return m


def cart():
    m = Model()
    W, D = 1.0, 1.5
    lo, hi = 0.42, 1.05
    low = [(-W / 2 + 0.08, lo, D / 2 - 0.15), (W / 2 - 0.08, lo, D / 2 - 0.15), (W / 2 - 0.08, lo, -D / 2 + 0.15), (-W / 2 + 0.08, lo, -D / 2 + 0.15)]
    high = [(-W / 2, hi, D / 2), (W / 2, hi, D / 2), (W / 2, hi, -D / 2), (-W / 2, hi, -D / 2)]
    for i in range(4):
        j = (i + 1) % 4
        m.poly([low[i], low[j], high[j], high[i]], (STEEL_DARK, "4c566c")[i % 2])
        m.tube(high[i], high[j], 0.035, 0.035, IRON, 6)
        m.tube(low[i], high[i], 0.03, 0.03, IRON, 6)
    m.poly(low[::-1], IRON)
    boulder(m, 0, 0.95, 0, 0.9, 0.5, 1.35, 12)
    for i, (x, z, l) in enumerate(((0.05, 0.1, 0.55), (-0.22, -0.3, 0.42), (0.25, -0.2, 0.45), (-0.2, 0.42, 0.36), (0.2, 0.45, 0.35))):
        gem(m, (x, 1.05, z), (x, 1, z * 0.6), 0.1, l, CRYSTAL, 6, i)
    for x in (-1, 1):
        for z in (-0.42, 0.42):
            m.tube((x * 0.38, 0.24, z), (x * 0.47, 0.24, z), 0.17, 0.17, IRON, 12)
            m.tube((x * 0.47, 0.24, z), (x * 0.49, 0.24, z), 0.06, 0.05, GOLD, 8)
    m.box(0, 0.32, 0, 0.5, 0.1, 1.2, WOOD)
    return m


def rails(long=2.0):
    m = Model()
    for x in (-0.42, 0.42):
        m.box(x, 0.06, 0, 0.06, 0.07, long, STEEL_DARK, "b", STEEL)
    for i in range(3):
        m.box(0, 0.0, (i - 1) * long / 3, 1.25, 0.07, 0.2, (WOOD, WOOD_LIGHT, WOOD)[i], "b")
    return m


def lift():
    """The cage: open at the front, its middle at the origin."""
    m = Model()
    s, h = 1.15, 2.9
    m.box(0, 0.0, 0, 2 * s + 0.2, 0.1, 2 * s + 0.2, WOOD_LIGHT)
    m.box(0, h, 0, 2 * s + 0.3, 0.16, 2 * s + 0.3, WOOD)
    for x in (-s, s):
        for z in (-s, s):
            m.box(x, 0.1, z, 0.14, h - 0.1, 0.14, IRON)
    for i in range(7):  # bars at the back and sides
        t = -s + 2 * s * (i + 1) / 8
        for a, b in (((t, 0.1, -s), (t, h, -s)), ((-s, 0.1, t), (-s, h, t)), ((s, 0.1, t), (s, h, t))):
            m.tube(a, b, 0.022, 0.022, IRON, 5, False)
    for y in (1.0, 2.0):
        for a, b in (((-s, y, -s), (s, y, -s)), ((-s, y, -s), (-s, y, s)), ((s, y, -s), (s, y, s))):
            m.tube(a, b, 0.035, 0.035, GOLD, 5, False)
    m.lathe([(0.0, h + 0.1), (0.5, h + 0.16), (0.36, h + 0.42), (0.0, h + 0.5)], IRON, 10)
    lantern(m, 0, h, 0, 1.4)
    return m


def anvil():
    m = Model()
    m.lathe([(0.0, 0), (0.30, 0), (0.27, 0.42), (0.0, 0.44)], WOOD, 10)
    m.lathe([(0.29, 0.1), (0.31, 0.1), (0.31, 0.16), (0.29, 0.16)], IRON, 10)
    m.box(0, 0.42, 0, 0.44, 0.08, 0.26, IRON)
    m.box(0, 0.50, 0, 0.24, 0.12, 0.18, IRON)
    m.box(0, 0.62, 0, 0.52, 0.16, 0.24, STEEL_DARK, "", STEEL)
    m.tube((-0.26, 0.71, 0), (-0.54, 0.75, 0), 0.075, 0.01, STEEL_DARK, 8)
    m.tube((0.02, 0.80, 0.02), (0.36, 0.83, 0.10), 0.018, 0.018, WOOD_LIGHT, 6)
    m.box(0.0, 0.78, 0.02, 0.09, 0.09, 0.2, STEEL)
    return m


def forge():
    m = Model()
    m.box(0, 0, 0, 1.7, 0.85, 1.1, STONE, "b", STONE_LIGHT)
    m.box(0, 0.85, 0, 1.2, 0.04, 0.75, AMBER[0])
    rng = np.random.default_rng(8)
    for i in range(12):
        x, z = rng.uniform(-0.5, 0.5), rng.uniform(-0.28, 0.28)
        boulder(m, x, 0.9, z, 0.2, 0.14, 0.18, 80 + i, (AMBER[2], AMBER[1], "4a2c28", "33211f") if i % 2 else ("3a3038", "4c4048", "2a242c", "201c22"), 4, 6)
    for x in (-0.75, 0.75):
        m.box(x, 0.85, -0.45, 0.16, 1.1, 0.16, STONE_DARK)
        m.box(x, 0.85, 0.45, 0.16, 1.1, 0.16, STONE_DARK)
    hood = [[(-0.92, 1.95, 0.6), (0.92, 1.95, 0.6), (0.92, 1.95, -0.6), (-0.92, 1.95, -0.6)], [(-0.35, 2.75, 0.3), (0.35, 2.75, 0.3), (0.35, 2.75, -0.3), (-0.35, 2.75, -0.3)]]
    for i in range(4):
        j = (i + 1) % 4
        m.poly([hood[0][i], hood[0][j], hood[1][j], hood[1][i]], (STONE, STONE_DARK)[i % 2])
        m.poly([hood[0][j], hood[0][i], hood[1][i], hood[1][j]], "2a242c")
    m.box(0, 1.9, 0, 1.95, 0.1, 1.3, IRON, "")
    m.box(0, 2.7, 0, 0.72, 0.42, 0.62, STONE_DARK, "b")
    for x in (-0.45, 0.1, 0.5):
        m.box(x, 0.2, 0.55, 0.34, 0.22, 0.03, STONE_LIGHT, "k")
    return m


def board():
    """The quest board: stands against a wall."""
    m = Model()
    for x in (-0.95, 0.95):
        m.box(x, 0, 0, 0.12, 2.2, 0.12, WOOD)
        m.blob(x, 2.24, 0, 0.08, GOLD, rows=5, cols=7)
    m.box(0, 0.85, 0, 1.8, 1.15, 0.06, "a07a4a")
    for y in (0.78, 1.98):
        m.box(0, y, 0.02, 2.0, 0.1, 0.12, WOOD_LIGHT)
    rng = np.random.default_rng(6)
    for i, (x, y, w, h) in enumerate(((-0.62, 1.55, 0.4, 0.5), (-0.1, 1.62, 0.42, 0.42), (0.5, 1.5, 0.46, 0.6), (-0.55, 1.05, 0.44, 0.34), (0.02, 1.12, 0.4, 0.46), (0.62, 1.02, 0.36, 0.28))):
        a = rng.uniform(-0.08, 0.08)
        spin = lambda u, v, z: (x + u * np.cos(a) - v * np.sin(a), y + u * np.sin(a) + v * np.cos(a), z)
        m.poly([spin(-w / 2, -h / 2, 0.045 + i * 0.001), spin(w / 2, -h / 2, 0.045 + i * 0.001), spin(w / 2, h / 2, 0.045 + i * 0.001), spin(-w / 2, h / 2, 0.045 + i * 0.001)], ("f2e6c8", "e6d4ac")[i % 2])
        for k in range(3):
            v = h / 2 - 0.12 - k * 0.08
            if v > -h / 2 + 0.04:
                m.poly([spin(-w * 0.36, v, 0.053), spin(w * (0.36 - 0.1 * k), v, 0.053), spin(w * (0.36 - 0.1 * k), v + 0.02, 0.053), spin(-w * 0.36, v + 0.02, 0.053)], "6b5a48")
        m.blob(*spin(0, h / 2 - 0.03, 0.06), 0.022, ("c8342f", "2f6f9f", GOLD)[i % 3], rows=4, cols=6)
    return m


def rack():
    """Weapons on a rack against a wall."""
    m = Model()
    for y in (0.5, 1.5):
        m.box(0, y, 0, 1.7, 0.09, 0.1, WOOD_LIGHT)
    for x in (-0.85, 0.85):
        m.box(x, 0, 0, 0.1, 1.8, 0.14, WOOD)
    for i, kind in enumerate(("iron", "steel", "iron", "steel")):
        s = sword(kind)
        turn = np.array([[1, 0, 0], [0, -1, 0], [0, 0, -1.0]])
        for p, n, u, f in zip(s.points, s.normals, s.us, s.faces):
            m.points.append(p @ turn + (-0.54 + i * 0.36, 1.62, 0.09))
            m.normals.append(n @ turn)
            m.us.append(u)
            m.faces.append(f + m.count)
        m.count += s.count
    return m


def main():
    done = [write("slime", slime()), write("bat", *bat()), write("golem", *golem()),
            write("crystals_a", cluster(2, 7, 1.0, CRYSTAL)), write("crystals_b", cluster(5, 6, 1.0, VIOLET)), write("crystals_c", cluster(9, 5, 1.0, CRYSTAL)),
            write("vein_crystal", vein("crystal")), write("vein_ore", vein("ore")), write("chest", *chest(False)), write("chest_rich", *chest(True)),
            write("timber", timber()), write("cart", cart()), write("rails", rails()), write("lift", lift()),
            write("anvil", anvil()), write("forge", forge()), write("board", board()), write("rack", rack()), write("coin", coin()),
            write("potion_health", potion("d23a4a", "f8a0a8", 1)), write("potion_speed", potion("3a8ad8", "b0dcf8", 2)), write("potion_strength", potion("e09a2c", "fbe0a0", 3))]
    done += [write("sword_" + k, sword(k)) for k in ("iron", "steel", "crystal", "golemheart")]
    done += [write(name, loot(k)) for name, k in (("crystal", "crystal"), ("iron_ore", "ore"), ("slime_gel", "gel"), ("bat_wing", "wing"), ("golem_heart", "heart"), ("scroll_home", "scroll"))]
    save_pictures()
    for name, (triangles, low, high) in done:
        print(f"{name:18} {triangles:6} triangles  {low} .. {high}")


if __name__ == "__main__":
    main()
