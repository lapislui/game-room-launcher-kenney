"""The working side of the drawn town: warehouses, the fire station, the
factory, the windmill, the water tower, the fuel station, the harbour's crane
and lighthouse, crates, bins, crossing lights and bus shelters. Built by
buildings.py, each to the size of the model it stands in for."""
import numpy as np

import buildings as b
from kit import Model, write_parts

UNIT = 8.0
COPPER, COPPER_LIGHT = "a8623a", "c98452"
ROPE = "b8a07a"


def around(m, wide, deep):
    """The four walls of a w by d building in turn: (index, width, its z). Puts the model back after."""
    for i, (turn, w, z) in enumerate(((0, wide, deep / 2), (np.pi, wide, deep / 2), (np.pi / 2, deep, wide / 2), (-np.pi / 2, deep, wide / 2))):
        m.at(0, 0, 0, turn)
        yield i, w, z
    m.at()


def arch_door(m, x, z, w, h, tint, stone=b.STONE_LIGHT):
    """Two plank doors under a stone arch, on a wall facing +z."""
    r = w / 2
    spring = h - r * 0.55
    curve = [(x + np.cos(t) * r, spring + np.sin(t) * r * 0.55) for t in np.linspace(0, np.pi, 11)]
    m.poly([(x - r, 0, z + 0.05), (x + r, 0, z + 0.05), *[(px, py, z + 0.05) for px, py in curve]], tint)
    for i, (p, q) in enumerate(zip(curve, curve[1:])):  # the arch's stones
        out = lambda v: (x + (v[0] - x) * (1 + 0.36 / r), spring + (v[1] - spring) * (1 + 0.36 / (r * 0.55)))
        pp, qq = out(p), out(q)
        f = z + 0.13
        m.poly([(*p, f), (*pp, f), (*qq, f), (*q, f)], stone if i % 2 else b.STONE_DARK)
        m.poly([(*pp, z), (*qq, z), (*qq, f), (*pp, f)][::-1], stone)
        m.poly([(*p, z), (*q, z), (*q, f), (*p, f)], b.STONE_DARK)
    for s in (-1, 1):
        n = int(spring / 0.5)
        for i in range(n):
            m.box(x + s * (r + (0.20 if i % 2 else 0.16)), spring * i / n, z + 0.06, 0.40 if i % 2 else 0.32, spring / n - 0.03, 0.13, stone if i % 2 else b.STONE_DARK, "k")
    dark = "".join("%02x" % int(int(tint[i:i + 2], 16) * 0.72) for i in (0, 2, 4))
    n = max(4, int(w / 0.42))
    for i in range(1, n):
        px = x - r + w * i / n
        top = spring + r * 0.55 * np.sqrt(max(0.0, 1 - ((px - x) / r) ** 2)) - 0.04
        m.box(px, 0.02, z + 0.055, 0.05 if i * 2 != n else 0.09, top, 0.03, dark, "kb")
    for y in (0.45, spring - 0.25):
        for s in (-1, 1):
            m.box(x + s * r * 0.55, y, z + 0.08, r * 0.80, 0.12, 0.05, b.IRON, "k")
    for s in (-1, 1):
        m.blob(x + s * 0.20, 1.15, z + 0.12, 0.07, b.GOLD, rows=4, cols=6)


def gear(m, x, y, z, r, teeth=12):
    """A brass cog on a wall facing +z."""
    m.tube((x, y, z), (x, y, z + 0.16), r, r, b.GOLD, 20)
    m.tube((x, y, z + 0.1), (x, y, z + 0.18), r * 0.70, r * 0.70, b.WOOD_DARK, 20)
    m.tube((x, y, z + 0.1), (x, y, z + 0.24), r * 0.24, r * 0.22, b.GOLD, 10)
    for i in range(teeth):
        a = i / teeth * 2 * np.pi
        p, q = (x + np.cos(a) * r * 0.94, y + np.sin(a) * r * 0.94), (x + np.cos(a) * r * 1.16, y + np.sin(a) * r * 1.16)
        m.beam(p, q, z, r * 0.26, b.GOLD, 0.15)
        if i % 2 == 0:
            m.beam((x + np.cos(a) * r * 0.18, y + np.sin(a) * r * 0.18), (x + np.cos(a) * r * 0.74, y + np.sin(a) * r * 0.74), z + 0.1, r * 0.13, b.GOLD, 0.11)


def hall(w, h, d, spec, seed):
    """A big stone hall with cart doors, timber floors above and a steep roof."""
    m = Model()
    wall, wood, kind, door = spec["wall"], b.WOOD, spec["tile"], spec["door"]
    stone, tints = (b.WARM, (b.WARM_LIGHT, b.WARM_DARK)) if spec.get("warm") else (b.STONE, (b.STONE_LIGHT, b.STONE_DARK))
    W, D = w - 0.5, d - 0.6
    front, floors = D / 2, spec.get("floors", 0)
    low = 5.0 if floors else 5.6  # clear of the name board, under the eaves
    top = low + 2.9 * floors
    m.box(0, 0, 0, W + 0.16, 0.45, D + 0.16, tints[1], "b")
    m.box(0, 0.45, 0, W, low - 0.45, D, stone, "b")
    b.corners(m, W, D, 0.45, low - 0.05, tints[0])
    n = spec["doors"]
    spots = [W * ((i + 0.5) / n - 0.5) * 0.92 for i in range(n)]
    dw = spec.get("door_wide", 3.3)
    for i, wide, z in around(m, W, D):
        gaps = [(x - dw / 2 - 0.6, x + dw / 2 + 0.6) for x in spots] if i == 0 else []
        if i:
            k = max(2, int(round(wide / 4.0)))
            xs = [wide * ((j + 0.5) / k - 0.5) for j in range(k)]
            gaps = [(x - 0.95, x + 0.95) for x in xs]
        b.stones(m, wide - 1.2, 0.5, low - 0.1, z, seed + i * 7, tints, gaps, 0.36)
        if i:
            for x in xs:
                b.window(m, x, 2.0, z, 1.3, 1.5, b.WOOD_DARK, "pane" if (i + int(x)) % 2 else "dim", 2)
    for x in spots:
        arch_door(m, x, front, dw, 3.35, door, tints[0])
    for x in [(p + q) / 2 for p, q in zip(spots, spots[1:])] or [-W * 0.36, W * 0.36]:
        b.bracket(m, x, 3.5, front, 0.8)
        b.lantern(m, x, 3.5, front + 0.76, 1.4)
    # The board its name goes on.
    m.box(0, 3.88, front + 0.05, min(W * 0.72, 8.5), 1.06, 0.17, spec["board"], "k")
    for y in (3.82, 4.92):
        m.box(0, y, front + 0.07, min(W * 0.72, 8.5) + 0.1, 0.10, 0.25, b.GOLD, "k")
    out = 0.22 if floors else 0.0
    if floors:
        m.box(0, low, 0, W + 2 * out, top - low, D + 2 * out, wall, "b")
        for i, wide, z in around(m, W + 2 * out, D + 2 * out):
            k = max(3, int(round(wide / 2.6)))
            for f in range(floors):
                glazed = {j for j in range(k) if (j + f + i) % 2 == 0}
                b.timbers(m, wide, low + 2.9 * f, low + 2.9 * (f + 1), z, k, wood, seed + i * 5 + f, glazed, {"flowers": 0.0, "shutters": spec.get("shutters") if i == 0 else None}, plain=i != 0)
    rise = float(np.clip(h - top, 2.7, D * 0.60))
    b.roof(m, W + 2 * out, D + 2 * out, top, rise, kind, "x", wall, wood, 0.5)
    half = D / 2 + out
    for i in range(spec.get("dormers", 0)):
        x = W * ((i + 0.5) / spec["dormers"] - 0.5)
        b.dormer(m, x, top + rise * 0.28 + 0.1, half * 0.72 + 0.3, 1.9, half * 0.6, kind, wall, wood)
    if spec.get("hoist"):  # a beam and a hook over the doors
        x = spec["hoist"] * W * 0.36
        m.box(x, top - 0.45, half + 0.9, 0.24, 0.26, 1.9, wood)
        m.beam((x - 0.02, top - 1.3), (x + 0.02, top - 0.4), half + 0.1, 0.2, wood, 0.1)
        m.tube((x, top - 0.45, half + 1.6), (x, top - 2.1, half + 1.6), 0.03, 0.03, ROPE, 5)
        m.box(x, top - 2.9, half + 1.6, 0.9, 0.8, 0.8, b.WOOD_LIGHT)
        for y in (top - 2.8, top - 2.25):
            m.box(x, y, half + 1.6, 0.94, 0.08, 0.84, b.IRON)
    for i in range(spec.get("stacks", 0)):  # brick chimneys, banded in iron
        x, z = W * (0.34 - 0.24 * i), -D * 0.24
        up = h + 1.2 - i * 1.1
        m.lathe([(1.05, top - 0.4), (0.98, top + 1.5), (0.78, up - 0.5), (0.98, up - 0.35), (0.98, up), (0.70, up), (0.66, up - 0.3), (0, up - 0.4)], b.CLAY, 12, x, z)
        for k in (0.35, 0.62, 0.86):
            y = top + (up - top) * k
            r = 1.05 - 0.24 * k
            m.lathe([(r, y), (r + 0.05, y + 0.02), (r + 0.05, y + 0.18), (r, y + 0.2)], b.IRON, 12, x, z)
    if spec.get("gears"):
        gear(m, -W * 0.33, top - 1.5, half + 0.08, 0.95)
        gear(m, -W * 0.33 + 1.42, top - 2.35, half + 0.08, 0.55, 9)
    if spec.get("tower"):  # a watchtower with a bell under its hat
        x, z, r = spec["tower"] * (W / 2 - 1.5), -D * 0.12, 1.45
        up = h - 0.6
        m.lathe([(r, top), (r, up)], wall, 12, x, z)
        for y in (top + 1.2, up - 0.15):
            m.lathe([(r + 0.02, y), (r + 0.1, y + 0.02), (r + 0.1, y + 0.22), (r + 0.02, y + 0.24)], wood, 12, x, z)
        for i in range(8):
            a = i / 8 * 2 * np.pi
            m.tube((x + np.sin(a) * r * 0.92, up, z + np.cos(a) * r * 0.92), (x + np.sin(a) * r * 0.92, up + 1.7, z + np.cos(a) * r * 0.92), 0.08, 0.08, wood, 5, False)
        m.lathe([(r, up + 0.05), (0, up + 0.05)], b.WOOD_DARK, 12, x, z)
        m.lathe([(0.42, up + 0.45), (0.36, up + 0.62), (0.24, up + 1.05), (0.10, up + 1.25), (0, up + 1.28)], b.GOLD, 10, x, z)
        for i in range(6):
            p, q = i / 6, (i + 1) / 6
            ra, rb = (r + 0.4) * (1 - p) ** 1.1, max(0.03, (r + 0.4) * (1 - q) ** 1.1)
            m.lathe([(ra * 0.86, up + 1.64 + 3.2 * p), (ra, up + 1.66 + 3.2 * p), (rb, up + 1.7 + 3.2 * q)], b.ROOFS[kind][i % 2], 12, x, z)
        b.finial(m, x, up + 4.9, z, spec["cloth"])
    if spec.get("banner"):
        for s in (-1, 1):
            b.banner(m, s * (W / 2 - 0.9), top - 0.3, half + 0.12, 0.9, 2.5, spec["cloth"])
    side = 1 if seed % 2 else -1
    b.goods(m, side * (W / 2 - 1.0) - 0.4, front + 0.45, seed)
    if spec.get("ivy"):
        b.ivy(m, -side * (W / 2 - 0.4), front + 0.02, 0.3, low + 1.5, seed, 0.45)
    return m


def water_tower():
    """A cask the size of a house on a stone drum."""
    m = Model()
    m.lathe([(3.05, 0), (3.05, 0.5), (2.75, 0.6), (2.45, 7.6), (2.75, 7.9), (2.75, 8.3), (0, 8.3)], b.STONE, 16)
    rng = np.random.default_rng(3)
    for i in range(46):
        a, y = rng.uniform(0, 2 * np.pi), rng.uniform(0.9, 7.0)
        r = 2.75 - 0.30 * (y - 0.6) / 7.0
        keep = b.shifted(m, 0, 0, 0)
        c, s = np.cos(a), np.sin(a)
        m.place = m.place @ np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1.0]])
        m.box(0, y, r - 0.02, rng.uniform(0.5, 0.85), 0.36, 0.08, b.STONE_LIGHT if i % 2 else b.STONE_DARK, "k")
        m.place = keep
    b.window(m, 0, 0.1, 2.68, 1.1, 2.1, b.WOOD, "dim", 1, False, across=2)
    for y in (3.6, 5.6):
        b.window(m, 0, y, 2.74 - 0.30 * (y - 0.6) / 7.0 - 0.08, 0.7, 1.0, b.WOOD_DARK, "pane", 1, True, across=1)
    m.lathe([(2.95, 8.5), (3.18, 10.4), (3.18, 11.2), (2.95, 13.0), (0, 13.0)], b.WOOD_LIGHT, 16)
    m.lathe([(0, 8.45), (2.95, 8.5)], b.WOOD_DARK, 16)
    for i in range(16):
        a = i / 16 * 2 * np.pi
        for (r0, y0), (r1, y1) in (((2.96, 8.5), (3.19, 10.4)), ((3.19, 10.4), (3.19, 11.2)), ((3.19, 11.2), (2.96, 13.0))):
            m.tube((np.sin(a) * r0, y0, np.cos(a) * r0), (np.sin(a) * r1, y1, np.cos(a) * r1), 0.05, 0.05, b.WOOD, 4, False)
    for y, r in ((8.75, 3.0), (10.2, 3.18), (11.3, 3.19), (12.6, 3.02)):
        m.lathe([(r, y), (r + 0.09, y + 0.02), (r + 0.09, y + 0.24), (r, y + 0.26)], b.IRON, 16)
    for i in range(8):
        a = i / 8 * 2 * np.pi + 0.2
        m.tube((np.sin(a) * 2.5, 6.9, np.cos(a) * 2.5), (np.sin(a) * 3.0, 8.5, np.cos(a) * 3.0), 0.12, 0.12, b.WOOD, 5)
    low, light = b.ROOFS["teal"]
    for i in range(8):
        p, q = i / 8, (i + 1) / 8
        ra, rb = 3.35 * (1 - p) ** 1.05, max(0.04, 3.35 * (1 - q) ** 1.05)
        m.lathe([(ra * 0.92, 12.95 + 3.7 * p), (ra, 12.98 + 3.7 * p), (rb, 13.03 + 3.7 * q)], low if i % 2 else light, 16)
    b.finial(m, 0, 16.5, 0, "2f5552")
    m.tube((2.2, 8.6, -1.6), (2.2, 0.2, -1.6), 0.14, 0.14, COPPER, 8)
    m.tube((2.2, 0.35, -1.6), (2.9, 0.35, -1.6), 0.14, 0.14, COPPER, 8)
    return m


def boiler():
    """A copper tank on stone cradles."""
    m = Model()
    r, y = 1.3, 1.75
    for x0, x1, r0, r1 in ((-3.2, -2.9, 0.75, r), (-2.9, 2.5, r, r), (2.5, 2.8, r, 0.75)):
        m.tube((x0, y, 0), (x1, y, 0), r0, r1, COPPER, 16)
    for x in (-2.85, -1.1, 0.7, 2.45):
        m.tube((x - 0.07, y, 0), (x + 0.07, y, 0), r + 0.05, r + 0.05, b.GOLD, 16)
    for x in (-1.95, 1.55):
        m.box(x, 0, 0, 0.8, 1.05, 2.5, b.STONE)
        m.box(x, 0, 0, 1.0, 0.28, 2.8, b.STONE_DARK)
    m.lathe([(0.34, y + r - 0.1), (0.34, y + r + 0.12), (0.12, y + r + 0.22), (0.05, y + r + 0.24)], b.GOLD, 10, -0.2, 0)
    m.tube((2.75, y, 0), (3.25, y, 0), 0.14, 0.14, b.GOLD, 8)
    m.tube((3.18, y, 0), (3.18, 0.05, 0), 0.12, 0.12, COPPER, 8)
    m.tube((1.55, y + 0.1, r - 0.02), (1.55, y + 0.1, r + 0.12), 0.34, 0.34, b.GOLD, 14)
    m.tube((1.55, y + 0.1, r + 0.05), (1.55, y + 0.1, r + 0.14), 0.26, 0.26, "crystal", 14)
    return m


def windmill():
    """Body and sails; the sails stay on the -x side, as in the old file."""
    m = Model()
    m.lathe([(2.35, 0), (2.35, 0.6), (2.15, 0.75), (2.0, 4.2)], b.STONE, 12)
    m.lathe([(2.0, 4.2), (2.3, 4.3), (2.3, 4.55), (1.95, 4.6)], b.WOOD, 12)
    m.lathe([(1.92, 4.6), (1.45, 12.4)], b.CREAM, 12)
    for i in range(12):
        a = i / 12 * 2 * np.pi
        m.tube((np.sin(a) * 1.93, 4.6, np.cos(a) * 1.93), (np.sin(a) * 1.46, 12.4, np.cos(a) * 1.46), 0.09, 0.08, b.WOOD, 4, False)
    for y, r in ((7.2, 1.77), (9.9, 1.61), (12.2, 1.47)):
        m.lathe([(r, y), (r + 0.09, y + 0.02), (r + 0.09, y + 0.2), (r - 0.01, y + 0.22)], b.WOOD, 12)
    rng = np.random.default_rng(5)
    for i in range(30):
        a, y = rng.uniform(0, 2 * np.pi), rng.uniform(0.9, 3.7)
        r = 2.13 - 0.045 * (y - 0.75)
        c, s = np.cos(a), np.sin(a)
        m.at(0, 0, 0, a)
        m.box(0, y, r - 0.09, rng.uniform(0.4, 0.65), 0.34, 0.09, b.STONE_LIGHT if i % 2 else b.STONE_DARK, "k")
    m.at(0, 0, 0, np.pi / 2)
    b.window(m, 0, 0.1, 2.08, 1.1, 2.1, b.WOOD, "dim", 1, False, across=2)
    for turn, y in ((0, 5.5), (np.pi / 2, 8.0), (np.pi, 6.0), (0, 10.4)):
        m.at(0, 0, 0, turn)
        b.window(m, 0, y, 1.90 - 0.06 * (y - 4.6) - 0.08, 0.55, 0.9, b.WOOD_DARK, "pane", 1, True, across=1)
    m.at()
    low, light = b.ROOFS["red"]
    for i in range(6):
        p, q = i / 6, (i + 1) / 6
        ra, rb = 1.8 * (1 - p) ** 0.8, max(0.04, 1.8 * (1 - q) ** 0.8)
        m.lathe([(ra * 0.9, 12.4 + 2.5 * p), (ra, 12.43 + 2.5 * p), (rb, 12.48 + 2.5 * q)], low if i % 2 else light, 12)
    b.finial(m, 0, 14.8, 0, "6e2c2b")
    hub = np.array([0.0, 12.9, 0.0])
    m.tube((0, 12.9, 0), (-1.95, 12.9, 0), 0.20, 0.17, b.WOOD_DARK, 8)
    s = Model()
    s.tube((-1.85, 12.9, 0), (-2.35, 12.9, 0), 0.34, 0.26, b.GOLD, 10)
    x = -2.12
    for i in range(4):
        a = i / 4 * 2 * np.pi + 0.35
        along, side = np.array([0, np.cos(a), np.sin(a)]), np.array([0, -np.sin(a), np.cos(a)])
        at = lambda u, v, dx=0.0: tuple(hub + along * u + side * v + (x + dx, 0, 0))
        s.tube(at(0, 0), at(4.4, 0), 0.10, 0.06, b.WOOD, 5)
        cloth = [at(0.9, 0.10), at(4.3, 0.10), at(4.3, 1.05), at(0.9, 1.05)]
        s.poly(cloth, "d6c8a4")
        s.poly(cloth[::-1], "d6c8a4")
        for v in (0.10, 0.58, 1.05):
            s.tube(at(0.9, v), at(4.3, v), 0.035, 0.035, b.WOOD, 4, False)
        for u in np.linspace(0.9, 4.3, 7):
            s.tube(at(u, 0), at(u, 1.08), 0.03, 0.03, b.WOOD, 4, False)
    return m, s


def freight(tint, seed):
    """A big plank crate with iron corners, its doors at +z."""
    m = Model()
    w, h, d = 2.96, 2.76, 6.56
    dark = "".join("%02x" % int(int(tint[i:i + 2], 16) * 0.72) for i in (0, 2, 4))
    m.box(0, 0.12, 0, w - 0.16, h - 0.24, d - 0.16, tint)
    for i, wide, z in around(m, w - 0.16, d - 0.16):
        for k in range(1, 7):
            m.box(0, 0.12 + (h - 0.24) * k / 7 - 0.015, z, wide, 0.03, 0.02, dark, "k")
        n = 5 if wide > 4 else 2
        for x in np.linspace(-wide / 2 + 0.13, wide / 2 - 0.13, n + 1):
            m.box(x, 0, z + 0.04, 0.26, h, 0.09, b.WOOD, "")
        for y in (0.0, h - 0.22):
            m.box(0, y, z + 0.045, wide + 0.18, 0.22, 0.10, b.WOOD_LIGHT)
        if wide > 4:
            m.beam((-wide / 10 + 0.1, 0.3), (wide / 10 - 0.1, h - 0.3), z, 0.18, b.WOOD_LIGHT, 0.07)
            b.star(m, -wide * 0.3, h / 2, z + 0.03, 0.62, "d6c39a")
            b.star(m, wide * 0.3, h / 2, z + 0.03, 0.62, "d6c39a")
    for x in (-1, 1):
        for y in (0, h - 0.3):
            for z in (-1, 1):
                m.box(x * (w / 2 - 0.13), y, z * (d / 2 - 0.13), 0.30, 0.31, 0.30, b.IRON)
    z = d / 2 - 0.02
    for y in (0.75, 1.85):
        m.box(0, y, z - 0.03, w - 0.5, 0.13, 0.07, b.IRON)
    m.box(0, 1.2, z - 0.01, 0.34, 0.40, 0.08, b.GOLD)
    m.box(0, 1.29, z + 0.02, 0.07, 0.16, 0.07, b.IRON)
    return m


def crossing_light():
    """Three crystals in an iron housing on a post; they face -x (TownTraffic lights them)."""
    m = Model()
    m.lathe([(0, 0), (0.22, 0), (0.22, 0.22), (0.15, 0.32), (0.12, 0.7), (0.15, 0.76), (0.075, 0.86)], b.STONE, 8)
    m.lathe([(0.065, 0.8), (0.05, 2.85), (0.09, 2.9), (0.05, 2.95), (0.05, 4.2)], b.IRON, 8)
    m.lathe([(0.062, 1.9), (0.09, 1.93), (0.09, 1.99), (0.062, 2.02)], b.GOLD, 8)
    m.box(-0.23, 2.86, 0, 0.36, 1.27, 0.42, b.WOOD_DARK)
    for y in (2.84, 4.09):
        m.box(-0.23, y, 0, 0.42, 0.06, 0.48, b.GOLD)
    m.lathe([(0.36, 4.15), (0.33, 4.2), (0.10, 4.42), (0.03, 4.44), (0.0, 4.64)], b.IRON, 4, -0.23, 0)
    m.blob(-0.23, 4.62, 0, 0.05, b.GOLD, rows=4, cols=6)
    for y in (3.86, 3.49, 3.13):  # a gold diamond round each
        for k, r in ((0.0, 0.185), (0.012, 0.150)):
            p = [(-0.412 - k, y + dy * r, dz * r) for dy, dz in ((1, 0), (0, 1), (-1, 0), (0, -1))]
            m.poly(p, b.GOLD if k == 0 else b.IRON)
    return m


def bin_cask():
    """A lidded barrel for litter, 0.5 m across."""
    m = Model()
    b.barrel(m, 0, 0, 0.80, 0.235)
    m.lathe([(0.245, 0.80), (0.25, 0.85), (0.13, 0.93), (0.04, 0.95), (0.0, 0.98)], "3f5a3e", 10)
    m.box(0, 0.48, 0.225, 0.2, 0.2, 0.02, "3f5a3e")
    return m


def skip():
    """A plank skip with two lids, 1.65 by 1.26 by 2.22."""
    m = Model()
    keep = b.shifted(m, 0.045, 0, 0)
    m.box(0, 0.14, 0, 1.42, 0.80, 2.06, "5a6a48")
    for z in (-0.7, 0.7):
        for s in (-1, 1):
            m.tube((s * 0.62, 0.13, z), (s * 0.74, 0.13, z), 0.13, 0.13, b.WOOD_DARK, 10)
    for i, w, z in around_at(m, 1.42, 2.06):
        for y in (0.38, 0.64):
            m.box(0, y, z, w, 0.02, 0.02, b.WOOD_DARK, "k")
        for x in np.linspace(-w / 2 + 0.06, w / 2 - 0.06, 3 if w < 1.6 else 4):
            m.box(x, 0.12, z + 0.02, 0.09, 0.84, 0.05, b.IRON, "k")
    for s in (-1, 1):
        m.sweep([(s * 0.525 - 0.5, 0.94), (s * 0.525 + 0.5, 0.94), (s * 0.525 + 0.5, 1.02), (s * 0.525, 1.20), (s * 0.525 - 0.5, 1.02)], -0.76, 0.76, b.WOOD_LIGHT, b.WOOD)
        m.box(-0.77, 0.98, s * 0.525, 0.03, 0.06, 0.3, b.IRON)
    m.place = keep
    return m


def around_at(m, wide, deep):
    """Like around(), from wherever the model's place is now."""
    keep = m.place.copy()
    for i, (turn, w, z) in enumerate(((0, wide, deep / 2), (np.pi, wide, deep / 2), (np.pi / 2, deep, wide / 2), (-np.pi / 2, deep, wide / 2))):
        c, s = np.cos(turn), np.sin(turn)
        m.place = keep @ np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1.0]])
        yield i, w, z
    m.place = keep


def cask():
    m = Model()
    b.barrel(m, 0, 0, 0.9, 0.3)
    return m


def canopy():
    """The fuel station's roof on four timber posts; the road is to -z."""
    m = Model()
    for x in (-5.6, 5.6):
        for z in (-2.8, 2.8):
            m.box(x, 0, z, 0.62, 0.55, 0.62, b.STONE)
            m.box(x, 0.55, z, 0.70, 0.12, 0.70, b.STONE_LIGHT)
            m.box(x, 0.6, z, 0.32, 3.7, 0.32, b.WOOD)
            for s, zz in ((1, z), (-1, z)):
                m.tube((x - np.sign(x) * 0.1, 3.2, z), (x - np.sign(x) * 1.2, 4.25, z), 0.09, 0.09, b.WOOD, 4)
                m.tube((x, 3.2, z - np.sign(z) * 0.1), (x, 4.25, z - np.sign(z) * 1.2), 0.09, 0.09, b.WOOD, 4)
                break
    for z in (-2.8, 0, 2.8):
        m.box(0, 4.22, z, 12.2, 0.30, 0.30, b.WOOD)
    for x in np.linspace(-5.6, 5.6, 5):
        m.box(x, 4.24, 0, 0.24, 0.26, 6.4, b.WOOD)
    b.tiled(m, -6.0, 6.0, -3.1, 3.1, 4.62, 2.3, "red", "x", 0.45, 0.16, 2.2)
    m.poly([(-6.2, 4.52, -3.3), (6.2, 4.52, -3.3), (6.2, 4.52, 3.3), (-6.2, 4.52, 3.3)], b.WOOD_LIGHT)
    for z, way in ((-3.0, -1),):  # the board its name goes on
        m.box(0, 3.42, z - 0.12, 3.8, 0.98, 0.12, "2a1a1c")
        for y in (3.38, 4.36):
            m.box(0, y, z - 0.12, 3.95, 0.09, 0.18, b.GOLD)
        for x in (-1.7, 1.7):
            m.tube((x, 4.4, z - 0.12), (x, 4.6, z + 0.1), 0.03, 0.03, b.IRON, 5)
    for x in (-4.0, 0.0, 4.0):
        b.lantern(m, x, 4.24, 0, 1.45)
    return m


def kiosk():
    """The attendant's hut: 6 by 3 by 3, its window to -z."""
    m = Model()
    W, D = 5.9, 2.9
    m.at(0, 0, 0, np.pi)
    m.box(0, 0, 0, W, 1.0, D, b.WARM, "b")
    m.box(0, 1.0, 0, W, 2.0, D, b.CREAM, "b")
    m.at()
    for i, (turn, w, z) in enumerate(((np.pi, W, D / 2), (0, W, D / 2), (np.pi / 2, D, W / 2), (-np.pi / 2, D, W / 2))):
        m.at(0, 0, 0, turn)
        b.stones(m, w - 0.2, 0.05, 0.92, z, 3 + i, (b.WARM_LIGHT, b.WARM_DARK), (), 0.5)
        for y in (1.02, 2.9):
            m.beam((-w / 2, y), (w / 2, y), z, 0.18, b.WOOD, 0.08)
        for x in (-w / 2 + 0.09, w / 2 - 0.09):
            m.beam((x, 0.05), (x, 2.95), z, 0.18, b.WOOD, 0.07)
        if i == 0:
            b.window(m, -0.6, 0.98, z - 0.06, 3.5, 1.42, b.WOOD_DARK, "pane", 4, True, across=1)
            m.box(2.15, 0.02, z, 1.0, 2.15, 0.10, "7a2a2c", "k")
            m.box(2.15, 0.02, z - 0.03, 1.2, 2.28, 0.10, b.WOOD, "k")
            m.blob(1.8, 1.05, z + 0.09, 0.05, b.GOLD, rows=4, cols=6)
            b.flowers(m, -0.6, 0.66, z + 0.24, 3.3, 5)
        elif i == 1:
            m.beam((-w / 2, 1.0), (0, 2.9), z, 0.16, b.WOOD, 0.06)
            m.beam((w / 2, 1.0), (0, 2.9), z, 0.16, b.WOOD, 0.06)
    m.at()
    b.roof(m, W, D, 3.0, 1.5, "red", "x", b.CREAM, b.WOOD, 0.32, False)
    return m


def pump():
    """A brass and oak dispenser with a crystal on top; its gauge to +z."""
    m = Model()
    m.box(0, 0, 0, 0.74, 0.16, 0.49, b.STONE)
    m.box(0, 0.16, 0, 0.60, 1.16, 0.38, b.WOOD_LIGHT)
    for x in (-0.29, 0.29):
        for z in (-0.18, 0.18):
            m.box(x, 0.16, z, 0.09, 1.18, 0.09, b.WOOD)
    for y in (0.16, 0.62, 1.30):
        m.box(0, y, 0, 0.70, 0.07, 0.46, b.GOLD)
    m.lathe([(0.24, 1.37), (0.22, 1.42), (0.12, 1.47)], b.GOLD, 10)
    for i in range(6):
        u, v = i / 6 * 2 * np.pi, (i + 1) / 6 * 2 * np.pi
        p, q = (np.sin(u) * 0.12, 1.62, np.cos(u) * 0.12), (np.sin(v) * 0.12, 1.62, np.cos(v) * 0.12)
        m.poly([p, q, (0, 1.86, 0)], "crystal_light" if i % 2 else "crystal")
        m.poly([q, p, (0, 1.45, 0)], "crystal" if i % 2 else "crystal_light")
    hose = [(0.33, 1.1, 0.05), (0.40, 0.9, 0.08), (0.41, 0.5, 0.10), (0.36, 0.34, 0.08), (0.32, 0.5, 0.05)]
    for p, q in zip(hose, hose[1:]):
        m.tube(p, q, 0.028, 0.028, b.WOOD_DARK, 6)
    m.tube((0.34, 1.06, 0.05), (0.42, 1.2, 0.05), 0.04, 0.025, b.GOLD, 7)
    return m


def lighthouse():
    """Stone below, plaster above, a gallery, an open lamp room under a slate hat."""
    m = Model()
    m.lathe([(1.6, 0), (1.6, 0.34), (1.45, 0.42), (1.15, 0.5)], b.STONE_DARK, 16)
    m.lathe([(1.14, 0.45), (1.0, 3.6)], b.STONE, 16)
    rng = np.random.default_rng(8)
    for i in range(34):
        y = rng.uniform(0.6, 3.2)
        m.at(0, 0, 0, rng.uniform(0, 2 * np.pi))
        m.box(0, y, 1.10 - 0.045 * (y - 0.45) / 1.0 - 0.03, rng.uniform(0.28, 0.46), 0.28, 0.06, b.STONE_LIGHT if i % 2 else b.STONE_DARK, "k")
    m.at()
    m.lathe([(1.0, 3.6), (0.72, 9.6)], "d6cbb0", 16)
    for y, r in ((3.55, 1.0), (6.3, 0.87), (9.0, 0.75)):
        m.lathe([(r, y), (r + 0.09, y + 0.02), (r + 0.09, y + 0.24), (r, y + 0.26)], "6e2c2b", 16)
    m.at(0, 0, 0, -np.pi / 2)
    b.window(m, 0, 0.42, 1.05, 0.8, 1.8, b.WOOD, "dim", 1, False, across=2)
    for turn, y in ((-np.pi / 2, 4.6), (0, 6.9), (np.pi / 2, 5.2)):
        m.at(0, 0, 0, turn)
        b.window(m, 0, y, 1.0 - 0.0467 * (y - 3.6) - 0.09, 0.42, 0.8, b.WOOD_DARK, "pane", 0, True, across=1)
    m.at()
    for i in range(10):
        a = i / 10 * 2 * np.pi
        m.tube((np.sin(a) * 0.72, 9.4, np.cos(a) * 0.72), (np.sin(a) * 1.15, 10.0, np.cos(a) * 1.15), 0.05, 0.05, b.WOOD, 4)
        m.tube((np.sin(a) * 1.2, 10.05, np.cos(a) * 1.2), (np.sin(a) * 1.2, 10.55, np.cos(a) * 1.2), 0.025, 0.025, b.IRON, 4)
        m.tube((np.sin(a) * 0.80, 10.1, np.cos(a) * 0.80), (np.sin(a) * 0.80, 11.5, np.cos(a) * 0.80), 0.035, 0.035, b.GOLD, 4)
    m.lathe([(0, 9.95), (1.28, 9.98), (1.28, 10.12), (0, 10.12)], b.WOOD, 16)
    m.lathe([(1.2, 10.52), (1.235, 10.55), (1.2, 10.58), (1.165, 10.55), (1.2, 10.52)], b.IRON, 16)
    low, light = b.ROOFS["navy"]
    for i in range(6):
        p, q = i / 6, (i + 1) / 6
        ra, rb = 1.15 * (1 - p) ** 1.1, max(0.03, 1.15 * (1 - q) ** 1.1)
        m.lathe([(ra * 0.86, 11.42 + 2.2 * p), (ra, 11.45 + 2.2 * p), (rb, 11.5 + 2.2 * q)], low if i % 2 else light, 16)
    b.finial(m, 0, 13.6, 0, "6e2c2b")
    return m


def crane():
    """A timber harbour crane; its jib reaches out along +x over the water."""
    m = Model()
    H = 12.0
    for x in (-1.8, 1.8):
        for z in (-1.8, 1.8):
            m.box(x, 0, z, 0.85, 0.5, 0.85, b.STONE)
            m.box(x, 0.4, z, 0.42, H - 0.4, 0.42, b.WOOD)
            for y in (0.8, 5.6, 9.6):
                m.box(x, y, z, 0.50, 0.14, 0.50, b.IRON)
    for z in (-1.8, 1.8):
        for lo, hi in ((3.6, 7.6), (7.8, 11.6)):
            m.beam((-1.8, lo), (1.8, hi), z - 0.05, 0.24, b.WOOD_LIGHT, 0.12)
            m.beam((1.8, lo), (-1.8, hi), z - 0.12, 0.24, b.WOOD_LIGHT, 0.12)
            m.beam((-1.8, hi), (1.8, lo), z - 0.05, 0.24, b.WOOD_LIGHT, 0.10)
        m.box(0, 3.4, z, 3.6, 0.3, 0.3, b.WOOD)
        m.box(0, 7.55, z, 3.6, 0.3, 0.3, b.WOOD)
    for x in (-1.8, 1.8):
        for y in (3.4, 7.55):
            m.box(x, y, 0, 0.3, 0.3, 3.6, b.WOOD)
    m.box(0, H, 0, 4.6, 0.35, 4.6, b.WOOD)
    m.box(0, H + 0.35, 0, 4.3, 0.12, 4.3, b.WOOD_LIGHT)
    # The crane house, with its treadwheel in the open side.
    m.box(-0.3, H + 0.45, 0, 2.6, 2.1, 2.6, b.OCHRE, "")
    for i, w, z in around_shift(m, -0.3, 0, 2.6, 2.6):
        for y in (H + 0.55, H + 2.45):
            m.beam((-w / 2, y), (w / 2, y), z, 0.2, b.WOOD, 0.08)
        for x in (-w / 2 + 0.1, w / 2 - 0.1):
            m.beam((x, H + 0.45), (x, H + 2.55), z, 0.2, b.WOOD, 0.08)
        if i in (0, 1):
            m.tube((0, H + 1.5, z), (0, H + 1.5, z + 0.22), 1.0, 1.0, b.WOOD_DARK, 16)
            m.tube((0, H + 1.5, z + 0.1), (0, H + 1.5, z + 0.26), 0.2, 0.18, b.GOLD, 8)
            for k in range(8):
                a = k / 8 * 2 * np.pi
                m.beam((np.cos(a) * 0.15, H + 1.5 + np.sin(a) * 0.15), (np.cos(a) * 1.0, H + 1.5 + np.sin(a) * 1.0), z + 0.2, 0.10, b.WOOD_LIGHT, 0.05)
        else:
            b.window(m, 0, H + 1.05, z, 0.9, 0.9, b.WOOD_DARK, "pane", 1, True, across=1)
    keep = b.shifted(m, -0.3, 0, 0)
    b.roof(m, 2.6, 2.6, H + 2.55, 1.7, "navy", "x", b.OCHRE, b.WOOD, 0.35, False)
    m.place = keep
    # The jib, its stays, the counterweight, the rope and a net of crates.
    for z in (-0.32, 0.32):
        m.tube((0.9, H + 1.2, z * 1.6), (17.0, H + 2.1, z * 0.4), 0.17, 0.12, b.WOOD, 6)
    for i, x in enumerate(np.linspace(2.6, 15.6, 9)):
        t = (x - 0.9) / 16.1
        y, z = H + 1.2 + 0.9 * t, 0.51 - 0.38 * t
        m.tube((x, y, -z), (x, y, z), 0.07, 0.07, b.WOOD_LIGHT, 5)
    m.tube((-0.3, H + 4.2, 0), (-0.3, H + 5.6, 0), 0.14, 0.10, b.WOOD, 6)
    b.finial(m, -0.3, H + 5.5, 0, "7a2a2c")
    for x in (8.5, 16.6):
        m.tube((-0.3, H + 5.3, 0), (x, H + 1.35 + 0.056 * x, 0), 0.03, 0.03, ROPE, 4, False)
    m.tube((-0.3, H + 5.3, 0), (-3.4, H + 0.9, 0), 0.03, 0.03, ROPE, 4, False)
    m.box(-2.6, H + 0.55, 0, 2.2, 0.3, 0.8, b.WOOD)
    m.box(-3.4, H - 0.1, 0, 1.5, 1.3, 1.5, b.STONE)
    for y in (H, H + 0.9):
        m.box(-3.4, y, 0, 1.56, 0.12, 1.56, b.IRON)
    m.tube((14.0, H + 1.75, -0.12), (14.0, H + 1.75, 0.12), 0.3, 0.3, b.GOLD, 12)
    m.tube((14.0, H + 1.7, 0), (14.0, H - 3.6, 0), 0.035, 0.035, ROPE, 4, False)
    m.box(14.0, H - 5.1, 0, 1.3, 0.95, 1.1, b.WOOD_LIGHT)
    for y in (H - 5.05, H - 4.4):
        m.box(14.0, y, 0, 1.36, 0.10, 1.16, b.IRON)
    for x in (-0.65, 0.65):
        for z in (-0.55, 0.55):
            m.tube((14.0, H - 3.55, 0), (14.0 + x, H - 4.15, z), 0.022, 0.022, ROPE, 4, False)
    m.blob(14.0, H - 3.55, 0, 0.13, b.IRON, rows=5, cols=7)
    return m


def around_shift(m, x, z, wide, deep):
    keep = b.shifted(m, x, 0, z)
    yield from around_at(m, wide, deep)
    m.place = keep


def shelter():
    """A bus stop: 3.6 wide, open to +z, its sign on a post at the right."""
    m = Model()
    for x in (-1.7, 1.7):
        for z in (-0.7, 0.6):
            m.box(x, 0, z, 0.24, 0.28, 0.24, b.STONE)
            m.box(x, 0.2, z, 0.14, 2.1, 0.14, b.WOOD)
        m.box(x, 2.18, -0.05, 0.14, 0.14, 1.5, b.WOOD)
        m.box(x, 0.9, -0.05, 0.08, 0.08, 1.3, b.WOOD)
    m.box(0, 0.12, -0.7, 3.3, 0.85, 0.07, b.WOOD_LIGHT)
    for k in range(1, 9):
        m.box(-1.65 + 3.3 * k / 9, 0.12, -0.66, 0.03, 0.85, 0.02, b.WOOD_DARK)
    for z in (-0.7, 0.6):
        m.box(0, 2.18, z, 3.5, 0.16, 0.14, b.WOOD)
    for i in range(6):  # lattice over the back
        x = -1.6 + i * 0.64
        m.beam((x, 0.97), (min(x + 1.2, 1.65), 2.2), -0.74, 0.05, b.WOOD, 0.04)
        m.beam((-x, 0.97), (max(-x - 1.2, -1.65), 2.2), -0.72, 0.05, b.WOOD, 0.04)
        m.beam((min(x + 1.2, 1.65), 2.2), (x, 0.97), -0.74, 0.05, b.WOOD, -0.02)
    b.tiled(m, -1.8, 1.8, -0.8, 0.72, 2.36, 0.62, "navy", "x", 0.16, 0.10)
    m.box(0, 0.44, -0.4, 2.9, 0.07, 0.42, b.WOOD_LIGHT)
    for x in (-1.2, 0, 1.2):
        m.box(x, 0, -0.4, 0.08, 0.44, 0.36, b.IRON)
    b.lantern(m, 1.3, 2.2, 0.3, 0.9)
    x = 2.2
    m.lathe([(0, 0), (0.16, 0), (0.16, 0.16), (0.08, 0.26)], b.STONE, 8, x, 0.6)
    m.tube((x, 0.2, 0.6), (x, 2.75, 0.6), 0.045, 0.04, b.IRON, 6)
    m.blob(x, 2.78, 0.6, 0.07, b.GOLD, rows=5, cols=7)
    return m


HALLS = {
    "building-a": ((2.084, 1.47, 1.242), b.look(b.OCHRE, "brown", door="5a3a2c", board="3a2320", doors=3, floors=1, hoist=-1, dormers=2, warm=True, ivy=True, shutters="4e3326")),
    "building-f": ((1.79, 1.925, 1.28), b.look(b.CLAY, "grey", door="3f3a44", board="2a2028", doors=2, floors=2, stacks=2, gears=True)),
    "building-r": ((2.484, 1.393, 1.272), b.look(b.CREAM, "red", door="8a2622", board="3a1a1a", doors=3, floors=1, door_wide=4.0, tower=1, banner=True, cloth="7a2a2c", dormers=2)),
    "building-s": ((2.12, 0.837, 0.916), b.look(b.SAND, "teal", door="2f5552", board="1f3230", doors=3, floors=0, dormers=2, warm=True)),
}


def build():
    out = []
    for i, (name, (size, spec)) in enumerate(HALLS.items()):
        out.append((name, hall(*(np.array(size) * UNIT), spec, 31 + i).write("kenney_city_industrial/%s.glb" % name, UNIT)))
    size, spec = (1.303, 0.773, 0.914), b.look(b.CREAM, "navy", cloth="2c3654", board="1b2338", sign=(1, "star"), ridge="x", ivy=-1, first=5.5)
    out.append(("building-k", b.shop(*(np.array(size) * UNIT), spec, 41).write("kenney_city_industrial/building-k.glb", UNIT)))
    out.append(("water-tower", water_tower().write("kenney_city_industrial/water-tower.glb", UNIT)))
    out.append(("detail-tank", boiler().write("kenney_city_industrial/detail-tank.glb", UNIT)))
    body, sails = windmill()
    out.append(("windmill", write_parts("kenney_city_industrial/windmill.glb", [("windmill", body, (0, 0, 0)), ("blades", sails, (0, 0, 0))], UNIT, False)))
    for name, tint in (("a", "7a3f34"), ("b", "35486a"), ("c", "4a6248")):
        out.append(("container-" + name, freight(tint, 1).write("kenney_city_industrial/shipping-container-%s.glb" % name, UNIT)))
    out += [("traffic-light", crossing_light().write("kenney_city_roads/traffic-light.glb", UNIT, False)), ("dumpster", skip().write("kenney_city_roads/dumpster.glb", 6.0, False)),
            ("trashcan", bin_cask().write("kenney_furniture/trashcan.glb", 2.3, False)), ("barrel", cask().write("kenney_survival/barrel.glb", 1.6, False))]
    for name, make in (("fuel_canopy", canopy), ("fuel_kiosk", kiosk), ("fuel_pump", pump), ("lighthouse", lighthouse), ("crane", crane), ("shelter", shelter)):
        out.append((name, make().write("props/%s.glb" % name, 1.0, False)))
    return out
