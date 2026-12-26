"""Street furniture for the drawn town: lanterns on posts, benches, and the
strings of lights and pennants over Main Street. Built by buildings.py."""
import numpy as np

import buildings as b
from kit import Model

LAMP_SCALE = 6.8
BENCH = np.array([2.9, 2.0, 2.4])


def lamp():
    """The arm reaches out along -z, its lantern at 1.3 m out and 4.3 m up."""
    m = Model()
    m.lathe([(0.0, 0), (0.30, 0), (0.30, 0.18), (0.22, 0.26), (0.17, 0.62), (0.21, 0.70), (0.10, 0.80)], b.STONE, 8)
    m.lathe([(0.075, 0.75), (0.06, 2.2), (0.10, 2.25), (0.10, 2.34), (0.055, 2.4), (0.05, 4.55), (0.09, 4.6), (0.0, 4.95)], b.IRON, 8)
    m.lathe([(0.085, 2.27), (0.115, 2.295), (0.085, 2.32)], b.GOLD, 8)
    spots = [(0, 4.42 + 0.13 * np.sin(t * np.pi), -1.42 * t) for t in np.linspace(0, 1, 8)]
    curl = [(0, 3.75 + 0.62 * np.sin(t), -0.95 * (1 - np.cos(t))) for t in np.linspace(0.1, np.pi / 2, 7)]
    for path, r in ((spots, 0.035), (curl, 0.022)):
        for p, q in zip(path, path[1:]):
            m.tube(p, q, r, r, b.IRON, 5, False)
    m.blob(0, 4.42, -1.44, 0.07, b.GOLD, rows=4, cols=6)
    b.lantern(m, 0, 4.42, -1.3, 1.45)
    return m


def bench():
    """x 0 to 1.16, z -0.48 to 0, sat on facing +z."""
    m = Model()
    for i in range(3):
        m.box(0.58, 0.42, -0.10 - i * 0.14, 1.16, 0.05, 0.115, b.WOOD_LIGHT)
    for i in range(2):
        m.box(0.58, 0.58 + i * 0.17, -0.455, 1.16, 0.13, 0.04, b.WOOD_LIGHT)
    for x in (0.10, 1.06):
        m.box(x, 0, -0.07, 0.07, 0.42, 0.07, b.IRON)
        m.box(x, 0, -0.45, 0.07, 0.94, 0.06, b.IRON)
        m.box(x, 0.36, -0.25, 0.06, 0.06, 0.42, b.IRON)
        m.box(x, 0.62, -0.23, 0.07, 0.05, 0.44, b.WOOD)
        m.box(x, 0.46, -0.05, 0.05, 0.18, 0.05, b.IRON)
        m.blob(x, 0.97, -0.45, 0.05, b.GOLD, rows=4, cols=6)
    return m


def garland(half, seed):
    """Two posts either side of the street (z = -half and half) with a string
    of pennants and one of lanterns between them."""
    m = Model()
    for s in (-1, 1):
        m.lathe([(0.0, 0), (0.24, 0), (0.24, 0.3), (0.13, 0.42)], b.STONE, 8, 0, s * half)
        m.tube((0, 0.3, s * half), (0, 7.0, s * half), 0.09, 0.07, b.WOOD, 8)
        m.blob(0, 7.05, s * half, 0.14, b.GOLD, rows=5, cols=7)
        for y in (2.4, 5.9):
            m.lathe([(0.095, y), (0.12, y + 0.03), (0.12, y + 0.1), (0.095, y + 0.13)], b.GOLD, 8, 0, s * half)
    tints = ["7a2a2c", "2c3654", b.GOLD, "35583f", "4a3468"]
    for top, sag, n, lights in ((6.8, 1.0, 15, False), (6.0, 0.8, 5, True)):
        at = lambda t: np.array([0, top - sag * (1 - (2 * t - 1) ** 2), -half + 2 * half * t])
        ts = np.linspace(0, 1, 17)
        for p, q in zip(ts, ts[1:]):
            m.tube(at(p), at(q), 0.013, 0.013, b.IRON, 4, False)
        for i in range(n):
            t = (i + 0.5) / n
            p = at(t)
            if lights:
                b.lantern(m, 0, p[1], p[2], 1.1)
            else:
                w = 0.34
                tri = [p + (0, 0, -w), p + (0, 0, w), p + (0, -0.78, 0)]
                m.poly(tri, tints[(i + seed) % 5])
                m.poly(tri[::-1], tints[(i + seed) % 5])
    return m


def build():
    out = [("light-curved", lamp().write("kenney_city_roads/light-curved.glb", LAMP_SCALE, False)),
           ("bench", bench().write("kenney_furniture/bench.glb", BENCH, False))]
    for i in range(2):
        out.append(("garland%d" % i, garland(6.35, i * 2).write("props/garland%d.glb" % i, 1.0, False)))
    return out
