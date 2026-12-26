"""Builds the town's motor carriages (and the working vehicles) to stand in for Kenney's Car Kit:
same file names, same size, same wheel names, front at +z.

    python3 tools/town/vehicles.py      needs numpy and pillow

Writes assets/models/drawn/kenney_car_kit/*.glb and assets/models/drawn/cars.png.
Units are the kit's own (the game shows them 1.3 times larger).
"""
import numpy as np

from kit import Model, save_pictures, write_parts

GLASS, SHINE, BLACK, DARK = "46566a", "8fa3b4", "1d1c26", "34343f"
CHROME, LAMP, TAIL, AMBER, PLATE = "c9cdd8", "fff3cf", "d8342f", "f2a33a", "f4f0e6"
HUB = 0.30  # height of the wheel hubs, and their radius


def curve(stops, t):
    x, y = zip(*stops)
    return np.interp(t, x, y)


def ease(stops, t):
    """Like curve, but rounded at the stops."""
    t = np.asarray(t, float)
    return np.mean([curve(stops, t + d) for d in np.linspace(-0.09, 0.09, 7)], axis=0)


def outline(half, back, front, radius, sides):
    """A rounded oblong seen from above, anticlockwise from the back right.
    sides: where (z, as shares from back to front) the long sides are cut."""
    r = min(radius, half * 0.95)
    out = []
    for z in sides:
        out.append((half, back + r + (front - back - 2 * r) * z))
    turn = np.linspace(0, np.pi / 2, 5)[1:-1]
    corner = [(half - r + r * np.cos(a), front - r + r * np.sin(a)) for a in turn]
    out += corner + [(x * (half - r), front) for x in (1, 0.4, -0.4, -1)] + [(-x, z) for x, z in corner[::-1]]
    for z in sides[::-1]:
        out.append((-half, back + r + (front - back - 2 * r) * z))
    corner = [(half - r + r * np.cos(a), back + r - r * np.sin(a)) for a in turn]
    out += [(-x, z) for x, z in corner] + [(x * (half - r), back) for x in (-1, -0.4, 0.4, 1)] + corner[::-1]
    return np.array(out)[::-1]


def ring(half, back, front, radius, sides, height):
    p = outline(half, back, front, radius, sides)
    y = height(p[:, 1]) if callable(height) else np.full(len(p), height)
    return np.stack([p[:, 0], y, p[:, 1]], 1)


def lower_body(m, half, back, front, tops, paint, skirt=DARK, low=0.17, radius=0.22, line=None):
    """From the sills to the bonnet and boot. tops: (z, height) along the car."""
    sides = np.linspace(0, 1, 15)
    top = lambda z: ease(tops, z)
    level = lambda k: (lambda z: low + (top(z) - low) * k)
    stack = [ring(half - 0.06, back + 0.05, front - 0.05, radius, sides, low), ring(half - 0.015, back + 0.01, front - 0.01, radius, sides, level(0.16)),
             ring(half, back, front, radius, sides, level(0.42)), ring(half - 0.004, back + 0.004, front - 0.004, radius, sides, level(0.60)),
             ring(half - 0.012, back + 0.015, front - 0.02, radius, sides, level(0.66)),
             ring(half - 0.045, back + 0.05, front - 0.07, radius, sides, level(0.90)), ring(half - 0.10, back + 0.11, front - 0.14, radius, sides, level(1.0))]
    spine = stack[-1].copy()
    spine[:, 0] *= 0.0
    spine[:, 1] += 0.025
    stack.append(spine)
    m.shell(stack, lambda i, j: skirt if i == 0 else line if line and i == 3 else paint)
    return top


def cabin(m, half, back, front, belt, roof, paint, lean=(0.30, 0.22), top=None, posts=(0.5,), windows=(0.0, 1.0), radius=0.16, bulge=0.05):
    """The windows and roof. lean: how far the front and back slope in.
    posts: where the side windows are split; windows: the share of the sides that is glass."""
    cuts = sorted({0.0, 1.0} | {round(p + d, 3) for p in posts for d in (-0.02, 0.02)} | {round(w, 3) for w in windows})
    high = roof - belt
    def at(k, grow=0.0):
        return ring(half - 0.11 * k + grow, back + lean[1] * k - grow, front - lean[0] * k + grow, radius, cuts, belt + high * k)
    n = len(cuts)
    corner = 3
    total = len(at(0))
    mids = [(cuts[i] + cuts[i + 1]) / 2 for i in range(n - 1)]
    glass_side = [windows[0] <= z <= windows[1] and not any(abs(z - p) < 0.019 for p in posts) for z in mids]
    # Which faces of a ring are what, matching outline()'s order before it is turned round.
    kinds = [("side", g) for g in glass_side] + [("post", 0)] * (corner + 1) + [("front", i) for i in range(3)] + [("post", 0)] * (corner + 1)
    kinds += [("side", g) for g in glass_side[::-1]] + [("post", 0)] * (corner + 1) + [("back", i) for i in range(3)] + [("post", 0)] * (corner + 1)
    assert len(kinds) == total, (len(kinds), total)
    kinds = [kinds[(total - 2 - j) % total] for j in range(total)]
    def tint(i, j):
        if i != 1:
            return paint
        kind, g = kinds[j]
        if kind == "post" or (kind == "side" and not g):
            return paint
        return GLASS
    crown = at(1.0)
    r = [at(0.0), at(0.10), at(0.86), at(0.96)]
    lid = at(1.0)
    lid[:, 0] *= 0.90
    lid[:, 2] = (lid[:, 2] - lid[:, 2].mean()) * 0.93 + lid[:, 2].mean()
    lid[:, 1] += bulge * 0.45
    ridge = lid.copy()
    ridge[:, 0] *= 0
    ridge[:, 1] += bulge * 0.55
    m.shell([*r, lid, ridge], lambda i, j: (top or paint) if i >= 2 else tint(i, j))
    # Two slanting streaks of light on the windscreen.
    a, b = at(0.16, 0.004), at(0.80, 0.004)
    z0, z1 = a[:, 2].max(), b[:, 2].max()
    y0, y1 = a[0, 1], b[0, 1]
    wide = half - radius - 0.04
    for x, w in ((0.10, 0.10), (0.27, 0.04)):
        m.poly([(x, y0, z0), (x + w, y0, z0), (min(x + w + 0.12, wide), y1, z1), (min(x + 0.12, wide - w * 0.6), y1, z1)], SHINE)


def arch(m, x, z, tint=BLACK, lip=None, r=0.335, low=0.18):
    """The dark opening round a wheel, on the side at x."""
    way = 1 if x > 0 else -1
    a = np.linspace(-0.33, np.pi + 0.33, 13)
    spots = [(x, max(HUB + r * np.sin(t), low), z + way * -r * np.cos(t)) for t in a]
    m.poly(spots, tint)
    if lip:
        for p, q, s, t in zip(spots, spots[1:], a, a[1:]):
            out = lambda v, u: (x + way * 0.012, max(HUB + (r + 0.035) * np.sin(u), low), z + way * -(r + 0.035) * np.cos(u))
            inn = lambda v: (x + way * 0.012, v[1], v[2])
            m.poly([inn(p), out(p, s), out(q, t), inn(q)][::-1], lip)


def wheel(rim=CHROME, wide=0.2, middle=None, spokes=5):
    """One wheel, its hub at the origin, its outside at +x."""
    m = Model()
    h = wide / 2
    m.tube((-h, 0, 0), (h - 0.025, 0, 0), HUB, HUB, BLACK, 18)
    m.tube((h - 0.025, 0, 0), (h, 0, 0), HUB, HUB - 0.035, BLACK, 18)
    m.tube((h - 0.02, 0, 0), (h + 0.004, 0, 0), 0.20, 0.195, DARK, 16)
    for k in range(spokes):
        a = 2 * np.pi * k / spokes
        c, s = np.cos(a), np.sin(a)
        p = [(-0.045, 0.0), (0.045, 0.0), (0.035, 0.188), (-0.035, 0.188)]
        m.poly([(h + 0.010, u * s + v * c, u * c - v * s) for u, v in p][::-1], rim)
    a = np.linspace(0, 2 * np.pi, 17)
    for s, t in zip(a, a[1:]):
        m.poly([(h + 0.010, r * np.cos(u), r * np.sin(u)) for r, u in ((0.175, s), (0.20, s), (0.20, t), (0.175, t))][::-1], rim)
    m.tube((h, 0, 0), (h + 0.022, 0, 0), 0.05, 0.04, middle or rim, 8)
    return m


def other_side(m):
    """The same wheel for the car's right: turned half round."""
    out = Model()
    out.points, out.normals = [p * (-1, 1, -1) for p in m.points], [n * (-1, 1, -1) for n in m.normals]
    out.us, out.faces, out.count = m.us, m.faces, m.count
    return out


def lamps(m, half, back, front, y, round_=False, grille=BLACK, bar=CHROME, plate=PLATE, high=0.10):
    """Headlights, grille, tail lights, bumpers' plates."""
    for s in (-1, 1):
        x = s * (half - 0.215)
        if round_:
            m.tube((x, y, front - 0.05), (x, y, front + 0.012), 0.082, 0.078, BLACK, 14)
            m.tube((x, y, front), (x, y, front + 0.022), 0.062, 0.058, LAMP, 14)
        else:
            m.box(x, y - high / 2, front - 0.02, 0.25, high, 0.06, BLACK, "k")
            m.box(x, y - high / 2 + 0.016, front - 0.012, 0.215, high - 0.032, 0.06, LAMP, "k")
        m.box(x + s * 0.0, y - high / 2 - 0.055, front - 0.02, 0.15, 0.03, 0.05, AMBER, "k")
        m.box(x, y - 0.055, back + 0.02, 0.22, 0.11, 0.06, TAIL, "f")
        m.box(x - s * 0.075, y - 0.055, back + 0.018, 0.05, 0.11, 0.062, AMBER, "f")
    if grille:
        m.box(0, y - 0.05, front - 0.02, (half - 0.36) * 2, 0.09, 0.05, grille, "k")
        m.box(0, y - 0.013, front - 0.015, (half - 0.36) * 2 - 0.02, 0.016, 0.05, bar, "k")
    m.box(0, 0.215, front - 0.02, 0.26, 0.08, 0.05, plate, "k")
    m.box(0, 0.30, back + 0.02, 0.26, 0.08, 0.05, plate, "f")


def fittings(m, half, belt, door, mirror, paint):
    """Door lines, handles, mirrors. door: z of each line."""
    for s in (-1, 1):
        x = s * (half + 0.001)
        for z in door:
            m.box(x, 0.27, z, 0.008, belt - 0.33, 0.012, BLACK)
        for z in door[1:]:
            m.box(x, belt - 0.13, z + 0.09, 0.02, 0.022, 0.09, CHROME)
        m.box(s * (half - 0.025), belt + 0.01, mirror, 0.13, 0.075, 0.05, paint)
        m.box(s * (half - 0.005), belt + 0.02, mirror - 0.03, 0.07, 0.055, 0.01, SHINE)


def car(name, paint, half, back, front, axles, tops, room, belt, roof, rim=CHROME, extra=None, lip=None, line=None, door=None,
        track=None, lamp=0.44, **more):
    """room: (back, front) of the cabin where it meets the body."""
    m = Model()
    body = half - 0.03
    lower_body(m, body, back, front, tops, paint, line=line)
    keep = {k: more[k] for k in ("lean", "top", "posts", "windows", "radius", "bulge") if k in more}
    cabin(m, body - 0.07, room[0], room[1], belt - 0.03, roof, paint, **keep)
    for z in axles:
        for s in (-1, 1):
            arch(m, s * (body + 0.002), z, lip=lip)
    lamps(m, body, back, front, lamp, more.get("round_", False), more.get("grille", BLACK), more.get("bar", CHROME))
    fittings(m, body, belt, door or (room[1] - 0.12, (room[0] + room[1]) / 2 + 0.02), room[1] - 0.18, more.get("mirror", paint))
    if extra:
        extra(m, body)
    w = wheel(rim, 0.2, more.get("middle"), more.get("spokes", 5))
    x = half - 0.112
    parts = [("body", m, (0, 0, 0))]
    for label, z in (("front", max(axles)), ("back", min(axles))):
        parts += [("wheel-%s-left" % label, w, (x, HUB, z)), ("wheel-%s-right" % label, other_side(w), (-x, HUB, z))]
    n, low, high = write_parts("kenney_car_kit/%s.glb" % name, parts, 1.0, False, "cars.png")
    print("%s: %d triangles, %s to %s" % (name, n, low, high))


GOLD, RED, INK = "f0b83c", "c4262e", "23222e"


WOOD, WOOD_LIGHT, WOOD_DARK, BRASS, IRON = "5a3826", "7f5638", "38241c", "c79a3e", "24232b"
CRYSTAL, CRYSTAL_LIGHT, RUBY, RUBY_LIGHT = "5cc4e6", "c4f2fa", "b5262e", "e8665c"


def spoked(r, wide=0.11, rim=WOOD, spokes=10, hub=BRASS):
    """A carriage wheel you can see through: iron tyre, wooden rim and spokes, brass hub."""
    m = Model()
    h = wide / 2
    a = np.linspace(0, 2 * np.pi, 25)
    at = lambda x, q, u: (x, q * np.cos(u), q * np.sin(u))
    bands = [(-h, r, h, r, IRON), (h, r, h, r - 0.028, IRON), (h, r - 0.028, h + 0.012, r - 0.034, rim), (h + 0.012, r - 0.034, h + 0.012, r - 0.082, rim),
             (h + 0.012, r - 0.082, -h, r - 0.082, WOOD_DARK), (-h, r - 0.082, -h, r, IRON)]
    for x0, q0, x1, q1, tint in bands:
        for s, t in zip(a, a[1:]):
            m.poly([at(x0, q0, s), at(x0, q0, t), at(x1, q1, t), at(x1, q1, s)], tint)
    for k in range(spokes):
        u = 2 * np.pi * k / spokes
        d = np.array([0, np.cos(u), np.sin(u)])
        m.tube(d * 0.04, d * (r - 0.075), 0.026, 0.018, rim, 5, False)
    m.tube((-h, 0, 0), (h + 0.02, 0, 0), 0.068, 0.068, WOOD_DARK, 10)
    m.tube((h + 0.02, 0, 0), (h + 0.045, 0, 0), 0.075, 0.05, hub, 10)
    m.tube((h + 0.045, 0, 0), (h + 0.06, 0, 0), 0.03, 0.02, hub, 8)
    return m


def mudguard(m, x0, x1, z, r, y, paint, start=-0.15, end=np.pi + 0.15):
    """A strip bent over a wheel, edged in brass."""
    a = np.linspace(start, end, 13)
    at = lambda x, q, u: (x, y + q * np.sin(u), z + q * np.cos(u))
    for s, t in zip(a, a[1:]):
        m.poly([at(x0, r + 0.02, t), at(x0, r + 0.02, s), at(x1, r + 0.02, s), at(x1, r + 0.02, t)], paint)
        m.poly([at(x0, r, t), at(x0, r, s), at(x1, r, s), at(x1, r, t)][::-1], WOOD_DARK)
        for x, way in ((x0, -1), (x1, 1)):
            q = [at(x + way * 0.004, r - 0.008, s), at(x + way * 0.004, r + 0.034, s), at(x + way * 0.004, r + 0.034, t), at(x + way * 0.004, r - 0.008, t)]
            m.poly(q if way < 0 else q[::-1], BRASS)
        q = [at(x1 + 0.004, r + 0.034, s), at(x1 + 0.004, r + 0.034, t), at(x1 - 0.02, r + 0.021, t), at(x1 - 0.02, r + 0.021, s)]
        m.poly(q if x1 > 0 else q[::-1], BRASS)


def crystal_lamp(m, x, y, z, size=1.0, tints=(CRYSTAL, CRYSTAL_LIGHT)):
    """A brass coach lamp with a glowing crystal in it."""
    r = 0.062 * size
    m.lathe([(0.0, y - 0.145 * size), (0.016, y - 0.11 * size), (r * 0.9, y - 0.085 * size), (r, y - 0.07 * size)], BRASS, 8, x, z)
    for i in range(8):
        a, b = 2 * np.pi * i / 8, 2 * np.pi * (i + 1) / 8
        p = [(x + np.sin(u) * r * k, y + h * size, z + np.cos(u) * r * k) for u, k, h in ((a, 0.9, -0.07), (b, 0.9, -0.07), (b, 1.0, 0.055), (a, 1.0, 0.055))]
        m.poly(p, tints[i % 2])
        if i % 2 == 0:
            m.tube((x + np.sin(a) * r * 0.95, y - 0.07 * size, z + np.cos(a) * r * 0.95), (x + np.sin(a) * r * 1.05, y + 0.055 * size, z + np.cos(a) * r * 1.05), 0.007, 0.007, BRASS, 4, False)
    m.lathe([(r * 1.3, y + 0.05 * size), (r * 1.25, y + 0.068 * size), (r * 0.5, y + 0.115 * size), (0.014, y + 0.125 * size), (0.018, y + 0.15 * size), (0.0, y + 0.165 * size)], BRASS, 8, x, z)


def star(m, x, y, z, r, tint, way):
    """A four-pointed star on a side panel."""
    p = [(x, y + np.cos(i / 8 * 2 * np.pi) * r * (1 if i % 2 == 0 else 0.36), z - way * np.sin(i / 8 * 2 * np.pi) * r * (1 if i % 2 == 0 else 0.36)) for i in range(8)]
    for i in range(8):
        tri = [(x, y, z), p[i], p[(i + 1) % 8]]
        m.poly(tri[::-1], tint)


def framed(m, way, x, z0, z1, y0, y1, tint, edge=BRASS, wide=0.016, cut=0.03):
    """A panel on a side with its corners cut, inside a thin frame."""
    for g, t, c in ((0.0, edge, cut), (wide, tint, cut * 0.8)):
        a, b, lo, hi = z0 + g, z1 - g, y0 + g, y1 - g
        f = x + way * (0.004 + g * 0.3)
        p = [(f, lo, a + c), (f, lo, b - c), (f, lo + c, b), (f, hi - c, b), (f, hi, b - c), (f, hi, a + c), (f, hi - c, a), (f, lo + c, a)]
        m.poly(p[::-1] if way > 0 else p, t)


def carriage(name, paint, panel, half, back, front, axles, room, roof, belt=0.74, trimmed=BRASS, rim=WOOD, cloth="7a2026", small=0.30, big=0.36, lid=None, extra=None, doors=1, trunk=True):
    """A motor carriage: a coach body on spoked wheels behind a short bonnet, lit
    by crystals. room: (back, front) of the coach. Same outline as the car it replaces."""
    m = Model()
    lid = lid or paint
    w = half - 0.20  # the coach sits between its wheels
    zf, zb = max(axles), min(axles)
    m.box(0, 0.25, (back + front) / 2, w * 1.35, 0.07, front - back - 0.34, WOOD_DARK)
    for z, r in ((zf, small), (zb, big)):  # axles and their springs
        m.tube((-half + 0.1, r, z), (half - 0.1, r, z), 0.03, 0.03, IRON, 6, False)
        for s in (-1, 1):
            path = [(s * (w - 0.10), 0.31 + 0.055 * np.cos(t), z + 0.24 * np.sin(t)) for t in np.linspace(-np.pi / 2, np.pi / 2, 6)]
            for p, q in zip(path, path[1:]):
                m.tube(p, q, 0.018, 0.018, IRON, 4, False)
    sides = np.linspace(0, 1, 7)
    # The coach: tucked in underneath, widest at the belt.
    b0, b1 = room
    tub = [ring(w - 0.13, b0 + 0.20, b1 - 0.10, 0.10, sides, 0.29), ring(w - 0.035, b0 + 0.06, b1 - 0.03, 0.12, sides, 0.37), ring(w, b0, b1, 0.12, sides, 0.47), ring(w, b0, b1, 0.12, sides, belt - 0.03),
           ring(w + 0.022, b0 - 0.022, b1 + 0.022, 0.12, sides, belt - 0.025), ring(w + 0.022, b0 - 0.022, b1 + 0.022, 0.12, sides, belt + 0.01), ring(w - 0.01, b0 + 0.01, b1 - 0.01, 0.12, sides, belt + 0.015)]
    m.shell(tub, lambda i, j: WOOD_DARK if i == 0 else trimmed if i >= 4 else paint)
    top = roof - 0.10
    post = [(i + 1) / (doors + 1) for i in range(doors)] if doors else []
    cabin(m, w + 0.045, b0 - 0.02, b1 + 0.02, belt, top + 0.02, paint, lean=(0.07, 0.03), posts=tuple(post), windows=(0.04, 0.96), radius=0.12, bulge=0.0)
    # Curtains tied back at the corners of the windows.
    for s in (-1, 1):
        x = s * (w - 0.002)
        for z0, z1 in ((b0 + 0.12, b0 + 0.27), (b1 - 0.14, b1 - 0.29)):
            y0, y1 = belt + 0.05, top - 0.03
            p = [(x + s * 0.045, y0, z0), (x - s * 0.055 + s * 0.02, y1, z0), (x - s * 0.055 + s * 0.02, y1, z1), (x + s * 0.012, (y0 + y1) / 2, z0 + (z1 - z0) * 0.35)]
            flip = (z1 > z0) == (s > 0)
            m.poly(p if flip else p[::-1], cloth)
    # The roof: a brass gutter, a low dome, a rail for bags.
    o = w + 0.055
    ro = [ring(o - 0.05, b0 - 0.03, b1 + 0.03, 0.12, sides, top), ring(o, b0 - 0.075, b1 + 0.085, 0.13, sides, top + 0.005), ring(o, b0 - 0.075, b1 + 0.085, 0.13, sides, top + 0.035),
          ring(o - 0.02, b0 - 0.05, b1 + 0.06, 0.13, sides, top + 0.04), ring(o - 0.13, b0 + 0.07, b1 - 0.06, 0.11, sides, roof - 0.005)]
    spine = ro[-1].copy()
    spine[:, 0] *= 0
    spine[:, 1] += 0.015
    m.shell([*ro, spine], lambda i, j: trimmed if i < 3 else lid)
    # Panels, a crest on the door, a handle.
    cuts = [b0 + 0.10] + [b0 + (b1 - b0) * p for p in post] + [b1 - 0.10]
    for s in (-1, 1):
        for i, (z0, z1) in enumerate(zip(cuts, cuts[1:])):
            framed(m, s, s * w, z0 + 0.02, z1 - 0.02, 0.44, belt - 0.05, panel, trimmed)
            if i == len(cuts) - 2:
                star(m, s * (w + 0.014), (0.44 + belt - 0.05) / 2, (z0 + z1) / 2, 0.075, trimmed, s)
                m.box(s * (w + 0.02), belt - 0.10, z0 + 0.07, 0.025, 0.022, 0.08, BRASS)
        m.box(s * (half - 0.115), 0.215, (zf + zb) / 2, 0.19, 0.03, zf - zb - small - big - 0.02, WOOD_LIGHT)  # the step
        m.box(s * (half - 0.02), 0.21, (zf + zb) / 2, 0.012, 0.045, zf - zb - small - big, BRASS)
        for z, r in ((zf, small), (zb, big)):
            mudguard(m, *sorted((s * (w - 0.02), s * (half - 0.012))), z, r + 0.045, r, paint)
    # The bonnet, a brass grille with a crystal behind it, straps.
    n0, n1, nw, nt = b1 - 0.05, front - 0.10, w * 0.70, belt - 0.03
    a = np.linspace(-0.35, np.pi + 0.35, 13)
    hull = lambda k: [(np.cos(u) * nw * k, 0.44 + (np.sin(u) * (nt - 0.44) if np.sin(u) > 0 else np.sin(u) * 0.30) * k) for u in a]
    rows = [(n0, 1.0), ((n0 + n1) / 2, 0.98), (n1, 0.90)]
    for (za, ka), (zz, kz) in zip(rows, rows[1:]):
        p, q = hull(ka), hull(kz)
        for i in range(len(a) - 1):
            m.poly([(*p[i], za), (*p[i + 1], za), (*q[i + 1], zz), (*q[i], zz)][::-1], paint)
    for z, k in (((n0 + n1) / 2 + 0.03, 0.975), (n1 - 0.03, 0.915)):
        p = hull(k)
        for u, v in zip(p, p[1:]):
            m.tube((*u, z), (*v, z), 0.014, 0.014, BRASS, 4, False)
    p = hull(0.93)
    m.poly([(x, y, n1 + 0.012) for x, y in p], BRASS)
    p = hull(0.76)
    m.poly([(x, y, n1 + 0.016) for x, y in p], IRON)
    for x in np.linspace(-nw * 0.52, nw * 0.52, 6):
        m.tube((x, 0.36, n1 + 0.022), (x, 0.42 + (nt - 0.44) * 0.72 * np.sqrt(max(0.05, 1 - (x / nw / 0.78) ** 2)), n1 + 0.022), 0.009, 0.009, BRASS, 4, False)
    for i in range(6):
        u, v = 2 * np.pi * i / 6, 2 * np.pi * (i + 1) / 6
        m.poly([(0, 0.49, n1 + 0.055), (np.sin(v) * 0.055, 0.49 + np.cos(v) * 0.075, n1 + 0.028), (np.sin(u) * 0.055, 0.49 + np.cos(u) * 0.075, n1 + 0.028)], CRYSTAL_LIGHT if i % 2 else CRYSTAL)
    m.lathe([(0.0, nt - 0.005), (0.028, nt), (0.02, nt + 0.03), (0.006, nt + 0.075), (0.0, nt + 0.08)], BRASS, 8, 0, n1 - 0.03)
    # Bumper, lamps, tail lamps, the trunk on the back.
    m.tube((-w - 0.05, 0.29, front - 0.03), (w + 0.05, 0.29, front - 0.03), 0.024, 0.024, BRASS, 8)
    for s in (-1, 1):
        m.tube((s * 0.22, 0.28, front - 0.18), (s * 0.22, 0.29, front - 0.03), 0.018, 0.018, IRON, 5)
        m.tube((s * nw * 0.8, 0.50, front - 0.12), (s * (w - 0.03), 0.42, front - 0.075), 0.014, 0.014, BRASS, 5)
        crystal_lamp(m, s * (w - 0.03), 0.53, front - 0.075, 1.12)
        crystal_lamp(m, s * (half - 0.075), belt + 0.10, b1 + 0.02, 0.80)
        m.tube((s * (w - 0.06), belt - 0.02, b1 - 0.02), (s * (half - 0.075), belt - 0.018, b1 + 0.02), 0.018, 0.016, BRASS, 5)
        crystal_lamp(m, s * (w - 0.02), 0.53, back + 0.08, 0.85, (RUBY, RUBY_LIGHT))
        m.tube((s * (w - 0.02), 0.41, back + 0.08), (s * (w - 0.08), 0.33, back + 0.28), 0.012, 0.012, BRASS, 5)
    if trunk:
        t0, t1 = back + 0.05, min(b0 + 0.03, back + 0.30)
        m.box(0, 0.33, (t0 + t1) / 2, w * 1.25, 0.24, t1 - t0, WOOD_LIGHT)
        m.sweep([(t0 - 0.008, 0.57), (t1, 0.57), (t1, 0.62), ((t0 + t1) / 2, 0.645), (t0 - 0.008, 0.61)], -w * 0.635, w * 0.635, WOOD, WOOD)
        for x in (-w * 0.36, w * 0.36):
            m.box(x, 0.325, t0 - 0.003, 0.04, 0.29, 0.016, BRASS)
        m.box(0, 0.54, t0 - 0.008, 0.06, 0.07, 0.02, BRASS)
    if extra:
        extra(m, w)
    parts = [("body", m, (0, 0, 0))]
    for label, z, r in (("front", zf, small), ("back", zb, big)):
        wheel_ = spoked(r, rim=rim)
        x = half - 0.115
        parts += [("wheel-%s-left" % label, wheel_, (x, r, z)), ("wheel-%s-right" % label, other_side(wheel_), (-x, r, z))]
    n, low, high = write_parts("kenney_car_kit/%s.glb" % name, parts, 1.0, False, "cars.png")
    print("%s: %d triangles, %s to %s" % (name, n, low, high))


def roof_bags(y, z):
    """Cases and a rolled blanket for the roof."""
    def put(m, w):
        m.box(-0.12, y, z, 0.34, 0.12, 0.30, WOOD_LIGHT)
        m.box(-0.12, y + 0.045, z, 0.35, 0.02, 0.31, BRASS)
        m.tube((0.16, y + 0.055, z - 0.16), (0.16, y + 0.055, z + 0.16), 0.06, 0.06, "35583f", 9)
        rack(m, w + 0.12, z - 0.24, z + 0.24, y - 0.02, BRASS)
    return put


def rack(m, half, z0, z1, y, tint=DARK):
    for s in (-1, 1):
        m.box(s * (half - 0.22), y, (z0 + z1) / 2, 0.03, 0.05, z1 - z0, tint)
    for z in np.linspace(z0 + 0.08, z1 - 0.08, 3):
        m.box(0, y + 0.03, z, (half - 0.22) * 2, 0.025, 0.035, tint)


def stripe(m, half, z0, z1, y, high, tint):
    for s in (-1, 1):
        m.box(s * (half + 0.001), y, (z0 + z1) / 2, 0.01, high, z1 - z0, tint)


def cargo(m, half, back, front, low, high, tint, band=None, sign=None):
    """The box on the back of a truck."""
    m.box(0, low, (back + front) / 2, half * 2, high - low, front - back, tint)
    for z in (back, front):
        for s in (-1, 1):
            m.box(s * (half - 0.02), low, z, 0.06, high - low + 0.01, 0.05, CHROME)
    if band:
        for s in (-1, 1):
            m.box(s * (half + 0.004), low + (high - low) * 0.30, (back + front) / 2, 0.012, 0.13, front - back - 0.08, band)
    if sign:  # a big round mark
        for s in (-1, 1):
            m.tube((s * half, low + (high - low) * 0.60, (back + front) / 2), (s * (half + 0.012), low + (high - low) * 0.60, (back + front) / 2), 0.22, 0.22, sign, 18)
            m.tube((s * half, low + (high - low) * 0.60, (back + front) / 2), (s * (half + 0.016), low + (high - low) * 0.60, (back + front) / 2), 0.14, 0.14, tint, 18)
    m.box(0, low + 0.08, back - 0.006, 0.02, high - low - 0.16, 0.012, DARK)
    for s in (-1, 1):
        m.box(s * 0.09, low + 0.35, back - 0.012, 0.03, 0.16, 0.02, CHROME)


def police(m, half):
    m.box(0, 1.13, -0.10, 0.66, 0.035, 0.16, DARK)
    m.box(0.19, 1.16, -0.10, 0.27, 0.085, 0.14, "e0362f")
    m.box(-0.19, 1.16, -0.10, 0.27, 0.085, 0.14, "3a6fd8")
    m.box(0, 1.16, -0.10, 0.10, 0.07, 0.13, "f4f0e6")
    for s in (-1, 1):
        m.tube((s * half, 0.46, 0.06), (s * (half + 0.012), 0.46, 0.06), 0.075, 0.075, GOLD, 6)


def main():
    carriage("sedan-sports", "232129", "7a1f27", 0.65, -1.27, 1.24, (0.70, -0.62), (-0.96, 0.36), 1.075, 0.72, rim="7a1f27", cloth="8a232b", lid="7a1f27")
    carriage("sedan", "6b4530", "caa877", 0.70, -1.27, 1.24, (0.70, -0.60), (-0.98, 0.36), 1.26, 0.77, cloth="35583f", lid="4a2f22")
    carriage("hatchback-sports", "2c3f66", "4a6288", 0.65, -1.36, 1.32, (0.80, -0.70), (-1.02, 0.44), 1.12, lid="1f2c4a", cloth="c9b68e")
    carriage("suv", "35513c", "55714f", 0.70, -1.24, 1.32, (0.78, -0.52), (-0.96, 0.44), 1.24, 0.77, lid="263a2c", cloth="b8924e", extra=roof_bags(1.25, -0.30))
    carriage("suv-luxury", "3a2c50", "5d4a78", 0.72, -1.38, 1.40, (0.85, -0.70), (-1.08, 0.48), 1.27, 0.78, lid="2a2040", cloth="c9b68e", doors=2, rim="38241c")
    carriage("taxi", "b8862e", "26242c", 0.70, -1.36, 1.32, (0.78, -0.70), (-1.04, 0.42), 1.26, 0.77, lid="26242c", cloth="7a1f27",
        extra=lambda m, w: (m.box(0, 1.255, -0.2, 0.36, 0.13, 0.05, "26242c"), m.box(0, 1.27, -0.2, 0.31, 0.10, 0.06, "e9c56a")))
    carriage("van", "8d3b34", "d6c39a", 0.75, -1.38, 1.32, (0.80, -0.72), (-1.10, 0.46), 1.36, 0.80, lid="4a2422", cloth="c9b68e", doors=2, extra=roof_bags(1.37, -0.50))
    box_tops = [(-1.6, 0.42), (0.30, 0.42), (0.42, 0.74), (1.2, 0.72), (1.6, 0.66)]
    car("delivery", "2f6f9e", 0.75, -1.62, 1.55, (1.01, -0.61), box_tops, (0.46, 1.44),
        0.74, 1.30, CHROME, lambda m, h: cargo(m, h, -1.60, 0.40, 0.42, 1.60, "f4f0e6", "e0803a", "e0803a"), lean=(0.26, 0.02), posts=(), door=(1.25, 0.56), lamp=0.50, radius=0.13)
    car("truck", "b8433a", 0.75, -1.47, 1.40, (0.86, -0.76), [(-1.5, 0.46), (0.02, 0.46), (0.12, 0.74), (0.95, 0.72), (1.45, 0.62)], (0.10, 1.00),
        0.74, 1.28, "f0ead8", lambda m, h: [m.box(s * (h - 0.03), 0.46, -0.72, 0.05, 0.22, 1.42, "8f3530") for s in (-1, 1)] + [m.box(0, 0.46, -1.43, h * 2, 0.22, 0.05, "8f3530")]
        + [m.box(-0.28, 0.50, -0.95, 0.5, 0.30, 0.55, "c79a62"), m.box(0.32, 0.50, -0.55, 0.46, 0.24, 0.5, "d8b27c"), m.box(0.30, 0.50, -1.12, 0.4, 0.20, 0.4, "5a8a4a")],
        lean=(0.32, 0.03), posts=(), door=(0.80, 0.18), round_=True, lamp=0.50, radius=0.13)
    car("police", "f4f0e6", 0.75, -1.50, 1.34, (0.81, -0.81), [(-1.55, 0.68), (-0.9, 0.73), (0.55, 0.72), (0.95, 0.67), (1.4, 0.56)], (-1.10, 0.68),
        0.72, 1.14, CHROME, lambda m, h: (police(m, h), stripe(m, h, -0.42, 0.42, 0.24, 0.32, "26304e")), lean=(0.42, 0.36), line="26304e", lamp=0.46, mirror="26304e")
    save_pictures("cars")


if __name__ == "__main__":
    main()
