"""Builds the drawn town's boats: the ferry, the two fishing boats, the sailboat
and the launches at the piers. In the Watercraft Kit's own units, bow at +z,
same size and same waterline as the boats they stand in for. Built by buildings.py."""
import numpy as np

import buildings as b
from kit import Model

ROPE, SAIL, SAIL_DARK = "b8a07a", "d6cbb0", "b9a988"


def plan(half, back, front, bluff=0.45, stern=0.72, n=9):
    """The outline of a boat from above, anticlockwise: (x, z). bluff: where the
    sides start to curve in to the bow; stern: how wide the back is."""
    zs = np.concatenate([np.linspace(0, 1 - bluff, 4)[:-1], np.linspace(1 - bluff, 1, n)])
    out = []
    for t in zs:
        w = 1.0 if t <= 1 - bluff else np.cos((t - 1 + bluff) / bluff * np.pi / 2) ** 0.75
        w *= stern + (1 - stern) * min(1.0, np.sin(min(t / 0.35, 1) * np.pi / 2))
        out.append((half * w, back + (front - back) * t))
    right = out[:-1]
    return np.array([(x, z) for x, z in right] + [(0.0, front)] + [(-x, z) for x, z in right[::-1]])


def hull(m, half, back, front, high, tints, sheer=0.12, deck=None, rail=0.0, stern=0.72, bluff=0.45, lip=b.GOLD, floor=b.WOOD_LIGHT):
    """tints: (below the water, above it, the band under the rail). deck: how high the deck is."""
    size = front - back
    lift = lambda z: sheer * high * (np.clip((z - back) / size, 0, 1) ** 3 + 0.35 * np.clip(1 - (z - back) / size * 2.5, 0, 1) ** 2)
    def ring(w, y, pull=0.0, flat=0.0):
        p = plan(half * w, back + pull * size * 0.3, front - pull * size, bluff, stern)[::-1]
        return np.stack([p[:, 0], y + lift(p[:, 1]) * (1 - flat), p[:, 1]], 1)
    rows = [ring(0.10, 0.0, 0.16, 1.0), ring(0.55, high * 0.10, 0.12, 0.8), ring(0.86, high * 0.36, 0.06, 0.5), ring(0.97, high * 0.62, 0.02, 0.2), ring(1.0, high * 0.86), ring(1.0, high)]
    rows += [ring(1.025, high * 1.005), ring(1.025, high * 1.005 + 0.03 * half), ring(0.955, high * 1.005 + 0.03 * half)]
    deck = high * 0.72 if deck is None else deck
    inside = ring(0.93, deck, 0.01, 1.0)
    rows.append(inside)
    names = [tints[0], tints[0], tints[0], tints[1], tints[2], lip, lip, lip, tints[1]]
    m.shell(rows, lambda i, j: names[i])
    spine = inside.copy()
    spine[:, 0] = 0
    m.shell([inside, spine], floor, smooth=False)
    return lift


def mast(m, z, y0, y1, r, x=0.0):
    m.tube((x, y0, z), (x, y1, z), r, r * 0.6, b.WOOD, 8)
    m.blob(x, y1, z, r * 1.1, b.GOLD, rows=4, cols=6)


def square_sail(m, z, y0, y1, w0, w1, bulge, tint=SAIL, mark=None):
    """Hung from a yard, filled from behind: it swells towards +z."""
    rows = 7
    grid = [[(u * (w1 + (w0 - w1) * (1 - v)), y0 + (y1 - y0) * v, z + bulge * np.sin(v * np.pi * 0.85 + 0.25) * (1 - 0.55 * u * u)) for u in np.linspace(-1, 1, 7)] for v in np.linspace(0, 1, rows)]
    g = np.array(grid)
    for sheet, colour in ((g, lambda i, j: mark if mark and i in (2, 3) else tint), (g[:, ::-1] - (0, 0, 0.012), lambda i, j: SAIL_DARK)):
        m.shell(sheet, colour, closed=False)
    m.tube((-w1 * 1.08, y1, z), (w1 * 1.08, y1, z), 0.022 * w1 + 0.02, 0.022 * w1 + 0.02, b.WOOD, 6)


def fore_sail(m, a, c, d, belly, tint=SAIL):
    """A three-cornered sail between three points, swelling along x."""
    a, c, d = (np.asarray(p, float) for p in (a, c, d))
    n = 6
    at = lambda i, j: a + (c - a) * (i / n) + (d - a) * (j / n) + np.array([belly * 4 * (i / n + j / n) * (1 - (i + j) / n), 0, 0])
    for i in range(n):
        for j in range(n - i):
            tri = [at(i, j), at(i + 1, j), at(i, j + 1)]
            two = [at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)] if j < n - i - 1 else None
            for t in (tri, two):
                if t:
                    m.poly(t, tint)
                    m.poly([p - (0.006, 0, 0) for p in t[::-1]], tint)


def cabin(m, x, y, z, w, h, d, wall, roof, n=1):
    """A timbered deckhouse with a tiled roof along the boat."""
    m.box(x, y, z, w, h, d, wall, "b")
    keep = b.shifted(m, x, 0, z)
    for i, turn in enumerate((0, np.pi, np.pi / 2, -np.pi / 2)):
        wide, deep = (w, d / 2) if i < 2 else (d, w / 2)
        c, s = np.cos(turn), np.sin(turn)
        hold = m.place.copy()
        m.place = m.place @ np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1.0]])
        t = min(w, h) * 0.07
        for yy in (y + t / 2, y + h - t / 2):
            m.beam((-wide / 2, yy), (wide / 2, yy), deep, t, b.WOOD, t * 0.5)
        for xx in (-wide / 2 + t / 2, wide / 2 - t / 2):
            m.beam((xx, y), (xx, y + h), deep, t, b.WOOD, t * 0.5)
        k = n if i > 1 else 1
        for j in range(k):
            px = wide * ((j + 0.5) / k - 0.5)
            ww, hh = min(wide / k * 0.55, h * 0.8), h * 0.42
            m.box(px, y + h * 0.36, deep + t * 0.2, ww + t, hh + t, t * 0.4, b.WOOD_DARK, "k")
            m.box(px, y + h * 0.36 + t / 2, deep + t * 0.3, ww, hh, t * 0.4, "pane", "k")
            m.box(px, y + h * 0.36 + t / 2, deep + t * 0.36, t * 0.3, hh, t * 0.4, b.WOOD_DARK, "k")
        m.place = hold
    low, light = b.ROOFS[roof]
    o, rise = w * 0.09, w * 0.30
    for s in (-1, 1):
        for i in range(3):
            p, q = i / 3, (i + 1) / 3
            xa, xb = (w / 2 + o) * (1 - p), (w / 2 + o) * (1 - q)
            ya, yb = y + h - rise * 0.15 + rise * p + 0.03 * w, y + h - rise * 0.15 + rise * q
            quad = [(s * xa, ya, d / 2 + o), (s * xa, ya, -d / 2 - o), (s * xb, yb, -d / 2 - o), (s * xb, yb, d / 2 + o)]
            m.poly(quad if s > 0 else quad[::-1], low if i % 2 else light)
    for way in (1, -1):
        tri = [(-w / 2 - o, y + h - rise * 0.15, way * (d / 2 + o)), (w / 2 + o, y + h - rise * 0.15, way * (d / 2 + o)), (0, y + h + rise * 0.85, way * (d / 2 + o))]
        m.poly(tri if way > 0 else tri[::-1], b.WOOD)
    m.poly([(-w / 2 - o, y + h - 0.01, -d / 2 - o), (w / 2 + o, y + h - 0.01, -d / 2 - o), (w / 2 + o, y + h - 0.01, d / 2 + o), (-w / 2 - o, y + h - 0.01, d / 2 + o)], b.WOOD)
    m.place = keep


def ferry():
    """The island ferry: a broad galleon. Deck at 3.9, gangway gaps at z -2.5,
    the deckhouse at z 0 to 6 (TownBoats builds the solid shapes to match)."""
    m = Model()
    half, back, front = 2.34, -4.5, 10.5
    lift = hull(m, half, back, front, 3.98, ("3a2620", "5a3a2a", "2c3654"), 0.10, 3.9, stern=0.93, bluff=0.34)
    # Gold lines and painted ports along the side.
    for s in (-1, 1):
        for z in np.linspace(-3.4, 4.6, 8):
            m.box(s * 2.325, 3.02, z, 0.05, 0.36, 0.46, b.GOLD)
            m.box(s * 2.335, 3.07, z, 0.05, 0.26, 0.36, "pane")
    # Rails, open where the gangway comes aboard.
    p = plan(half * 0.975, back + 0.05, front - 0.12, 0.34, 0.93)
    fine = []
    for a, c in zip(p, np.roll(p, -1, axis=0)):
        n = max(1, int(np.linalg.norm(c - a) / 0.55))
        fine += [a + (c - a) * i / n for i in range(n)]
    gap = lambda v: abs(v[1] + 2.5) < 0.98 and abs(v[0]) > 1.8
    for a, c in zip(fine, fine[1:] + fine[:1]):
        y = 3.98 + lift(np.array([a[1]]))[0]
        yy = 3.98 + lift(np.array([c[1]]))[0]
        if not gap(a):
            m.tube((a[0], y, a[1]), (a[0], y + 0.60, a[1]), 0.045, 0.045, b.WOOD_LIGHT, 5)
        if not gap(a) and not gap(c):
            m.tube((a[0], y + 0.62, a[1]), (c[0], yy + 0.62, c[1]), 0.06, 0.06, b.WOOD, 6)
    # The bowsprit's crystal lantern, the stern lanterns.
    m.tube((0, 4.5, 10.1), (0, 5.2, 10.62), 0.09, 0.05, b.WOOD, 6)
    b.lantern(m, 0, 5.2, 10.55, 1.6)
    for s in (-1, 1):
        m.tube((s * 1.9, 3.9, -4.35), (s * 1.9, 5.5, -4.35), 0.05, 0.04, b.IRON, 6)
        b.lantern(m, s * 1.9, 5.5 + 0.1, -4.35, 1.8)
    cabin(m, 0, 3.88, 3.0, 2.5, 1.75, 6.0, b.CREAM, "navy", 5)
    # Two masts up through the deckhouse, sails filled, a brass funnel for the crystal engine.
    for z, top, w0, w1 in ((4.9, 8.75, 1.95, 1.65), (1.2, 8.3, 1.8, 1.5)):
        mast(m, z, 4.0, top, 0.11)
        square_sail(m, z + 0.14, 6.35, top - 0.35, w0, w1, 0.42, mark="2c3654")
        for s in (-1, 1):
            m.tube((s * 0.05, top - 0.1, z), (s * 2.2, 4.6, z - 0.5), 0.016, 0.016, ROPE, 4, False)
    b.finial(m, 0, 8.2, 4.9)
    for z in (4.9, 1.2):
        y = 8.55 if z > 3 else 8.1
        flag = [(0, y + 0.3, z), (0, y + 0.05, z), (0, y + 0.1, z - 0.9), (0, y + 0.2, z - 0.6), (0, y + 0.32, z - 0.95)]
        m.poly(flag, "7a2a2c")
        m.poly(flag[::-1], "7a2a2c")
    m.lathe([(0.34, 5.9), (0.30, 6.6), (0.40, 6.7), (0.40, 6.85), (0.26, 6.9), (0, 6.8)], b.GOLD, 12, 0, -0.55 + 0.9)
    m.lathe([(0.35, 6.2), (0.38, 6.22), (0.38, 6.36), (0.34, 6.38)], "2c3654", 12, 0, 0.35)
    # Things on deck: hatch, barrels, crates, a coil, the wheel at the stern.
    m.box(0, 3.88, 7.9, 1.3, 0.16, 1.1, b.WOOD)
    m.box(0, 4.0, 7.9, 1.1, 0.06, 0.9, b.WOOD_DARK)
    for x, z in ((1.1, 7.0), (0.75, 9.1)):
        b.barrel(m, x, z, 0.62, 0.22, 3.88)
    b.crate(m, -0.95, 7.1, 0.5, y=3.88)
    m.tube((0, 3.9, -3.7), (0, 4.5, -3.7), 0.06, 0.05, b.WOOD, 6)
    ring = [(np.cos(a) * 0.36, 4.62 + np.sin(a) * 0.36, -3.66) for a in np.linspace(0, 2 * np.pi, 15)]
    for p, q in zip(ring, ring[1:]):
        m.tube(p, q, 0.03, 0.03, b.WOOD_LIGHT, 5, False)
    for a in np.arange(6) / 6 * 2 * np.pi:
        m.tube((0, 4.62, -3.66), (np.cos(a) * 0.48, 4.62 + np.sin(a) * 0.48, -3.66), 0.02, 0.02, b.GOLD, 4)
    return m


def fishing(steam=False):
    """A small boat with a lugsail and nets, or a stout one with a cabin and a funnel."""
    m = Model()
    band = "7a2a2c" if steam else "2f5552"
    hull(m, 0.86, -1.70 if steam else -1.88, 1.70 if steam else 1.88, 0.95, ("3a2620", "6b4530", band), 0.30, 0.62, stern=0.80)
    if steam:
        cabin(m, 0, 0.62, 0.15, 0.86, 0.72, 1.0, b.CREAM, "red", 2)
        m.lathe([(0.13, 1.2), (0.12, 1.95), (0.17, 2.0), (0.17, 2.08), (0.10, 2.1), (0, 2.05)], b.GOLD, 10, 0, -0.62)
        m.lathe([(0.135, 1.62), (0.15, 1.64), (0.15, 1.74), (0.13, 1.76)], "7a2a2c", 10, 0, -0.62)
        mast(m, 0.95, 0.6, 2.15, 0.035)
        m.tube((0, 2.0, 0.95), (0, 1.15, 1.6), 0.008, 0.008, ROPE, 4, False)
        b.lantern(m, 0, 2.0, 1.02, 0.7)
    else:
        mast(m, 0.35, 0.55, 2.55, 0.045)
        fore_sail(m, (0.0, 1.02, 0.28), (0.0, 1.10, -1.35), (0.0, 2.45, 0.28), 0.16, "a8604a")
        m.tube((0, 1.02, 0.35), (0, 1.12, -1.40), 0.025, 0.02, b.WOOD, 5)
        m.box(0, 0.80, 0.85, 1.30, 0.05, 0.22, b.WOOD_LIGHT)
        b.lantern(m, 0, 1.55, 0.45, 0.6)
    for x, z in ((0.34, -1.05), (-0.30, -1.15)):  # pots, floats, a heap of net
        m.lathe([(0.14, 0.62), (0.15, 0.70), (0.13, 0.86), (0, 0.90)], ROPE, 8, x, z)
        m.blob(x * 0.4, 0.70, z + 0.30, 0.13, "5a6a6a", 0.6, 0.3, rows=5, cols=8)
    for i, z in enumerate((-0.75, -0.1, 0.55)):
        for s in (-1, 1):
            m.blob(s * 0.90, 0.72, z, 0.075, ("7a2a2c", b.OCHRE, "2f5552")[i], rows=5, cols=7)
    return m


def sailboat():
    m = Model()
    hull(m, 0.80, -1.72, 1.80, 0.92, ("4a2f26", "7f5638", "2c3654"), 0.26, 0.70, stern=0.62)
    mast(m, 0.30, 0.6, 4.66, 0.045)
    fore_sail(m, (0, 1.10, 0.24), (0, 1.16, -1.55), (0, 4.50, 0.26), 0.30, SAIL)
    fore_sail(m, (0, 1.02, 1.72), (0, 4.05, 0.38), (0, 1.12, 0.42), -0.22, "8a9ab0")
    m.tube((0, 1.08, 0.30), (0, 1.16, -1.62), 0.030, 0.022, b.WOOD, 5)
    m.tube((0, 4.10, 0.30), (0, 1.02, 1.75), 0.008, 0.008, ROPE, 4, False)
    for s in (-1, 1):
        m.tube((0, 4.10, 0.30), (s * 0.74, 0.95, 0.05), 0.007, 0.007, ROPE, 4, False)
    for z in (-1.1, -0.45):
        m.box(0, 0.80, z, 1.1, 0.05, 0.22, b.WOOD_LIGHT)
    star = [(np.sin(i / 8 * 2 * np.pi) * (0.30 if i % 2 == 0 else 0.11), np.cos(i / 8 * 2 * np.pi) * (0.30 if i % 2 == 0 else 0.11)) for i in range(8)]
    for way in (1, -1):  # a star on the sail
        x = 0.30 if way > 0 else 0.27
        for i in range(8):
            (z0, y0), (z1, y1) = star[i], star[(i + 1) % 8]
            tri = [(x, 2.15, -0.28), (x, 2.15 + y0, -0.28 + z0), (x, 2.15 + y1, -0.28 + z1)]
            m.poly(tri if way > 0 else tri[::-1], "2c3654")
    return m


def launch():
    """An open boat with a crystal engine at the back."""
    m = Model()
    hull(m, 0.86, -1.62, 1.62, 0.92, ("38241c", "6e3a30", "d6c39a"), 0.26, 0.56, stern=0.80)
    for z in (-0.55, 0.15, 0.75):
        m.box(0, 0.74, z, 1.48 - 0.35 * max(z, 0), 0.06, 0.24, b.WOOD_LIGHT)
        m.box(0, 0.795, z, 0.6, 0.05, 0.20, "7a2a2c")
    m.box(0, 0.56, -1.12, 0.62, 0.40, 0.55, b.WOOD)
    for y in (0.62, 0.90):
        m.box(0, y, -1.12, 0.65, 0.04, 0.58, b.GOLD)
    for i in range(6):
        u, v = i / 6 * 2 * np.pi, (i + 1) / 6 * 2 * np.pi
        p, q = (np.sin(u) * 0.11, 1.12, -1.12 + np.cos(u) * 0.11), (np.sin(v) * 0.11, 1.12, -1.12 + np.cos(v) * 0.11)
        m.poly([p, q, (0, 1.38, -1.12)], "crystal_light" if i % 2 else "crystal")
        m.poly([q, p, (0, 0.95, -1.12)], "crystal" if i % 2 else "crystal_light")
    m.tube((0, 0.85, 1.35), (0, 1.32, 1.42), 0.022, 0.018, b.GOLD, 5)
    b.lantern(m, 0, 1.34, 1.42, 0.55)
    return m


def build():
    made = {"ship-ocean-liner-small": ferry(), "boat-fishing-small": fishing(), "boat-tug-a": fishing(True), "boat-sail-a": sailboat(), "boat-speed-a": launch()}
    return [(name, m.write("kenney_watercraft/%s.glb" % name, 1.0, False)) for name, m in made.items()]
