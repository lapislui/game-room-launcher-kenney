"""Builds the town's drawn buildings and trees: each has the same name, size and
front as the Kenney model it stands in for, so lots and hitboxes don't change.

    python3 tools/town/buildings.py     needs numpy and pillow

Writes assets/models/drawn/<kit>/<name>.glb and the shared town.png / town_night.png.
"""
import numpy as np

from kit import Model, save_pictures

CREAM, WHITE, PEACH, MUSTARD = "efdfc2", "f4ece0", "e8b591", "dfa94a"
BRICK, TEAL, NAVY, SAGE, SLATE = "b05a45", "3f8388", "34406a", "9ab48a", "7682a6"
WOOD, DARK, GOLD, METAL = "7d4c2f", "2b2d42", "d9a13b", "9aa3b8"
ROOFS = {"navy": ("34487a", "4a62a0"), "red": ("a94b39", "cb6a4e"), "grey": ("4a4d63", "666a84"), "teal": ("2b6b70", "3f8a8c")}
PAVE = "b9b2ac"
LEAF, LEAF_LIGHT = "3f8f4a", "6cb857"
UNIT = 8.0  # metres to one unit in the files


def window(m, x, y, z, w, h, frame, glass="pane", bars=1, sill=True, depth=0.08):
    """Faces +z; middle of its bottom at x, y, on a wall at z."""
    m.box(x, y - 0.07, z + depth / 2, w + 0.18, h + 0.14, depth, frame, "k")
    f = z + depth + 0.01
    a, b, c, d = x - w / 2, x + w / 2, y, y + h
    m.poly([(a, c, f), (b, c, f), (b, d, f), (a, d, f)], glass)
    # The slanting shine drawn glass has.
    s, t = min(w * 0.30, h * 0.4), min(w * 0.12, 0.2)
    f += 0.006
    m.poly([(a + w * 0.12, c + h * 0.18, f), (a + w * 0.12 + t, c + h * 0.18, f), (a + w * 0.12 + t + s, c + h * 0.85, f), (a + w * 0.12 + s, c + h * 0.85, f)], glass + "_shine")
    for i in range(bars):
        m.box(a + w * (i + 1) / (bars + 1), c, f, 0.07, h, 0.05, frame, "ktb")
    if sill:
        m.box(x, y - 0.17, z + 0.13, w + 0.36, 0.10, 0.26, frame, "k")


def flowers(m, x, y, z, w, seed):
    rng = np.random.default_rng(seed)
    m.box(x, y, z, w, 0.2, 0.26, WOOD, "k")
    for i in range(int(w / 0.22)):
        px = x - w / 2 + 0.14 + i * 0.22
        m.blob(px, y + 0.24, z, 0.13, LEAF, rows=4, cols=6)
        m.blob(px + rng.uniform(-0.04, 0.04), y + 0.34, z + 0.07, 0.065, str(rng.choice(["e8627c", "f2c14e", "f6e9ef"])), rows=4, cols=5)


def balcony(m, x, y, z, w, out, tint, rail, washing=0):
    m.box(x, y, z + out / 2, w, 0.14, out, tint, "k")
    m.box(x, y + 0.98, z + out - 0.04, w, 0.07, 0.08, rail, "")
    n = max(3, int(w / 0.3))
    for i in range(n + 1):
        m.box(x - w / 2 + 0.04 + (w - 0.08) * i / n, y + 0.14, z + out - 0.04, 0.045, 0.84, 0.045, rail, "tb")
    for side in (-1, 1):
        m.box(x + side * (w / 2 - 0.035), y + 0.98, z + out / 2, 0.07, 0.07, out, rail, "k")
        m.box(x + side * (w / 2 - 0.035), y + 0.14, z + out / 2, 0.05, 0.4, out, rail, "k")
    if washing:
        rng = np.random.default_rng(washing)
        m.tube((x - w / 2 + 0.1, y + 1.9, z + out * 0.6), (x + w / 2 - 0.1, y + 1.9, z + out * 0.6), 0.018, 0.018, METAL, 5, False)
        for i in range(int(w / 0.75)):
            cx, ww, hh = x - w / 2 + 0.5 + i * 0.72, rng.uniform(0.35, 0.55), rng.uniform(0.5, 0.8)
            m.box(cx, y + 1.9 - hh, z + out * 0.6, ww, hh, 0.03, str(rng.choice(["f4f1ea", "e8627c", "6fa8dc", "f2c14e"])))


def cooler(m, x, y, z):
    """An air conditioner's outside half."""
    m.box(x, y, z + 0.16, 0.8, 0.55, 0.32, "e6e8ee", "k")
    m.tube((x - 0.12, y + 0.28, z + 0.32), (x - 0.12, y + 0.28, z + 0.335), 0.21, 0.21, "a9b0c2", 10)
    m.tube((x - 0.12, y + 0.28, z + 0.335), (x - 0.12, y + 0.28, z + 0.345), 0.06, 0.06, DARK, 6)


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


def lantern(m, x, y, z, tint="d8432f"):
    m.lathe([(0.07, y - 0.44), (0.16, y - 0.38), (0.19, y - 0.22), (0.16, y - 0.06), (0.07, y)], tint, 9, x, z)
    for h in (y - 0.46, y - 0.02):
        m.tube((x, h, z), (x, h + 0.05, z), 0.08, 0.08, DARK, 7)


def vending(m, x, z, tint, turn=0.0):
    m.box(x, 0, z + 0.36, 0.95, 1.85, 0.72, tint, "bk")
    f = z + 0.73
    m.poly([(x - 0.4, 0.95, f), (x + 0.4, 0.95, f), (x + 0.4, 1.72, f), (x - 0.4, 1.72, f)], "shop_shine")
    for r in range(2):
        for i in range(5):
            m.box(x - 0.32 + i * 0.16, 1.02 + r * 0.36, f + 0.01, 0.09, 0.24, 0.02, ["d8432f", "f2c14e", "3f8388", "f4ece0", "6fa8dc"][(i + r * 2) % 5], "k")
    m.box(x, 0.28, f, 0.6, 0.22, 0.03, DARK, "k")
    m.box(x + 0.3, 0.62, f, 0.14, 0.2, 0.03, METAL, "k")


def blade_sign(m, x, y, z, tall, tint, seed):
    """An upright sign standing out from the wall, with a picture on each side."""
    m.box(x, y, z + 0.45, 0.2, tall, 0.7, tint)
    m.box(x, y - 0.06, z + 0.45, 0.26, 0.08, 0.78, GOLD)
    m.box(x, y + tall, z + 0.45, 0.26, 0.08, 0.78, GOLD)
    for h in (y + 0.25, y + tall - 0.3):
        m.box(x, h, z + 0.06, 0.08, 0.08, 0.12, METAL)
    rng = np.random.default_rng(seed)
    n = max(2, int(tall / 0.62))
    for side in (-1, 1):
        for i in range(n):
            cy, cz = y + tall * (i + 0.5) / n, z + 0.45
            sx = x + side * 0.115
            for _ in range(3):  # brush strokes: letters from nowhere
                w, h = (0.4, 0.07) if rng.random() < 0.55 else (0.07, 0.36)
                oy, oz = rng.uniform(-0.14, 0.14), rng.uniform(-0.1, 0.1)
                m.box(sx, cy + oy - h / 2, cz + oz, 0.02, h, w, "f8f2e4", "l" if side > 0 else "r")


def roof_things(m, w, d, h, seed):
    rng = np.random.default_rng(seed)
    side = 1 if rng.random() < 0.5 else -1
    x, z = side * w * 0.24, -d * 0.16
    r = min(0.8, w * 0.13)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(x + a * r * 0.7, h, z + b * r * 0.7, 0.1, 0.7, 0.1, METAL, "b")
    m.lathe([(0, h + 0.7), (r, h + 0.7), (r, h + 1.9), (r * 0.9, h + 2.0), (0, h + 2.3)], "c9d4e6", 12, x, z)
    ax = -side * w * 0.3
    m.tube((ax, h, 0), (ax, h + 2.0, 0), 0.03, 0.02, METAL, 5)
    for i in range(4):
        m.box(ax, h + 1.2 + i * 0.22, 0, 0.75 - i * 0.12, 0.035, 0.035, METAL)
    cooler(m, -side * w * 0.12, h, -d * 0.3)


def upper_windows(m, w, d, y, floors, spec, front, seed):
    """Rows of windows (and balconies) on the front, plainer ones on the other sides."""
    rng = np.random.default_rng(seed)
    n = max(2, int(round((w - 0.6) / 2.5)))
    step = (w - 0.8) / n
    for f in range(floors):
        fy = y + f * 3.2
        for i in range(n):
            x = -w / 2 + 0.4 + step * (i + 0.5)
            lit = "pane" if rng.random() < 0.65 else "dim"
            if f == 0 and floors > 1:  # above the name board
                window(m, x, 5.05, front, step * 0.56, 1.05, spec["frame"], lit)
            elif spec.get("balcony") and (i + f) % 2 == 0:
                window(m, x, fy + 0.18, front, step * 0.62, 2.1, spec["frame"], lit, 1, False)
                balcony(m, x, fy, front, step * 0.94, 0.85, spec["trim"], spec["rail"], seed * 7 + i + f * 10 if rng.random() < 0.6 else 0)
            else:
                window(m, x, fy + 0.95, front, step * 0.56, 1.35, spec["frame"], lit)
                if rng.random() < 0.45:
                    flowers(m, x, fy + 0.8, front + 0.22, step * 0.6, seed + i + f * 9)
                elif rng.random() < 0.4:
                    cooler(m, x + step * 0.1, fy + 0.12, front)
    for turn, wide, deep in ((np.pi, w, d / 2), (np.pi / 2, d, w / 2), (-np.pi / 2, d, w / 2)):
        keep = m.place.copy()
        m.at(0, 0, 0, turn)
        k = max(1, int(round(wide / 3.4)))
        for f in range(floors):
            for i in range(k):
                window(m, -wide / 2 + wide * (i + 0.5) / k, y + f * 3.2 + 0.95, deep - 0.1, 1.15, 1.25, spec["frame"], "pane" if rng.random() < 0.5 else "dim")
        m.place = keep


def shop(w, h, d, spec, seed):
    """A city building: a shop below, flats or offices above."""
    m = Model()
    rng = np.random.default_rng(seed)
    front = d / 2 - 0.1
    wall, trim, frame = spec["wall"], spec["trim"], spec["frame"]
    ground = 3.2
    tile = spec.get("tile")
    rise = 1.5 if tile else 0
    top = h - rise - (0 if tile else 0.45)
    # The body, in two halves so the ground floor can be another colour. No
    # front wall behind the shop's glass: some of these you can walk into.
    door, pier = 2.1, 0.35
    m.box(0, 0, 0, w - 0.2, ground, d - 0.2, spec.get("base", wall), "tbf")
    m.box(0, ground, 0, w - 0.2, top - ground, d - 0.2, wall, "b")
    base = spec.get("base", wall)
    half = w / 2 - 0.1
    for side in (-1, 1):
        a, b = door / 2, half - pier  # the shop window
        x, ww = side * (a + b) / 2, b - a
        m.box(side * (half - pier / 2), 0, front - 0.12, pier, ground, 0.26, base, "tb")
        m.box(side * (door / 2 - 0.0), 0, front - 0.08, 0.14, ground - 0.35, 0.2, trim, "tb")
        m.box(x, 0, front - 0.1, ww, 0.55, 0.24, trim, "b")
        window(m, x, 0.62, front - 0.12, ww - 0.12, 1.95, trim, "shop", 1 if ww < 3 else 2, True)
    m.box(0, 2.62, front - 0.1, 2 * half, ground - 2.62, 0.24, base, "tb")
    # The door: glass, with a cloth hung over it.
    window(m, 0, 0.12, front - 0.2, door - 0.2, 2.4, trim, "shop", 1, False)
    for i in range(4):
        x = -0.78 + i * 0.52
        m.box(x, 1.98, front + 0.12, 0.49, 0.62, 0.02, spec["cloth"], "")
    m.box(0, 2.6, front + 0.12, 2.15, 0.05, 0.05, WOOD)
    # The board the shop's name goes on.
    m.box(0, 3.55, front + 0.06, w - 0.5, 1.1, 0.16, spec["board"], "k")
    for y in (3.5, 4.65):
        m.box(0, y, front + 0.09, w - 0.4, 0.09, 0.24, GOLD, "k")
    awning(m, 0, 3.42, front, w - 0.5, 1.0, spec["cloth"])
    for side in (-1, 1):
        lantern(m, side * (door / 2 + 0.45), 2.72, front + 0.75, spec.get("lamp", "d8432f"))
    for f in range(1, int(round((top - ground) / 3.2)) + 1):  # a line at each floor
        y = ground + f * 3.2
        if y < top - 0.5:
            m.box(0, y - 0.1, 0, w - 0.04, 0.14, d - 0.04, trim, "")
    floors = max(0, int((top - ground + 0.15) // 3.2)) if top - ground > 2.8 else 0
    if floors:
        # A single floor sits higher, clear of the name board.
        upper_windows(m, w, d, ground + (0.95 if floors == 1 else 0.0), floors, spec, front, seed)
    if spec.get("blade"):
        side = spec["blade"]
        blade_sign(m, side * (half - 0.25), 4.9, front, min(3.4, top - 5.2), spec["cloth"], seed)
    if tile:
        m.box(0, top - 0.08, 0, w - 0.05, 0.16, d - 0.05, trim, "")
        tiled(m, -w / 2 + 0.1, w / 2 - 0.1, -d / 2 + 0.1, d / 2 - 0.1, top, rise - 0.15, tile, spec.get("ridge", "x"), hip=spec.get("hip", 0.0))
    else:
        t = 0.24
        m.box(0, top, d / 2 - t / 2, w, 0.45, t, trim, "")
        m.box(0, top, -d / 2 + t / 2, w, 0.45, t, trim, "")
        for side in (-1, 1):
            m.box(side * (w / 2 - t / 2), top, 0, t, 0.45, d, trim, "")
        m.box(0, top, 0, w - 0.3, 0.03, d - 0.3, "8a8fa6", "b")
        roof_things(m, w, d, top, seed)
    if spec.get("vend"):
        vending(m, spec["vend"] * (half - 0.75), front + 0.02, spec.get("vend_tint", "d8432f"))
    for side in (-1, 1):  # pots by the door
        if not spec.get("vend") == side:
            x = side * (half - 0.5)
            m.lathe([(0.0, 0), (0.17, 0), (0.24, 0.42), (0.2, 0.42), (0, 0.36)], "b5654a", 9, x, front + 0.42)
            m.blob(x, 0.72, front + 0.42, 0.33, LEAF_LIGHT if rng.random() < 0.5 else LEAF, 1.15, 0.25, seed + side)
    return m


def tower(w, h, d, wall, trim, seed):
    """Glass and stone, stepping in once on the way up."""
    m = Model()
    rng = np.random.default_rng(seed)
    step = h * 0.72
    m.box(0, 0, 0, w, 4.6, d, trim, "b")
    m.box(0, 4.6, 0, w - 0.5, step - 4.6, d - 0.5, wall, "b")
    m.box(0, step, 0, w - 2.2, h - step - 1.2, d - 2.2, wall, "b")
    m.box(0, step, 0, w - 0.3, 0.3, d - 0.3, trim, "b")
    m.box(0, h - 1.2, 0, w - 1.8, 0.4, d - 1.8, GOLD, "")
    m.box(0, h - 0.8, 0, w - 3.6, 0.8, d - 3.6, trim, "b")
    for turn, wide, deep in ((0, w, d), (np.pi, w, d), (np.pi / 2, d, w), (-np.pi / 2, d, w)):
        m.at(0, 0, 0, turn)
        window(m, 0, 0.3, deep / 2 - 0.05, wide - 1.6, 3.4, GOLD, "shop", 4, False)
        y = 5.4
        while y < h - 3.8:
            inset = 0.5 if y + 2.6 < step else 2.2
            if y + 2.6 >= step and y < step + 0.5:
                y = step + 0.6
                continue
            n = 4 if inset < 1 else 3
            ww = (wide - inset - 0.7) / n
            for i in range(n):
                window(m, -(wide - inset - 0.7) / 2 + ww * (i + 0.5), y, (deep - inset) / 2 - 0.03, ww - 0.28, 2.1, trim, "pane" if rng.random() < 0.6 else "dim", 0, False, 0.06)
            y += 3.2
    m.at()
    return m


def house(w, h, d, spec, seed):
    """A two-floor family house (or one floor when it's low) with a tiled roof."""
    m = Model()
    rng = np.random.default_rng(seed)
    wall, trim, frame, kind = spec["wall"], spec["trim"], spec["frame"], spec["tile"]
    W, D = w - 0.7, d - 0.9  # room for the eaves
    front = D / 2
    two = h > 6.6
    rise = 1.9 if two else 1.7
    top = h - rise - 0.2
    m.box(0, 0, 0, W + 0.1, 0.35, D + 0.1, "a7a2ae", "b")
    m.box(0, 0.35, 0, W, top - 0.35, D, wall, "b")
    if spec.get("boards"):  # dark timber on the lower half
        m.box(0, 0.35, 0, W + 0.08, 1.0, D + 0.08, spec["boards"], "b")
    side = 1 if seed % 2 else -1
    # The porch: a step, a sliding door, a little roof on two posts.
    px = side * W * 0.2
    m.box(px, 0, front + 0.75, 2.4, 0.18, 1.5, PAVE, "b")
    m.box(px, 0.18, front + 0.4, 2.0, 0.17, 0.8, PAVE, "b")
    window(m, px, 0.4, front, 1.7, 2.15, spec["door"], "dim", 3, False)
    for a in (-1, 1):
        m.box(px + a * 1.05, 0.18, front + 1.15, 0.13, 2.45, 0.13, WOOD, "b")
    tiled(m, px - 1.2, px + 1.2, front - 0.1, front + 1.25, 2.65, 0.55, kind, "z", 0.18, 0.1)
    m.poly([(px - 1.2, 2.62, front + 1.27), (px + 1.2, 2.62, front + 1.27), (px, 3.2, front + 1.27)], WHITE)
    lantern(m, px + 0.8, 2.55, front + 0.95, "f2c14e")
    # The big window onto the garden, on the porch's other side.
    gx = -side * W * 0.25
    window(m, gx, 0.65, front, W * 0.36, 1.8, frame, "pane", 3)
    m.box(gx, 0.3, front + 0.45, W * 0.42, 0.14, 0.9, WOOD, "k")
    flowers(m, gx, 0, front + 1.0, W * 0.36, seed)
    if two:
        y = 3.45
        m.box(0, y - 0.1, 0, W + 0.12, 0.14, D + 0.12, trim, "")
        window(m, gx, y + 0.2, front, W * 0.3, min(2.0, top - y - 0.5), frame, "pane", 1, False)
        balcony(m, gx, y, front, W * 0.44, 0.95, trim, spec["rail"], seed * 3 if top > 5.6 else 0)
        window(m, px, y + 0.75, front, 1.5, min(1.3, top - y - 1.0), frame, "dim")
        flowers(m, px, y + 0.58, front + 0.24, 1.6, seed + 4)
    for turn, wide, deep in ((np.pi, W, D / 2), (np.pi / 2, D, W / 2), (-np.pi / 2, D, W / 2)):
        m.at(0, 0, 0, turn)
        for f in range(2 if two else 1):
            for i in (-1, 1):
                fy = 1.35 if f == 0 else 4.2
                window(m, i * wide * 0.24, fy, deep, 1.2, min(1.2, top - fy - 0.35), frame, "pane" if rng.random() < 0.6 else "dim")
        if turn != np.pi:
            cooler(m, 0, 0.36, deep)
        m.at()
    along = spec.get("ridge", "x")
    tiled(m, -W / 2, W / 2, -D / 2, D / 2, top, rise, kind, along, 0.42, hip=spec.get("hip", 0.0))
    if not spec.get("hip"):
        for a in (-1, 1):  # the gables
            if along == "x":
                g = [(a * W / 2, top - 0.01, D / 2), (a * W / 2, top - 0.01, -D / 2), (a * W / 2, top + rise - 0.05, 0)]
            else:
                g = [(-W / 2, top - 0.01, a * D / 2), (W / 2, top - 0.01, a * D / 2), (0, top + rise - 0.05, a * D / 2)]
            m.poly(g if a > 0 else g[::-1], wall)
        if along == "z":
            window(m, 0, top + 0.35, D / 2, 0.9, 0.7, frame, "pane", 1)
    if two:  # a chimney or an aerial
        x = -side * W * 0.3
        m.tube((x, top + 0.8, -D * 0.2), (x, h + 0.9, -D * 0.2), 0.03, 0.02, METAL, 5)
        for i in range(3):
            m.box(x, h + 0.3 + i * 0.2, -D * 0.2, 0.7 - i * 0.12, 0.035, 0.035, METAL)
    return m


def tree(h, kind, seed):
    """Round heaps of leaves on a bent trunk."""
    m = Model()
    rng = np.random.default_rng(seed)
    tints = {"cherry": ("e88fae", "f7b7cb", "fbd3de"), "green": ("3b8547", "58a84f", "86c95e")}[kind]
    bark = "6b4636"
    top = h * 0.46
    lean = rng.uniform(-0.12, 0.12, 2)
    mid = np.array([lean[0], top * 0.55, lean[1]])
    tip = np.array([lean[0] * 0.2, top, lean[1] * 0.2])
    m.tube((0, 0, 0), (0, 0.18, 0), 0.24, 0.17, bark, 8, False)
    m.tube((0, 0.18, 0), mid, 0.17, 0.13, bark, 8, False)
    m.tube(mid, tip, 0.13, 0.1, bark, 8, False)
    r = h * 0.19
    spots = [(0, h - r * 1.05, 0, r)]
    for i in range(5):
        t = i / 5 * 2 * np.pi + rng.uniform(-0.3, 0.3)
        spots.append((np.cos(t) * r * 0.95, h * rng.uniform(0.52, 0.66), np.sin(t) * r * 0.95, r * rng.uniform(0.72, 0.95)))
    for i, (x, y, z, s) in enumerate(spots):
        m.tube(tip, (x, y, z), 0.07, 0.03, bark, 5, False)
        m.blob(x, y, z, s, tints[1], 0.86, 0.22, seed + i, 6, 9)
        m.blob(x * 1.05, y - s * 0.24, z * 1.05, s * 0.93, tints[0], 0.8, 0.22, seed + i + 20, 5, 9)
        m.blob(x - s * 0.16, y + s * 0.36, z + s * 0.1, s * 0.66, tints[2], 0.8, 0.22, seed + i + 40, 5, 8)
    return m


def look(wall, trim, tile=None, **more):
    return {"wall": wall, "trim": trim, "frame": more.pop("frame", trim), "rail": more.pop("rail", DARK), "tile": tile, **more}


CITY = {
    "building-a": ((0.884, 1.293, 0.94), look(CREAM, WOOD, cloth="d8432f", board="4a2a24", blade=1, vend=-1, balcony=True, base=BRICK)),
    "building-c": ((0.884, 0.893, 1.09), look(PEACH, WOOD, "red", cloth="b5553a", board="5a3526", base=WHITE, ridge="z")),
    "building-d": ((0.84, 1.293, 0.9), look(SAGE, NAVY, cloth="3f8388", board=NAVY, base=CREAM, blade=-1)),
    "building-e": ((1.64, 0.893, 1.008), look("5a4a86", DARK, cloth="8a4fd0", board=DARK, base="453a6e", frame=GOLD, vend=1, vend_tint="6fa8dc", lamp="f2c14e")),
    "building-g": ((0.97, 1.693, 0.922), look(WHITE, TEAL, cloth="3f9a62", board="1f4a3a", base=WHITE, blade=1, balcony=True)),
    "building-h": ((0.884, 1.293, 1.008), look(SLATE, NAVY, cloth="2f6fb8", board="1d2747", base=NAVY, blade=-1, vend=1, frame=WHITE)),
    "building-i": ((1.24, 1.68, 1.302), look(CREAM, NAVY, "navy", cloth="34487a", board=NAVY, base=WHITE, hip=2.2)),
    "building-j": ((2.084, 1.693, 1.34), look(BRICK, WHITE, "navy", cloth="34487a", board="3a2a30", base="8e4637", balcony=True, frame=WHITE, vend=1, rail=WHITE)),
    "building-k": ((2.084, 1.47, 0.942), look(MUSTARD, WOOD, "grey", cloth="c0392f", board="4a2a24", base=CREAM, vend=-1, vend_tint="3f8388")),
    "building-l": ((1.37, 2.27, 1.402), look(TEAL, WHITE, cloth="d8432f", board="1f4448", base=WHITE, balcony=True, rail=WHITE, blade=1)),
    "building-n": ((2.32, 2.48, 1.82), look(WHITE, NAVY, "navy", cloth="34487a", board=NAVY, base=CREAM, hip=3.0)),
}
HOMES = {
    "a": (1.3, 0.834, 1.028), "c": (1.286, 1.034, 1.028), "d": (1.756, 1.238, 1.028), "e": (1.3, 1.138, 1.028), "h": (1.3, 0.738, 0.916),
    "i": (1.286, 0.738, 1.028), "j": (1.37, 1.038, 0.916), "k": (0.921, 1.15, 1.02), "l": (1.034, 1.049, 1.02), "o": (1.27, 1.138, 1.028),
    "p": (1.24, 0.918, 0.99), "q": (1.24, 0.918, 0.886), "r": (1.028, 1.141, 1.02)}
HOME_LOOKS = [
    look(CREAM, WOOD, "navy", door=WOOD, boards="8a5a3a"), look(WHITE, NAVY, "red", door=NAVY, rail=WHITE), look(PEACH, WOOD, "grey", door=WOOD, hip=2.0),
    look(WHITE, WOOD, "teal", door=TEAL, boards=SLATE), look(SAGE, WHITE, "navy", door=WOOD, frame=WHITE), look(CREAM, WOOD, "red", door="a94b39", boards="8a5a3a"),
    look("d9e2ee", NAVY, "navy", door=NAVY, hip=2.0, rail=WHITE)]


def main():
    done = []
    for name, (size, spec) in CITY.items():
        done.append((name, shop(*(np.array(size) * UNIT), spec, 11 + len(done)).write(f"kenney_city_commercial/{name}.glb", UNIT)))
    for name, size, wall, trim in (("building-skyscraper-b", (1.36, 4.48, 1.36), "d9e2ee", NAVY), ("building-skyscraper-d", (1.28, 5.47, 1.388), CREAM, BRICK)):
        done.append((name, tower(*(np.array(size) * UNIT), wall, trim, 5).write(f"kenney_city_commercial/{name}.glb", UNIT)))
    for i, (key, size) in enumerate(HOMES.items()):
        w, h, d = np.array(size) * UNIT
        spec = dict(HOME_LOOKS[i % len(HOME_LOOKS)])
        if w < d + 0.6 and not spec.get("hip"):
            spec["ridge"] = "z"
        done.append(("type-" + key, house(w, h, d, spec, i + 1).write(f"kenney_city_suburban/building-type-{key}.glb", UNIT)))
    for name, h, kind in (("tree-large", 0.767, "cherry"), ("tree-small", 0.567, "green")):
        done.append((name, tree(h * UNIT, kind, 3).write(f"kenney_city_suburban/{name}.glb", UNIT)))
    save_pictures()
    for name, (triangles, low, high) in done:
        print(f"{name:24} {triangles:6} triangles  {low} .. {high}")


if __name__ == "__main__":
    main()
