"""Builds the town's motor carriages (and the working vehicles) to stand in for Kenney's Car Kit:
same file names, same size, same wheel names, front at +z.

    python3 tools/town/vehicles.py      needs numpy and pillow

Writes assets/models/drawn/kenney_car_kit/*.glb and assets/models/drawn/cars.png.
Units are the kit's own (the game shows them 1.3 times larger).
"""
import numpy as np

from kit import Model, save_pictures, write_parts

GLASS, SHINE = "46566a", "8fa3b4"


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


def other_side(m):
    """The same wheel for the car's right: turned half round."""
    out = Model()
    out.points, out.normals = [p * (-1, 1, -1) for p in m.points], [n * (-1, 1, -1) for n in m.normals]
    out.us, out.faces, out.count = m.us, m.faces, m.count
    return out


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
            m.poly([(*p[i], za), (*p[i + 1], za), (*q[i + 1], zz), (*q[i], zz)], paint)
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


def rack(m, half, z0, z1, y, tint=WOOD_DARK):
    for s in (-1, 1):
        m.box(s * (half - 0.22), y, (z0 + z1) / 2, 0.03, 0.05, z1 - z0, tint)
    for z in np.linspace(z0 + 0.08, z1 - 0.08, 3):
        m.box(0, y + 0.03, z, (half - 0.22) * 2, 0.025, 0.035, tint)


def prism(m, shape, z0, z1, tint, ends=None):
    """An outline (x, y), anticlockwise seen from the front, pulled along z.
    tint: a colour, or one for each edge."""
    for i, p in enumerate(shape):
        q = shape[(i + 1) % len(shape)]
        m.poly([(*p, z1), (*p, z0), (*q, z0), (*q, z1)], tint if isinstance(tint, str) else tint[i])
    first = ends or (tint if isinstance(tint, str) else tint[0])
    m.poly([(*p, z1) for p in shape], first)
    m.poly([(*p, z0) for p in shape][::-1], first)


def planks(m, x, z0, z1, y0, y1, tint, seams=WOOD_DARK, rows=3):
    """Lines between boards on a side at x."""
    for i in range(1, rows):
        m.box(x, y0 + (y1 - y0) * i / rows - 0.005, (z0 + z1) / 2, 0.012, 0.01, z1 - z0, seams)


def bed(m, w, back, front, tint=WOOD_LIGHT, top=0.80, wide=0.62, sides=0.0):
    """A flat wagon bed over the back wheels, with low plank sides."""
    m.box(0, 0.40, (back + front) / 2, w * 1.2, top - 0.46, front - back - 0.10, WOOD_DARK)
    m.box(0, top - 0.06, (back + front) / 2, wide * 2, 0.06, front - back, tint)
    for s in (-1, 1):
        m.box(s * wide, top - 0.075, (back + front) / 2, 0.025, 0.085, front - back + 0.02, BRASS)
        if sides:
            m.box(s * (wide - 0.02), top, (back + front) / 2, 0.035, sides, front - back, tint)
            planks(m, s * wide, back, front, top, top + sides, tint)
            for z in np.linspace(back + 0.05, front - 0.05, 4):
                m.box(s * (wide + 0.005), top - 0.05, z, 0.035, sides + 0.09, 0.045, WOOD)
    if sides:
        for z in (back + 0.018, front - 0.018):
            m.box(0, top, z, wide * 2, sides, 0.036, tint)
        for x in (-wide * 0.55, wide * 0.55):
            m.box(x, top - 0.02, back - 0.004, 0.045, sides + 0.03, 0.02, IRON)


def cask(m, x, y, z, r=0.13, h=0.30):
    m.lathe([(r * 0.82, y), (r, y + h * 0.35), (r, y + h * 0.65), (r * 0.82, y + h), (0, y + h - 0.01)], WOOD_LIGHT, 9, x, z)
    for k in (0.14, 0.76):
        m.lathe([(r * 0.94, y + h * k), (r * 1.03, y + h * (k + 0.05)), (r * 0.98, y + h * (k + 0.10))], IRON, 9, x, z)


def crate(m, x, y, z, s, tint=WOOD_LIGHT, h=None):
    h = h or s
    m.box(x, y, z, s, h, s, tint)
    for a in (-1, 1):
        m.box(x, y + h / 2 - 0.018 + a * (h / 2 - 0.018), z, s + 0.016, 0.036, s + 0.016, WOOD)
        for c in (-1, 1):
            m.box(x + a * (s / 2 - 0.012), y, z + c * (s / 2 - 0.012), 0.036, h, 0.036, WOOD)


def sack(m, x, y, z, r, tint="a89268"):
    m.blob(x, y + r * 0.72, z, r, tint, 0.8, rows=5, cols=8)
    m.lathe([(r * 0.32, y + r * 1.42), (r * 0.16, y + r * 1.56), (r * 0.36, y + r * 1.82)], tint, 7, x, z)


def parcel_van(m, w):
    """The round-topped wooden body of the parcel wagon."""
    z0, z1 = -1.58, -0.01
    low, wide, belt, eave, top = w - 0.02, 0.665, 0.83, 1.33, 1.60
    m.box(0, 0.36, (z0 + z1) / 2, low * 2, belt - 0.36, z1 - z0 - 0.06, "3f2a4c")
    prism(m, [(low, belt), (wide, belt + 0.07), (wide, eave), (-wide, eave), (-wide, belt + 0.07), (-low, belt)], z0, z1, "553a66")
    a = np.linspace(0, np.pi, 11)
    arc = [(np.cos(u) * (wide + 0.055), eave + np.sin(u) * (top - eave)) for u in a]
    prism(m, arc, z0 - 0.05, z1 + 0.03, "2c2038", "8d6b46")
    for z in (z0 - 0.055, z1 + 0.035):
        for p, q in zip(arc, arc[1:]):
            m.tube((*p, z), (*q, z), 0.016, 0.016, BRASS, 4, False)
    for s in (-1, 1):
        m.box(s * (wide + 0.03), eave - 0.03, (z0 + z1) / 2, 0.05, 0.035, z1 - z0 + 0.06, BRASS)
        for k in range(3):
            a0, a1 = z0 + 0.05 + k * 0.50, z0 + 0.51 + k * 0.50
            framed(m, s, s * wide, a0, a1, belt + 0.11, eave - 0.05, "755389" if k != 1 else "d6c39a", BRASS)
        star(m, s * (wide + 0.014), 1.12, z0 + 0.78, 0.125, "553a66", s)
        for z in (z0 + 0.03, z1 - 0.03):
            crystal_lamp(m, s * (wide - 0.02), 1.06, z + (-0.10 if z < -1 else 0.06), 0.7, (RUBY, RUBY_LIGHT) if z < -1 else (CRYSTAL, CRYSTAL_LIGHT))
    for s in (-1, 1):  # the doors at the back
        m.box(s * 0.255, 0.50, z0 - 0.012, 0.49, 0.80, 0.03, "3f2a4c")
        m.box(s * 0.255, 0.96, z0 - 0.02, 0.30, 0.26, 0.03, GLASS)
        for y in (0.58, 1.27):
            m.box(s * 0.27, y, z0 - 0.022, 0.46, 0.028, 0.03, BRASS)
    m.box(0.05, 0.84, z0 - 0.03, 0.025, 0.12, 0.03, BRASS)
    m.box(0, 0.30, z0 - 0.02, 0.7, 0.03, 0.10, WOOD_LIGHT)


def farm_load(m, w):
    bed(m, w, -1.40, -0.02, sides=0.20)
    for x, z, r in ((-0.36, -1.08, 0.20), (0.02, -1.14, 0.21), (0.38, -1.08, 0.19), (-0.22, -0.70, 0.20)):
        sack(m, x, 0.80, z, r)
    crate(m, 0.30, 0.80, -0.62, 0.36)
    for i in range(6):
        m.blob(0.19 + (i % 3) * 0.11, 1.17, -0.68 + (i // 3) * 0.12, 0.062, ("9a3a30", "b98a45", "6f8a45")[i % 3], rows=4, cols=6)
    cask(m, -0.34, 0.80, -0.28, 0.14, 0.32)
    cask(m, 0.02, 0.80, -0.26, 0.14, 0.32)


def goods_load(m, w):
    bed(m, w, -1.58, -0.02, "6e4a30", sides=0.13)
    crate(m, -0.32, 0.80, -1.22, 0.46)
    crate(m, 0.24, 0.80, -1.26, 0.40, "8d6b46")
    crate(m, 0.24, 1.20, -1.26, 0.24, h=0.15)
    cask(m, -0.40, 0.80, -0.68, 0.16, 0.38)
    cask(m, -0.06, 0.80, -0.68, 0.16, 0.38)
    crate(m, 0.36, 0.80, -0.62, 0.38)
    m.tube((-0.44, 0.92, -0.26), (0.44, 0.92, -0.26), 0.12, 0.12, "7a1f27", 10)
    m.tube((-0.40, 1.04, -0.38), (0.38, 1.04, -0.38), 0.10, 0.10, "35583f", 10)


def water_wagon(m, w):
    """The fire brigade's: a copper tank, a ladder, hoses, a bell."""
    copper, light = "a8623a", "c98452"
    bed(m, w, -1.64, -0.02, "6a201f", top=0.84)
    y, r = 1.16, 0.33
    for a, c, r0, r1 in ((-1.42, -1.34, 0.20, r), (-1.34, -0.24, r, r), (-0.24, -0.16, r, 0.20)):
        m.tube((0, y, a), (0, y, c), r0, r1, copper, 14, a in (-1.42,) or c in (-0.16,))
    for z in (-1.30, -0.95, -0.62, -0.28):
        m.tube((0, y, z - 0.02), (0, y, z + 0.02), r + 0.014, r + 0.014, BRASS, 14)
    m.lathe([(0.09, y + r - 0.02), (0.09, y + r + 0.05), (0.05, y + r + 0.09), (0, y + r + 0.10)], BRASS, 10, 0, -0.79)
    for z in (-1.12, -0.46):
        for s in (-1, 1):
            m.poly([(s * 0.40, 0.84, z - 0.05), (s * 0.40, 0.84, z + 0.05), (s * 0.30, 1.05, z + 0.05), (s * 0.30, 1.05, z - 0.05)][::s], WOOD)
            m.box(s * 0.33, 0.84, z, 0.12, 0.18, 0.08, WOOD)
    m.blob(0, y, -1.43, 0.06, light, rows=5, cols=8)
    m.tube((0, y, -1.42), (0, y - 0.10, -1.56), 0.04, 0.03, BRASS, 8)
    for s in (-1, 1):  # hose reels, buckets
        for q, tint in ((0.17, WOOD), (0.155, "b8a07a"), (0.06, BRASS)):
            x = 0.60 + (0.17 - q) * 0.25
            m.tube((s * 0.50, 1.04, -0.42), (s * x, 1.04, -0.42), q, q, tint, 14)
        for z in (-1.02, -1.28):
            m.lathe([(0.0, 0.86), (0.062, 0.86), (0.085, 1.00), (0.075, 1.00), (0, 0.98)], "7a2624", 9, s * 0.53, z)
        m.tube((s * 0.17, 1.58, -1.60), (s * 0.17, 1.58, 0.44), 0.022, 0.022, WOOD_LIGHT, 5)
    for z in np.linspace(-1.5, 0.35, 11):
        m.tube((-0.17, 1.58, z), (0.17, 1.58, z), 0.014, 0.014, WOOD_LIGHT, 5, False)
    for z in (-1.30, -0.28):
        for s in (-1, 1):
            m.tube((s * 0.17, 1.42, z), (s * 0.17, 1.58, z), 0.014, 0.014, IRON, 5)
    m.lathe([(0.075, 0.86), (0.06, 0.90), (0.045, 0.97), (0, 0.985)], BRASS, 9, 0.0, 1.16)


def bin_wagon(m, w):
    """A deep tub, wider at the top, heaped with sacks."""
    z0, z1, y0, y1 = -1.62, 0.22, 0.80, 1.36
    m.box(0, 0.38, (z0 + z1) / 2, w * 1.3, 0.44, z1 - z0 - 0.12, WOOD_DARK)
    a, c = 0.58, 0.70
    prism(m, [(a, y0), (c, y1), (-c, y1), (-a, y0)], z0, z1, ["5f4a34", "2a241f", "5f4a34", WOOD_DARK], "5f4a34")
    for k in (0.0, 0.33, 0.66, 0.94):
        x = a + (c - a) * k + 0.008
        y = y0 + (y1 - y0) * k
        for s in (-1, 1):
            m.box(s * x, y, (z0 + z1) / 2, 0.02, 0.035 if k in (0.0, 0.94) else 0.012, z1 - z0 + 0.02, "3f5a3e" if k in (0.0, 0.94) else WOOD_DARK)
        for z in (z0, z1):
            m.box(0, y, z, x * 2, 0.035 if k in (0.0, 0.94) else 0.012, 0.02, "3f5a3e" if k in (0.0, 0.94) else WOOD_DARK)
    for z in np.linspace(z0 + 0.10, z1 - 0.10, 4):
        for s in (-1, 1):
            m.poly([(s * (a + 0.012), y0, z - 0.03), (s * (c + 0.016), y1 + 0.02, z - 0.03), (s * (c + 0.016), y1 + 0.02, z + 0.03), (s * (a + 0.012), y0, z + 0.03)][::s], IRON)
    rng = np.random.default_rng(4)
    for i in range(9):
        sack(m, (i % 3 - 1) * 0.36 + rng.uniform(-0.05, 0.05), y1 - 0.12, z0 + 0.32 + (i // 3) * 0.55 + rng.uniform(-0.05, 0.05), rng.uniform(0.15, 0.19), ("8a7a58", "6d6a4c", "7a5a40")[i % 3])
    m.tube((0.60, y0 + 0.02, z0 - 0.05), (0.46, y1 + 0.18, z0 - 0.03), 0.014, 0.014, WOOD_LIGHT, 5)  # a broom
    m.lathe([(0.05, y1 + 0.17), (0.075, y1 + 0.30), (0, y1 + 0.30)], "b98a45", 7, 0.46, z0 - 0.03)


def heart(m, x, y, z, r, tint, way):
    t = np.linspace(0, 2 * np.pi, 17)[:-1]
    p = [(x, y + r * (13 * np.cos(a) - 5 * np.cos(2 * a) - 2 * np.cos(3 * a) - np.cos(4 * a)) / 16, z - way * r * np.sin(a) ** 3) for a in t]
    for i in range(16):
        tri = [(x, y, z), p[i], p[(i + 1) % 16]]
        m.poly(tri[::-1], tint)


def omnibus():
    """The town's omnibus: open sides with curtains, seats either side of the
    aisle, a railed roof. Written so that 1.3 times the file is the size in metres
    TownBus works with: 9 long, 2.4 wide, the floor at 0.55, a rider at (0.62, 1.8)."""
    m = Model()
    paint, panel, cream = "7a2a2c", "9a4238", "d6c39a"
    k = 1.3
    half, b0, b1, floor, belt, eave, top = 1.0 / k, -4.22 / k, 3.28 / k, 0.55 / k, 1.32 / k, 2.50 / k, 3.02 / k
    axles, big = (2.72 / k, -2.85 / k), 0.40
    sides = np.linspace(0, 1, 9)
    m.box(0, 0.27, (b0 + b1) / 2 + 0.2, half * 1.2, 0.10, b1 - b0 + 0.3, WOOD_DARK)
    out = [ring(half - 0.10, b0 + 0.12, b1 - 0.08, 0.12, sides, 0.34), ring(half, b0, b1, 0.16, sides, floor + 0.03), ring(half, b0, b1, 0.16, sides, belt - 0.05),
           ring(half + 0.025, b0 - 0.025, b1 + 0.025, 0.16, sides, belt - 0.04), ring(half + 0.025, b0 - 0.025, b1 + 0.025, 0.16, sides, belt)]
    m.shell(out, lambda i, j: WOOD_DARK if i == 0 else BRASS if i == 3 else paint)
    inner = lambda y: ring(half - 0.045, b0 + 0.045, b1 - 0.045, 0.13, sides, y)
    m.shell([out[-1], inner(belt), inner(floor)], WOOD_LIGHT, smooth=False)
    p = inner(floor)
    m.poly(p[::-1] if np.cross(p[1] - p[0], p[2] - p[1])[1] < 0 else p, "6e4a30")
    # Posts, and curtains tied back beside them.
    posts = np.linspace(b0 + 0.16, b1 - 0.16, 7)
    for s in (-1, 1):
        for i, z in enumerate(posts):
            m.box(s * (half - 0.02), belt, z, 0.05, eave - belt, 0.09 if i in (0, 6) else 0.06, paint)
            for way in (-1, 1):
                if (i == 0 and way < 0) or (i == 6 and way > 0):
                    continue
                x = s * (half - 0.035)
                quad = [(x, eave, z + way * 0.03), (x, eave, z + way * 0.30), (x, eave - 0.28, z + way * 0.11), (x, belt + 0.06, z + way * 0.07), (x, belt + 0.06, z + way * 0.03)]
                m.poly(quad, cream)
                m.poly(quad[::-1], cream)
        for i, (z0, z1) in enumerate(zip(posts, posts[1:])):
            framed(m, s, s * half, z0 + 0.05, z1 - 0.05, floor + 0.09, belt - 0.09, panel, BRASS)
            if i == 3:
                star(m, s * (half + 0.012), (floor + belt) / 2, (z0 + z1) / 2, 0.13, BRASS, s)
            m.box(s * (half - 0.01), eave - 0.07, (z0 + z1) / 2, 0.035, 0.07, z1 - z0, BRASS)
    for z in (b0 + 0.02, b1 - 0.02):
        for x in (-half + 0.16, 0.0 if z < 0 else None, half - 0.16):
            if x is not None:
                m.box(x, belt, z, 0.07, eave - belt, 0.05, paint)
    # The roof: a painted ceiling, a gutter, a low dome, rails and lanterns.
    o = half + 0.085
    tops = [ring(o, b0 - 0.10, b1 + 0.16, 0.18, sides, eave), ring(o, b0 - 0.10, b1 + 0.16, 0.18, sides, eave + 0.05), ring(o - 0.03, b0 - 0.07, b1 + 0.13, 0.18, sides, eave + 0.055), ring(o - 0.20, b0 + 0.08, b1 - 0.02, 0.16, sides, top)]
    spine = tops[-1].copy()
    spine[:, 0] *= 0
    spine[:, 1] += 0.03
    under = tops[0].copy()
    under[:, 0] *= 0
    m.shell([under, *tops, spine], lambda i, j: cream if i == 0 else BRASS if i in (1, 2) else "4a2422")
    for s in (-1, 1):
        x = s * (o - 0.22)
        for z in np.linspace(b0 + 0.25, b1 - 0.35, 6):
            m.tube((x, top - 0.02, z), (x, top + 0.13, z), 0.012, 0.012, BRASS, 5)
        m.tube((x, top + 0.13, b0 + 0.25), (x, top + 0.13, b1 - 0.35), 0.014, 0.014, BRASS, 5)
        for z in (b0 + 0.10, b1 - 0.02):
            crystal_lamp(m, s * (half + 0.10), 1.55, z, 1.15, (CRYSTAL, CRYSTAL_LIGHT) if z > 0 else (RUBY, RUBY_LIGHT))
    for x, z, w, h, d, tint in ((-0.2, -2.2, 0.5, 0.17, 0.42, WOOD_LIGHT), (0.25, -1.6, 0.36, 0.22, 0.5, "7a5a40"), (-0.1, -1.0, 0.44, 0.14, 0.36, "35583f")):
        m.box(x, top + 0.01, z, w, h, d, tint)
        m.box(x, top + 0.05, z, w + 0.01, 0.02, d + 0.01, BRASS)
    # The board its name goes on, over the windscreen.
    m.box(0, eave - 0.02, b1 + 0.15, 1.30, 0.25, 0.05, "241c22")
    for y in (eave - 0.03, eave + 0.22):
        m.box(0, y, b1 + 0.155, 1.34, 0.025, 0.06, BRASS)
    # Seats in pairs, the driver's bench and wheel.
    z = (-4.5 + 1.6) / k
    while z < 2.3 / k:
        for s in (-1, 1):
            m.box(s * 0.45, floor, z, 0.48, 0.28, 0.26, WOOD)
            m.box(s * 0.45, floor + 0.28, z, 0.54, 0.075, 0.33, "35583f")
            m.box(s * 0.45, floor + 0.30, z - 0.18, 0.54, 0.44, 0.06, "35583f")
            m.box(s * 0.45, floor + 0.73, z - 0.18, 0.56, 0.03, 0.075, BRASS)
        z += 1.1 / k
    m.tube((-0.40, floor + 0.55, b1 - 0.26), (-0.40, floor + 0.60, b1 - 0.29), 0.15, 0.15, WOOD, 14)
    m.tube((-0.40, floor, b1 - 0.10), (-0.40, floor + 0.55, b1 - 0.26), 0.02, 0.02, BRASS, 6)
    # The nose with its grille and crystal, the lamps, the bumper, steps.
    n0, n1 = b1 - 0.02, 4.46 / k
    a = np.linspace(-0.35, np.pi + 0.35, 13)
    hull = lambda q: [(np.cos(u) * 0.46 * q, 0.62 + (np.sin(u) * 0.40 if np.sin(u) > 0 else np.sin(u) * 0.6) * q) for u in a]
    for (za, ka), (zz, kz) in zip(((n0, 1.0), ((n0 + n1) / 2, 0.99)), (((n0 + n1) / 2, 0.99), (n1, 0.92))):
        p, q = hull(ka), hull(kz)
        for i in range(12):
            m.poly([(*p[i], za), (*p[i + 1], za), (*q[i + 1], zz), (*q[i], zz)], paint)
    m.poly([(x, y, n1 + 0.004) for x, y in hull(0.95)], BRASS)
    m.poly([(x, y, n1 + 0.008) for x, y in hull(0.80)], IRON)
    for x in np.linspace(-0.27, 0.27, 7):
        m.tube((x, 0.46, n1 + 0.014), (x, 0.62 + 0.29 * np.sqrt(1 - (x / 0.40) ** 2), n1 + 0.014), 0.010, 0.010, BRASS, 4, False)
    for i in range(6):
        u, v = 2 * np.pi * i / 6, 2 * np.pi * (i + 1) / 6
        m.poly([(0, 0.70, n1 + 0.05), (np.sin(v) * 0.09, 0.70 + np.cos(v) * 0.12, n1 + 0.02), (np.sin(u) * 0.09, 0.70 + np.cos(u) * 0.12, n1 + 0.02)], CRYSTAL_LIGHT if i % 2 else CRYSTAL)
    m.tube((-0.78, 0.36, n1 + 0.0), (0.78, 0.36, n1 + 0.0), 0.032, 0.032, BRASS, 8)
    for s in (-1, 1):
        m.tube((s * 0.42, 0.62, n1 - 0.12), (s * 0.62, 0.60, n1 - 0.09), 0.018, 0.018, BRASS, 5)
        crystal_lamp(m, s * 0.62, 0.74, n1 - 0.09, 1.5)
        m.box(s * 0.83, 0.27, (axles[0] + axles[1]) / 2, 0.17, 0.035, axles[0] - axles[1] - 1.0, WOOD_LIGHT)
        m.box(s * 0.915, 0.262, (axles[0] + axles[1]) / 2, 0.012, 0.05, axles[0] - axles[1] - 1.0, BRASS)
        for z in axles:
            mudguard(m, *sorted((s * (half - 0.02), s * 0.918)), z, big + 0.05, big, paint)
    for z in axles:
        m.tube((-0.85, big, z), (0.85, big, z), 0.035, 0.035, IRON, 6, False)
    parts = [("body", m, (0, 0, 0))]
    w = spoked(big, rim="38241c", spokes=12)
    for label, z in zip(("front", "back"), axles):
        parts += [("wheel-%s-left" % label, w, (0.845, big, z)), ("wheel-%s-right" % label, other_side(w), (-0.845, big, z))]
    print("bus", write_parts("vehicles/bus.glb", parts, 1.0, False, "cars.png"))


SILVER = "a9adb8"


def main():
    carriage("sedan-sports", "232129", "7a1f27", 0.65, -1.27, 1.24, (0.70, -0.62), (-0.96, 0.36), 1.075, 0.72, rim="7a1f27", cloth="8a232b", lid="7a1f27")
    carriage("sedan", "6b4530", "caa877", 0.70, -1.27, 1.24, (0.70, -0.60), (-0.98, 0.36), 1.26, 0.77, cloth="35583f", lid="4a2f22")
    carriage("hatchback-sports", "2c3f66", "4a6288", 0.65, -1.36, 1.32, (0.80, -0.70), (-1.02, 0.44), 1.12, lid="1f2c4a", cloth="c9b68e")
    carriage("suv", "35513c", "55714f", 0.70, -1.24, 1.32, (0.78, -0.52), (-0.96, 0.44), 1.24, 0.77, lid="263a2c", cloth="b8924e", extra=roof_bags(1.25, -0.30))
    carriage("suv-luxury", "3a2c50", "5d4a78", 0.72, -1.38, 1.40, (0.85, -0.70), (-1.08, 0.48), 1.27, 0.78, lid="2a2040", cloth="c9b68e", doors=2, rim="38241c")
    carriage("taxi", "b8862e", "26242c", 0.70, -1.36, 1.32, (0.78, -0.70), (-1.04, 0.42), 1.26, 0.77, lid="26242c", cloth="7a1f27",
        extra=lambda m, w: (m.box(0, 1.255, -0.2, 0.36, 0.13, 0.05, "26242c"), m.box(0, 1.27, -0.2, 0.31, 0.10, 0.06, "e9c56a")))
    carriage("van", "8d3b34", "d6c39a", 0.75, -1.38, 1.32, (0.80, -0.72), (-1.10, 0.46), 1.36, 0.80, lid="4a2422", cloth="c9b68e", doors=2, extra=roof_bags(1.37, -0.50))
    carriage("delivery", "3f2a4c", "755389", 0.75, -1.60, 1.55, (1.01, -0.61), (0.02, 0.66), 1.30, 0.78, lid="2c2038", cloth="d6c39a", doors=0, trunk=False, extra=parcel_van)
    carriage("truck", "4a6240", "6d8558", 0.75, -1.47, 1.42, (0.86, -0.76), (0.02, 0.52), 1.22, 0.76, lid="33452c", cloth="d6c39a", doors=0, trunk=False, extra=farm_load)
    carriage("delivery-flat", "7a4a26", "a87842", 0.75, -1.62, 1.55, (1.01, -0.61), (0.02, 0.66), 1.27, 0.78, lid="4e2f1a", cloth="35583f", doors=0, trunk=False, extra=goods_load)
    carriage("garbage-truck", "3f5a3e", "5d7a52", 0.78, -1.66, 1.68, (1.11, -0.51), (0.26, 0.78), 1.30, 0.78, lid="2a3d2a", cloth="8a7a58", doors=0, trunk=False, extra=bin_wagon)
    carriage("firetruck", "8a2622", "b0382c", 0.75, -1.68, 1.62, (0.96, -0.66), (0.02, 0.62), 1.36, 0.80, lid="5a1a1a", cloth="d6c39a", rim="6a201f", doors=0, trunk=False, extra=water_wagon)
    carriage("police", "26304e", "3a4870", 0.75, -1.50, 1.34, (0.81, -0.81), (-1.16, 0.47), 1.22, 0.74, trimmed=SILVER, lid="1b2338", cloth=SILVER, rim="26304e",
        extra=lambda m, w: (m.box(0, 1.215, -0.35, 0.62, 0.03, 0.12, IRON), crystal_lamp(m, -0.22, 1.36, -0.35, 1.0, (RUBY, RUBY_LIGHT)), crystal_lamp(m, 0.22, 1.36, -0.35, 1.0)))
    def healer(m, w):
        for s in (-1, 1):
            m.tube((s * (w - 0.01), 1.17, -0.33), (s * (w + 0.075), 1.17, -0.33), 0.19, 0.19, BRASS, 18)
            m.tube((s * (w - 0.01), 1.17, -0.33), (s * (w + 0.082), 1.17, -0.33), 0.165, 0.165, "efe3c8", 18)
            heart(m, s * (w + 0.086), 1.175, -0.33, 0.115, "a83a48", s)
        crystal_lamp(m, 0, 1.80, -0.33, 1.2)
        rack(m, w + 0.12, -1.10, 0.30, 1.66, BRASS)
    carriage("ambulance", "d6cbb0", "2f6462", 0.75, -1.65, 1.58, (1.01, -0.91), (-1.32, 0.66), 1.66, 0.82, lid="2f6462", cloth="efe3c8", doors=2, extra=healer)
    omnibus()
    save_pictures("cars")


if __name__ == "__main__":
    main()
