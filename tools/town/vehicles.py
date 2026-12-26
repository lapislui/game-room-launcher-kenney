"""Builds the drawn cars, small and rounded, to stand in for Kenney's Car Kit:
same file names, same size, same wheel names, front at +z.

    python3 tools/town/vehicles.py      needs numpy and pillow

Writes assets/models/drawn/kenney_car_kit/*.glb and assets/models/drawn/cars.png.
Units are the kit's own (the game shows them 1.3 times larger).
"""
import numpy as np

from kit import Model, save_pictures, write_parts

GLASS, SHINE, BLACK, DARK = "3d6a94", "9fcdea", "1d1c26", "34343f"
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


YOURS = [(-1.3, 0.64), (-0.75, 0.72), (0.45, 0.72), (0.85, 0.69), (1.25, 0.50)]
GOLD, RED, INK = "f0b83c", "c4262e", "23222e"


def yours(m, half):
    """Keval's: black and red with gold lines."""
    for s in (-1, 1):
        x = s * (half + 0.003)
        # A gold line that kicks up over the back wheel, and a red flash under it.
        path = [(1.13, 0.455), (0.30, 0.47), (-0.30, 0.50), (-1.12, 0.60)]
        for (z0, y0), (z1, y1) in zip(path, path[1:]):
            q = [(x + s * 0.004, y0, z0), (x + s * 0.004, y0 + 0.022, z0), (x + s * 0.004, y1 + 0.022, z1), (x + s * 0.004, y1, z1)]
            m.poly(q[::-1] if s > 0 else q, GOLD)
        for z0, z1, y0, y1 in ((0.27, -0.27, 0.20, 0.40),):
            q = [(x + s * 0.003, y0, z0 + 0.03), (x + s * 0.003, y1, z0 - 0.02), (x + s * 0.003, y1 + 0.02, z1 - 0.06), (x + s * 0.003, y0, z1)]
            m.poly(q[::-1] if s > 0 else q, RED)
        m.box(s * 0.42, 0.62, -1.10, 0.035, 0.17, 0.10, INK)  # the wing's legs
    m.sweep([(-1.22, 0.785), (-0.98, 0.765), (-0.98, 0.785), (-1.22, 0.82)], -0.58, 0.58, RED, GOLD)
    for x in (-0.10, 0.10):  # stripes over the bonnet
        for z0, z1 in zip((0.60, 0.70, 0.80, 0.90, 1.0), (0.70, 0.80, 0.90, 1.0, 1.10)):
            y0, y1 = (float(ease(YOURS, z)) + 0.030 for z in (z0, z1))
            m.poly([(x - 0.045, y0, z0), (x - 0.045, y1, z1), (x + 0.045, y1, z1), (x + 0.045, y0, z0)], RED)
    m.box(0, 0.175, 1.20, 1.0, 0.03, 0.12, GOLD)  # chin
    for s in (-1, 1):
        m.tube((s * 0.33, 0.21, -1.22), (s * 0.33, 0.21, -1.30), 0.045, 0.045, CHROME, 10)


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
    car("sedan-sports", INK, 0.65, -1.27, 1.24, (0.66, -0.66), YOURS, (-0.98, 0.58),
        0.70, 1.08, RED, yours, lean=(0.52, 0.46), posts=(0.42,), radius=0.12, middle=GOLD, spokes=6, lamp=0.42, bar=GOLD, mirror=RED, bulge=0.04)
    car("sedan", "e8e2d2", 0.75, -1.27, 1.24, (0.66, -0.66), [(-1.3, 0.66), (-0.8, 0.72), (0.5, 0.70), (0.85, 0.66), (1.25, 0.56)], (-0.92, 0.62),
        0.70, 1.24, CHROME, None, lean=(0.36, 0.30), round_=True, line="b8573f", lamp=0.46, top="b8573f")
    car("hatchback-sports", "3f8fae", 0.65, -1.40, 1.36, (0.81, -0.81), [(-1.4, 0.72), (0.5, 0.72), (0.98, 0.70), (1.4, 0.52)], (-1.30, 0.70),
        0.70, 1.10, CHROME, None, lean=(0.50, 0.30), posts=(0.55,), radius=0.13, top=INK, mirror=INK, lamp=0.44)
    car("suv", "5d8a5a", 0.75, -1.16, 1.32, (0.76, -0.56), [(-1.2, 0.78), (0.6, 0.78), (0.9, 0.76), (1.35, 0.70)], (-1.10, 0.66),
        0.77, 1.26, "f0ead8", lambda m, h: (rack(m, h, -0.85, 0.15, 1.27), m.tube((0, 0.60, -1.16), (0, 0.60, -1.30), 0.26, 0.25, BLACK, 16), m.tube((0, 0.60, -1.29), (0, 0.60, -1.315), 0.17, 0.17, "f0ead8", 14)),
        lean=(0.20, 0.08), round_=True, top="f0ead8", lamp=0.56, lip=DARK)
    car("suv-luxury", "2f3f6e", 0.75, -1.38, 1.42, (0.81, -0.71), [(-1.4, 0.76), (0.6, 0.76), (0.95, 0.73), (1.45, 0.62)], (-1.30, 0.70),
        0.75, 1.24, CHROME, None, lean=(0.38, 0.22), posts=(0.33, 0.66), lamp=0.52, door=(0.58, -0.02))
    car("taxi", "f2bf3c", 0.75, -1.38, 1.32, (0.76, -0.76), [(-1.4, 0.68), (-0.85, 0.73), (0.55, 0.72), (0.9, 0.67), (1.35, 0.57)], (-1.02, 0.68),
        0.72, 1.28, CHROME, lambda m, h: (m.box(0, 1.30, -0.15, 0.40, 0.13, 0.15, "f4f0e6"), m.box(0, 1.33, -0.15, 0.30, 0.05, 0.158, "c4262e"), stripe(m, h, -0.36, 0.36, 0.36, 0.07, INK)),
        lean=(0.34, 0.30), round_=True, lamp=0.47, line=INK)
    car("van", "f0ece2", 0.75, -1.38, 1.32, (0.76, -0.76), [(-1.4, 0.74), (0.9, 0.74), (1.1, 0.72), (1.35, 0.66)], (-1.36, 1.14),
        0.74, 1.30, CHROME, lambda m, h: rack(m, h, -1.0, 0.2, 1.32), lean=(0.34, 0.05), posts=(0.33, 0.66), line="4aa3a0", round_=True, lamp=0.52, door=(0.98, 0.38), radius=0.15)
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
