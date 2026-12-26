"""Builds the island's wild trees, rocks, bushes and grasses in the drawn style.
There are hundreds of each, so they're kept small, and each is fitted to the box
of the Kenney model it stands in for: Nature then plants everything exactly where
it did before. Built by buildings.py."""
import numpy as np

from kit import Model

BARK, BARK_DARK = "5b4034", "412d27"
GREENS = {"oak": ("2f4f38", "557546", "41633d"), "round": ("38583a", "6f8a45", "4e6e3c"), "gold": ("6b5a2c", "b3924a", "8c7638")}
PINE = ("23423a", "4c7050", "335746")
ROCK, ROCK_LIGHT, MOSS = "696469", "8a8488", "5f7d45"
# name -> size (x, y, z), middle (x, z) of the Kenney model, in its own units
BOXES = {
    "tree_oak": ((0.641, 1.226, 0.740), (0, 0)), "tree_default": ((0.755, 1.708, 0.654), (0, 0)), "tree_detailed": ((0.847, 1.332, 0.762), (-0.009, 0.009)),
    "tree_pineTallA": ((0.386, 1.530, 0.392), (0.014, 0.002)), "tree_pineTallB": ((0.386, 1.935, 0.392), (0.014, 0.002)), "tree_pineRoundA": ((0.617, 1.366, 0.712), (0, 0)),
    "stone_largeA": ((0.785, 0.260, 1.015), (0, 0)), "stone_largeB": ((0.767, 0.430, 1.015), (0, 0)), "stone_largeC": ((1.064, 0.321, 1.016), (0, 0)),
    "plant_bush": ((0.396, 0.244, 0.396), (0, 0)), "plant_bushLarge": ((0.374, 0.243, 0.336), (0, 0)), "plant_bushDetailed": ((0.603, 0.360, 0.603), (0, 0)),
    "plant_bushSmall": ((0.383, 0.207, 0.336), (0, 0)), "grass_large": ((0.409, 0.254, 0.408), (0.005, -0.008)), "grass_leafsLarge": ((0.476, 0.143, 0.487), (-0.004, 0.001))}


def tuft(m, at, out, size, tint, rng):
    """One leaf standing off a clump, lit like the clump."""
    side = np.cross(out, rng.normal(size=3))
    side /= np.linalg.norm(side)
    up = np.cross(out, side)
    p = [at - side * size * 0.5, at - up * size * 0.45, at + side * size * 0.5, at + up * size + out * size * 0.3]
    order = [(0, 1, 2), (0, 2, 3)]
    if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), out) < 0:
        order = [(0, 2, 1), (0, 3, 2)]
    m._add(p, [out] * 4, order, tint)


def clump(m, x, y, z, r, tints, rng, n, tall=0.8, rows=5, cols=8, size=0.34):
    m.blob(x, y, z, r, tints[0], tall, rows=rows, cols=cols)
    for _ in range(n):
        v = rng.normal(size=3)
        v[1] = abs(v[1]) * 0.9 - 0.25
        v /= np.linalg.norm(v)
        k = v[1] + rng.uniform(-0.3, 0.3)
        tuft(m, np.array([x, y, z]) + v * r * (1, tall, 1) * 1.02, v, r * size * rng.uniform(0.8, 1.25), tints[1] if k > 0.45 else tints[2] if k > -0.05 else tints[0], rng)


def broadleaf(tints, seed, high, clumps):
    """high: where the leaves start. clumps: (turn, out, up, size)."""
    m = Model()
    rng = np.random.default_rng(seed)
    bend = np.array([rng.uniform(-0.14, 0.14), high * 0.55, rng.uniform(-0.14, 0.14)])
    m.tube((0, 0, 0), bend, 0.27, 0.17, BARK, 6, False)
    m.tube(bend, (0, high + 0.5, 0), 0.17, 0.10, BARK, 6, False)
    for i in range(3):
        a = i * 2.1 + 0.4
        m.tube((0, 0.20, 0), (np.sin(a) * 0.45, 0.0, np.cos(a) * 0.45), 0.12, 0.05, BARK_DARK, 4, False)
    for turn, out, up, size in clumps:
        x, z = np.sin(turn) * out, np.cos(turn) * out
        if out > 0.5:
            m.tube((0, high * 0.8, 0), (x * 0.8, up - 0.1, z * 0.8), 0.07, 0.04, BARK, 4, False)
        clump(m, x, up, z, size, tints, rng, 17)
    return m


def fir(tiers, seed, wide=1.35, high=6.4, round_=False):
    """Skirts of needles, each with a ragged, drooping hem."""
    m = Model()
    rng = np.random.default_rng(seed)
    m.tube((0, 0, 0), (0, high * 0.5, 0), 0.17, 0.10, BARK_DARK, 6, False)
    n = 9
    for t in range(tiers):
        k = t / tiers
        y = high * (0.16 + 0.80 * k)
        r = wide * ((1 - k) ** 0.8 if not round_ else np.sin(np.pi * (0.30 + 0.62 * k)))
        tall = high * (0.30 if t < tiers - 1 else 0.24)
        spin = rng.uniform(0, 1)
        hem = []
        for i in range(n * 2):
            a = (i / (n * 2) + spin) * 2 * np.pi
            q = r * (rng.uniform(0.92, 1.08) if i % 2 == 0 else 0.70)
            hem.append((np.sin(a) * q, y - (0.16 * r if i % 2 == 0 else 0.0), np.cos(a) * q))
        tip = np.array([0, y + tall, 0])
        for i in range(n * 2):
            p, q = np.array(hem[i]), np.array(hem[(i + 1) % (n * 2)])
            mid = (p + q) / 2
            out = np.array([mid[0], r * 0.55, mid[2]])
            out /= np.linalg.norm(out)
            m._add([p, q, tip], [out] * 3, [(0, 1, 2)], PINE[2] if i % 4 < 2 else PINE[0])
            if i % 2 == 0:  # a light edge on every other branch
                a, c = p + (tip - p) * 0.02, q + (tip - q) * 0.10
                m._add([a + out * 0.02, c + out * 0.02, p + (tip - p) * 0.42 + out * 0.02], [out] * 3, [(0, 1, 2)], PINE[1])
        m._add([*hem, (0, y + 0.1 * tall, 0)], [(0, -1, 0)] * (n * 2 + 1), [((i + 1) % (n * 2), i, n * 2) for i in range(n * 2)], PINE[0])
    return m


def rock(seed, lumps):
    """Faceted stone, moss on top. lumps: (x, z, wide, high, long)."""
    m = Model()
    rng = np.random.default_rng(seed)
    for x, z, w, h, d in lumps:
        n = 7
        a = np.arange(n) / n * 2 * np.pi + rng.uniform(0, 1)
        rings = []
        for k, y in ((1.0, 0.0), (0.98, 0.42), (0.66, 0.86)):
            q = k * rng.uniform(0.86, 1.1, n)
            rings.append(np.stack([x + np.sin(a) * q * w, np.full(n, y * h) + (rng.uniform(-0.07, 0.07, n) * h if y else 0), z + np.cos(a) * q * d], 1))
        top = np.array([x + rng.uniform(-0.1, 0.1) * w, h, z + rng.uniform(-0.1, 0.1) * d])
        for i in range(2):
            for j in range(n):
                k = (j + 1) % n
                shade = ROCK_LIGHT if (j + i + seed) % 3 == 0 else ROCK
                m.poly([rings[i][j], rings[i][k], rings[i + 1][k]], shade)
                m.poly([rings[i][j], rings[i + 1][k], rings[i + 1][j]], shade)
        for j in range(n):
            m.poly([rings[2][j], rings[2][(j + 1) % n], top], MOSS if (j + seed) % 7 < 4 else ROCK_LIGHT)
    return m


def shrub(seed, clumps, tints, berries=None):
    m = Model()
    rng = np.random.default_rng(seed)
    for x, z, r in clumps:
        clump(m, x, r * 0.62, z, r, tints, rng, 12, 0.85, 4, 7, 0.42)
    if berries:
        for _ in range(7):
            x, z, r = clumps[rng.integers(len(clumps))]
            v = rng.normal(size=3)
            v[1] = abs(v[1]) + 0.3
            v /= np.linalg.norm(v)
            m.blob(x + v[0] * r, r * 0.62 + v[1] * r * 0.88, z + v[2] * r, 0.055, berries, rows=3, cols=5)
    return m


def blades(seed, n, tall, spread, wide, tints, flower=None):
    """Arching leaves out of one spot, seen from both sides."""
    m = Model()
    rng = np.random.default_rng(seed)
    for i in range(n):
        a = i / n * 2 * np.pi + rng.uniform(-0.2, 0.2)
        out, side = np.array([np.sin(a), 0, np.cos(a)]), np.array([np.cos(a), 0, -np.sin(a)])
        h, s = tall * rng.uniform(0.75, 1.1), spread * rng.uniform(0.7, 1.05)
        path = [out * s * 0.08, out * s * 0.42 + (0, h * 0.75, 0), out * s * 0.78 + (0, h * 0.9, 0), out * s + (0, h * 0.62, 0)]
        w = [wide * 0.5, wide, wide * 0.7, 0.0]
        up = np.array([0, 1.0, 0]) * 0.8 + out * 0.5
        up /= np.linalg.norm(up)
        for k in range(3):
            q = [path[k] - side * w[k], path[k] + side * w[k], path[k + 1] + side * w[k + 1], path[k + 1] - side * w[k + 1]]
            tint = tints[1] if (i + k) % 3 == 0 else tints[2] if k else tints[0]
            faces = [(0, 1, 2), (0, 2, 3)] if k < 2 else [(0, 1, 2)]
            m._add(q, [up] * 4, faces, tint)
            m._add(q, [up] * 4, [f[::-1] for f in faces], tint)
    if flower:
        for i in range(3):
            a = i * 2.2 + 0.5
            p = np.array([np.sin(a) * spread * 0.35, 0, np.cos(a) * spread * 0.35])
            m.tube(p * 0.3, p + (0, tall * 1.25, 0), 0.012, 0.010, tints[2], 3, False)
            m.blob(p[0], tall * 1.3, p[2], spread * 0.13, flower, 0.7, rows=3, cols=5)
    return m


def fit(m, name):
    """Stretches it to the Kenney model's box."""
    (w, h, d), (cx, cz) = BOXES[name]
    p = np.concatenate(m.points)
    lo, hi = p.min(0), p.max(0)
    grow = np.array([w, h, d]) / (hi - lo)
    move = np.array([cx - w / 2, 0, cz - d / 2])
    m.points = [(q - lo) * grow + move for q in m.points]
    lean = 1 / (grow / grow.mean())
    m.normals = [(q * lean) / np.maximum(np.linalg.norm(q * lean, axis=1, keepdims=True), 1e-9) for q in m.normals]
    return m


def build():
    made = {
        "tree_oak": broadleaf(GREENS["oak"], 1, 2.0, [(0.0, 0.0, 4.35, 1.0), (0.3, 1.05, 3.5, 0.85), (2.3, 1.1, 3.25, 0.85), (4.4, 1.05, 3.6, 0.80)]),
        "tree_default": broadleaf(GREENS["round"], 2, 2.3, [(0.0, 0.0, 4.75, 0.90), (0.9, 0.85, 3.75, 0.80), (3.0, 0.85, 3.45, 0.85), (5.1, 0.8, 4.0, 0.72)]),
        "tree_detailed": broadleaf(GREENS["gold"], 3, 1.9, [(0.0, 0.1, 4.15, 0.92), (0.5, 1.15, 3.3, 0.78), (2.0, 1.1, 2.95, 0.72), (3.5, 1.1, 3.5, 0.78), (5.1, 1.1, 3.0, 0.72)]),
        "tree_pineTallA": fir(4, 4), "tree_pineTallB": fir(5, 5, 1.3, 7.2), "tree_pineRoundA": fir(4, 6, 1.7, 5.4, True),
        "stone_largeA": rock(1, [(0, 0.05, 0.40, 0.26, 0.42), (0.18, -0.36, 0.18, 0.14, 0.18)]), "stone_largeB": rock(2, [(0, 0, 0.38, 0.43, 0.40), (-0.16, 0.36, 0.20, 0.20, 0.18)]),
        "stone_largeC": rock(4, [(-0.14, 0, 0.42, 0.32, 0.44), (0.36, 0.14, 0.22, 0.20, 0.24)]),
        "plant_bush": shrub(1, [(0, 0, 1.0), (0.7, 0.3, 0.62)], GREENS["oak"]), "plant_bushLarge": shrub(2, [(0, 0, 1.0), (-0.65, 0.25, 0.65)], GREENS["round"], "a8405a"),
        "plant_bushDetailed": shrub(3, [(0, 0, 1.0), (0.75, 0.2, 0.70), (-0.5, -0.55, 0.65)], ("4a5a34", "8a9a4a", "66793e"), "d8c6c0"),
        "plant_bushSmall": blades(5, 9, 0.5, 0.9, 0.12, GREENS["round"], "b9808d"), "grass_large": blades(6, 11, 0.8, 0.75, 0.07, GREENS["round"]), "grass_leafsLarge": blades(7, 8, 0.45, 1.0, 0.15, GREENS["oak"])}
    return [(name, fit(m, name).write("kenney_nature_kit/%s.glb" % name, 1.0, False)) for name, m in made.items()]
