"""Builds the pets: the red dragon, fox, wolf, owl and baby golem. Every shape
is made here in code, with the same drawn look as the characters
(tools/hero/outfits.py has the workshop).

    python3 tools/pets/pets.py [name ...]     needs numpy and pillow

Writes assets/models/pets/<name>.glb: a mesh on a small skeleton whose bones
all stand square to the world, so scripts/pets/pet_look.gd can move them in
code. Metres, y up, facing +z.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hero"))
from outfits import ROOT, Character, Shape, ball, bent, block, curve, frames, lofted, smooth, tube  # noqa: E402

FOLDER = ROOT / "assets/models/pets"


class Beast(Character):
    def __init__(self):
        Shape.palette = []
        self.bones, self.rests, self.parents, self.where = [], [], {}, {}
        self.body = Shape("Body")
        self.skin = Shape("Wings")  # drawn without the ink line
        self.face = None
        self.shapes = [self.body]
        self.picture = Image.new("RGB", (4, 4))

    def joint(self, name, parent, at):
        self.bone(name, parent, at) if parent else self._first(name, at)
        self.where[name] = np.asarray(at, float)

    def _first(self, name, at):
        rest = np.eye(4)
        rest[:3, 3] = at
        self.bones.append(name)
        self.rests.append(rest)

    def chain(self, bones, points, soft=0.35):
        """Weights for points along a line of bones, in order: each has what's past its joint."""
        points = np.asarray(points, float).reshape(-1, 3)
        joints = np.array([self.where[b] for b in bones])
        w = np.zeros((len(points), len(self.bones)))
        left = np.ones(len(points))
        for i in range(len(bones) - 1, 0, -1):
            way = joints[i] - joints[i - 1]
            size = np.linalg.norm(way)
            after = way if i == len(bones) - 1 else joints[i + 1] - joints[i]
            way = way / size + after / max(np.linalg.norm(after), 1e-6)
            way /= np.linalg.norm(way)
            k = smooth(-soft * size, soft * size, (points - joints[i]) @ way) * left
            w[:, self.bones.index(bones[i])] = k
            left = left - k
        w[:, self.bones.index(bones[0])] = left
        return w

    def spine(self, stops, bones, tint, belly=None, low=-0.35, sides=20, count=60, shine=0.05, squash=1.0):
        """One long body through (point, radius) stops, tail first. Keeps the line for spikes and scales."""
        n = np.arange(len(stops))
        t = np.linspace(0, len(stops) - 1, count)
        path = np.stack([curve(list(zip(n, [s[0][a] for s in stops])), t) for a in range(3)], 1)
        size = curve(list(zip(n, [s[1] for s in stops])), t)
        points, faces = tube(path, size * squash, size, sides, (0, 1, 0))
        side, up = frames(path, (0, 1, 0))
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        under = np.append(np.tile(np.sin(a) < low, count), [False, False])
        self.body.add(points, faces, tint if belly is None else (under, tint, belly), self.chain(bones, points), shine)
        self.line = (path, size * squash, size, side, up, bones)

    def at_line(self, k, turn, out=1.0):
        """A spot on the body: k (0 the tail .. 1), turn round it (0 the back). Its place, outwards, and on towards the head."""
        path, wide, deep, side, up, _ = self.line
        f = k * (len(path) - 1)
        i = min(int(f), len(path) - 2)
        g = f - i
        mix = lambda x: x[i] * (1 - g) + x[i + 1] * g
        way = mix(up) * np.cos(turn) + mix(side) * np.sin(turn)
        edge = mix(up) * np.cos(turn) * mix(deep) + mix(side) * np.sin(turn) * mix(wide)
        on = path[i + 1] - path[i]
        return mix(path) + edge * out, way / np.linalg.norm(way), on / np.linalg.norm(on)

    def cone(self, root, tip, wide, tint, weights, sides=6, bend=None, shine=0.1, deep=None, count=5):
        path = bent(root, (np.asarray(root) + tip) / 2 if bend is None else bend, tip, count)
        t = np.linspace(0, 1, count)
        size = wide * np.maximum(1 - t**1.3, 0.03)
        points, faces = tube(path, size, size if deep is None else size * deep, sides)
        self.body.add(points, faces, tint, weights(points), shine)

    def lump(self, at, size, tint, weights, shine=0.05, rows=8, cols=14):
        points, faces = ball(at, size, rows, cols)
        self.body.add(points, faces, tint, weights(points), shine)

    def leg(self, name, joints, sizes, tint, sock=None, sides=12, up="body", deep=1.0, line=0.62):
        """Bones name_0.. at the joints, and one soft tube through them."""
        for i, at in enumerate(joints[:-1]):
            self.joint("%s_%d" % (name, i), up if i == 0 else "%s_%d" % (name, i - 1), at)
        n = np.arange(len(joints))
        t = np.linspace(0, len(joints) - 1, 22)
        path = np.stack([np.interp(t, n, [j[a] for j in joints]) for a in range(3)], 1)
        path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
        size = curve(list(zip(n, sizes)), t)
        points, faces = tube(path, size, size * deep, sides)
        far = np.append(np.repeat(t / t[-1], sides), [0, 1])
        self.body.add(points, faces, tint if sock is None else (far > line, tint, sock), Beast.chain(self, [name + "_%d" % i for i in range(len(joints) - 1)], points, 0.25), 0.05)

    def one(self, bone):
        return lambda p: self.on(bone, len(np.reshape(p, (-1, 3))))

    def eye(self, at, size, tint, bone, look=(0, 0, 1), slit=True, pupil="17120f", glow=0.0):
        look = np.asarray(look, float) / np.linalg.norm(look)
        if "eyes" not in self.bones:  # they shut by being squashed flat
            self.joint("eyes", bone, (0, at[1], at[2]))
        bone = "eyes"
        self.lump(at, np.full(3, size), tint, self.one(bone), glow, 8, 12)
        front = np.asarray(at) + look * size * 0.62
        self.lump(front, (size * 0.24, size * 0.62, size * 0.5) if slit else np.full(3, size * 0.62), pupil, self.one(bone), 0.0, 6, 10)
        spark = np.asarray(at) + look * size * 1.02 + [size * 0.16, size * 0.36, 0]
        self.lump(spark, np.full(3, size * 0.17), "ffffff", self.one(bone), 0.0, 5, 8)

    def sheet(self, rows, outside, inside, weights, thick=0.012):
        """A two-sided skin through rows of points (a wing)."""
        rows = np.asarray(rows, float)
        from outfits import grid
        points = rows.reshape(-1, 3)
        faces = grid(rows.shape[0], rows.shape[1], False)
        a, b, c = points[faces[:, 0]], points[faces[:, 1]], points[faces[:, 2]]
        if np.cross(b - a, c - a)[:, 1].sum() < 0:
            faces = faces[:, ::-1]
        w = weights(points)
        self.skin.add(points, faces, outside, w)
        self.skin.add(points - [0, thick, 0], faces[:, ::-1], inside, w)


def dragon():
    """About as big as a horse: rust-red scales, a tan belly and jaw, ribbed horns, yellow eyes."""
    b = Beast()
    red, dark, light, tan, line, bone = "9c3a22", "6f2718", "b84a2b", "c9a45c", "8f6f37", "e2cd94"
    head = np.array([0, 2.52, 1.22])
    b.joint("body", None, (0, 1.32, -0.1))
    b.joint("neck_0", "body", (0, 1.52, 0.62))
    b.joint("neck_1", "neck_0", (0, 1.86, 0.98))
    b.joint("neck_2", "neck_1", (0, 2.22, 1.06))
    b.joint("head", "neck_2", head)
    b.joint("jaw", "head", head + [0, -0.07, 0.10])
    tail = [(0, 1.26, -0.75), (0, 1.02, -1.3), (0, 0.80, -1.85), (0, 0.66, -2.4), (0, 0.60, -2.95)]
    for i, at in enumerate(tail):
        b.joint("tail_%d" % i, "body" if i == 0 else "tail_%d" % (i - 1), at)
    stops = [((0, 0.62, -3.55), 0.012), ((0, 0.60, -2.95), 0.055), ((0, 0.66, -2.4), 0.10), ((0, 0.80, -1.85), 0.155), ((0, 1.02, -1.3), 0.23), ((0, 1.26, -0.75), 0.36),
        ((0, 1.30, -0.15), 0.42), ((0, 1.38, 0.40), 0.43), ((0, 1.62, 0.80), 0.30), ((0, 1.95, 1.02), 0.225), ((0, 2.28, 1.07), 0.190), ((0, 2.52, 1.24), 0.175)]
    # The tail's bones run the other way, so the two halves are weighed apart.
    normal = b.chain
    back, front = ["body"] + ["tail_%d" % i for i in range(5)], ["body", "neck_0", "neck_1", "neck_2", "head"]

    def both(_bones, points, soft=0.35):
        points = np.asarray(points, float).reshape(-1, 3)
        return np.where((points[:, 2] < -0.1)[:, None], normal(back, points, soft), normal(front, points, soft))
    b.chain = both
    skin = lambda p: both(None, p)
    b.spine(stops, None, red, tan, -0.42, 24, 84, squash=0.92)
    for k in np.linspace(0.16, 0.985, 34):  # the plates of the belly
        path = [b.at_line(k + 0.012 * abs(a) ** 2, np.pi + a, 1.008)[0] for a in np.linspace(-1.05, 1.05, 11)]
        points, faces = tube(path, 0.009, 0.006, 4)
        b.body.add(points, faces, line, skin(points))
    row = 0
    for k in np.linspace(0.10, 0.97, 44):  # scales, each over the next
        size = 0.055 + 0.075 * smooth(0.12, 0.5, k) * smooth(1.05, 0.75, k)
        for turn in np.arange(-1.75, 1.76, 0.5 if k > 0.22 else 0.8) + (0.25 if row % 2 else 0):
            if abs(turn) > 1.95:
                continue
            at, out, on = b.at_line(k, turn, 0.985)
            tip = at - on * size * 1.7 + out * size * 0.34
            points, faces = tube(bent(at + on * size * 0.5, at + out * size * 0.30, tip, 5), size * np.array([0.35, 0.75, 0.72, 0.42, 0.03]), size * 0.13, 5, out)
            b.body.add(points, faces, [red, light, red, dark][(row * 7 + int(turn * 10)) % 4], skin(points), 0.06)
        row += 1
    for k in np.linspace(0.05, 0.965, 27):  # spikes down the back
        at, out, on = b.at_line(k, 0, 0.93)
        tall = 0.09 + 0.17 * smooth(0.05, 0.3, k) + 0.08 * smooth(0.6, 0.95, k)
        b.cone(at, at + out * tall - on * tall * 0.75, tall * 0.34, dark, skin, 5, at + out * tall * 0.75, deep=0.45)
    # The head: brow and snout above, the tan jaw on its own bone.
    hold, chin = b.one("head"), b.one("jaw")
    t = np.linspace(0, 1, 26)
    z = -0.12 + 1.02 * t
    wide = curve([(0, 0.12), (0.12, 0.20), (0.3, 0.225), (0.48, 0.175), (0.68, 0.142), (0.86, 0.130), (0.96, 0.10), (1, 0.05)], t)
    tall = curve([(0, 0.12), (0.12, 0.19), (0.3, 0.205), (0.48, 0.155), (0.68, 0.112), (0.86, 0.112), (0.96, 0.085), (1, 0.035)], t)
    mid = curve([(0, 0.0), (0.2, 0.04), (0.4, 0.035), (0.6, -0.01), (0.85, -0.02), (1, -0.05)], t)
    a = np.linspace(0, 2 * np.pi, 22, endpoint=False)
    rings = np.array([np.stack([np.cos(a) * w, m + np.where(np.sin(a) > 0, np.sin(a) * h, np.sin(a) * h * 0.55), np.full(22, zz)], 1) for w, h, m, zz in zip(wide, tall, mid, z)]) + head
    points, faces = lofted(rings)
    b.body.add(points, faces, red, hold(points), 0.06)
    t = np.linspace(0, 1, 18)
    z = 0.02 + 0.80 * t
    wide = curve([(0, 0.13), (0.3, 0.150), (0.6, 0.112), (0.88, 0.098), (1, 0.045)], t)
    tall = curve([(0, 0.11), (0.3, 0.090), (0.6, 0.066), (0.88, 0.074), (1, 0.03)], t)
    rings = np.array([np.stack([np.cos(a) * w, -0.17 + np.where(np.sin(a) > 0, np.sin(a) * h * 0.25, np.sin(a) * h), np.full(22, zz)], 1) for w, h, zz in zip(wide, tall, z)]) + head
    points, faces = lofted(rings)
    b.body.add(points, faces, tan, chin(points), 0.05)
    b.lump(head + [0, -0.125, 0.40], (0.095, 0.030, 0.33), "7c2a26", chin)
    b.lump(head + [0, -0.105, 0.42], (0.055, 0.028, 0.27), "c9727a", chin, 0.3)
    for s in (-1, 1):
        for i, (zz, x, long) in enumerate([(0.83, 0.050, 0.075), (0.77, 0.100, 0.125), (0.66, 0.122, 0.070), (0.56, 0.134, 0.085), (0.46, 0.150, 0.065), (0.36, 0.170, 0.070)]):
            b.cone(head + [s * x, -0.055, zz], head + [s * x * 0.98, -0.055 - long, zz + 0.012], 0.020, bone, hold, 6, shine=0.2)
        for zz, x, long in [(0.75, 0.050, 0.085), (0.68, 0.080, 0.110), (0.57, 0.092, 0.060), (0.46, 0.110, 0.070), (0.35, 0.125, 0.055)]:
            b.cone(head + [s * x, -0.165, zz], head + [s * x * 1.05, -0.165 + long, zz], 0.018, bone, chin, 6, shine=0.2)
        b.eye(head + [s * 0.158, 0.105, 0.245], 0.058, "f0bb2c", "head", (s * 0.85, 0.05, 0.5), glow=0.3)
        # A heavy brow, the cheek and the nostril.
        points, faces = tube(bent(head + [s * 0.225, 0.135, 0.08], head + [s * 0.215, 0.235, 0.24], head + [s * 0.10, 0.115, 0.43], 9), [0.03, 0.045, 0.052, 0.054, 0.052, 0.046, 0.038, 0.028, 0.01], 0.032, 8)
        b.body.add(points, faces, dark, hold(points), 0.06)
        b.lump(head + [s * 0.072, 0.052, 0.80], (0.042, 0.034, 0.055), red, hold)
        b.lump(head + [s * 0.094, 0.062, 0.825], (0.017, 0.017, 0.026), "2a100c", hold)
        # The horns: long, ribbed, back and up.
        path = bent(head + [s * 0.115, 0.15, 0.02], head + [s * 0.26, 0.34, -0.36], head + [s * 0.24, 0.72, -0.62], 16)
        size = 0.078 * (1 - np.linspace(0, 1, 16) ** 1.5) + 0.004
        points, faces = tube(path, size, sides=10)
        b.body.add(points, faces, bone, hold(points), 0.2)
        across, over = frames(path)
        for i in range(1, 11):
            ring = [path[i] + (across[i] * np.cos(q) + over[i] * np.sin(q)) * size[i] * 1.03 for q in np.linspace(0, 2 * np.pi, 13)]
            points, faces = tube(ring, 0.0055, sides=4)
            b.body.add(points, faces, "a88f55", hold(points))
        for y, back_, long in [(0.03, 0.02, 0.34), (-0.05, 0.06, 0.30), (0.10, -0.03, 0.24), (-0.12, 0.10, 0.20)]:  # cheek spikes
            root = head + [s * 0.17, y, back_]
            b.cone(root, root + [s * long * 0.55, long * 0.12, -long], 0.045, red if y > 0 else dark, hold, 6, root + [s * long * 0.45, 0.02, -long * 0.3], deep=0.6)
    for zz, tall_ in [(-0.02, 0.26), (0.12, 0.20), (0.27, 0.13), (0.62, 0.05), (0.72, 0.06)]:  # a crest, and bumps on the nose
        y = 0.20 if zz < 0.3 else 0.085
        b.cone(head + [0, y - 0.03, zz], head + [0, y + tall_, zz - tall_ * 0.8], tall_ * 0.28 + 0.01, dark, hold, 5, deep=0.5)
    for s, side in ((1, "l"), (-1, "r")):
        b.leg("leg_f" + side, [(s * 0.30, 1.32, 0.42), (s * 0.42, 0.84, 0.24), (s * 0.41, 0.36, 0.42), (s * 0.41, 0.08, 0.46)], [0.20, 0.135, 0.085, 0.085], red)
        b.leg("leg_b" + side, [(s * 0.27, 1.24, -0.55), (s * 0.42, 0.80, -0.30), (s * 0.40, 0.40, -0.72), (s * 0.40, 0.08, -0.60)], [0.27, 0.185, 0.080, 0.085], red)
        for leg, top, low, wide in (("leg_f" + side, (0.30, 1.40, 0.42), (0.42, 0.84, 0.24), (0.225, 0.15)), ("leg_b" + side, (0.27, 1.34, -0.55), (0.42, 0.80, -0.30), (0.295, 0.20))):
            down = np.array([s * 1.0, 1, 1]) * low - np.array([s * 1.0, 1, 1]) * top  # scales on the shoulder and thigh
            chain_ = lambda p, leg=leg: normal([leg + "_0", leg + "_1"], p, 0.25)
            for r in range(8):
                u = 0.12 + r * 0.115
                for q in np.linspace(-1.25, 1.25, 6) + (0.2 if r % 2 else 0):
                    out = np.array([s * np.cos(q), 0.12, np.sin(q)])
                    out /= np.linalg.norm(out)
                    at = np.array([s * top[0], top[1], top[2]]) + down * u + out * (wide[0] * (1 - u) + wide[1] * u) * [0.96, 1, 0.96]
                    on = -down / np.linalg.norm(down)
                    big = 0.075 * (1.1 - 0.4 * u)
                    points, faces = tube(bent(at + on * big * 0.6, at + out * big * 0.25, at - on * big * 1.6 + out * big * 0.10, 5), big * np.array([0.35, 0.8, 0.75, 0.42, 0.03]), big * 0.13, 5, out)
                    b.body.add(points, faces, [red, light, red, dark][(r * 3 + int(q * 4)) % 4], chain_(points), 0.06)
        for leg, (x, y, zz) in (("leg_f" + side, (0.41, 0.075, 0.52)), ("leg_b" + side, (0.40, 0.075, -0.54))):
            foot = b.one(leg + "_2")
            b.lump((s * x, y, zz), (0.115, 0.075, 0.155), red, foot)
            for k in (-1, 0, 1):
                root = np.array([s * x + k * 0.072, 0.06, zz + 0.10])
                b.lump(root, (0.036, 0.045, 0.075), dark, foot)
                b.cone(root + [0, 0, 0.04], root + [k * 0.02, -0.05, 0.17], 0.026, bone, foot, 6, root + [k * 0.01, 0.03, 0.12], 0.2)
        # The wing: arm, forearm, and three long fingers that hold the skin.
        root, elbow, wrist = np.array([s * 0.22, 1.66, 0.28]), np.array([s * 0.86, 2.06, 0.02]), np.array([s * 1.50, 2.14, 0.26])
        for i, at in enumerate((root, elbow, wrist)):
            b.joint("wing_%s_%d" % (side, i), "body" if i == 0 else "wing_%s_%d" % (side, i - 1), at)
        bones = ["wing_%s_%d" % (side, i) for i in range(3)]
        arm = lambda p, bones=bones: normal(bones, p, 0.25)
        tips = [np.array([s * 3.05, 1.96, -0.10]), np.array([s * 2.62, 1.80, -0.92]), np.array([s * 1.75, 1.70, -1.32])]
        inside = np.array([s * 0.20, 1.52, -0.72])
        points, faces = tube(np.vstack([np.linspace(root, elbow, 7)[:-1], np.linspace(elbow, wrist, 7)]), np.linspace(0.095, 0.050, 13), sides=8)
        b.body.add(points, faces, red, arm(points), 0.06)
        rims = []
        for tip in tips:
            path = bent(wrist, (wrist + tip) / 2 + [0, 0.10, 0.10], tip, 11)
            points, faces = tube(path, np.linspace(0.034, 0.006, 11), sides=6)
            b.body.add(points, faces, dark, arm(points))
            rims.append(path)
        b.cone(wrist, wrist + [s * 0.06, 0.20, 0.16], 0.034, bone, b.one(bones[2]), 6)
        lead = np.vstack([np.linspace(root, elbow, 6)[:-1], np.linspace(elbow, wrist, 6)])
        web = "b9603a"
        for one, two in ((rims[0], rims[1]), (rims[1], rims[2])):  # between the fingers, the edge drawn in
            sheet = [one * (1 - u) + two * u - np.outer(np.linspace(0, 1, 11) ** 2, (one[-1] + two[-1]) / 2 - wrist) * 0.22 * np.sin(np.pi * u) - [0, 0.02 * np.sin(np.pi * u), 0] for u in np.linspace(0, 1, 9)]
            b.sheet(sheet, web, "a04f30", arm)
        near = np.array([bent(rims[2][k], rims[2][k] * 0.4 + (lead[10 - k] if k < 11 else root) * 0.6, inside * (k / 10) + wrist * (1 - k / 10), 9) for k in range(11)])
        # From the last finger in to the body, under the arm.
        edge = bent(tips[2], (tips[2] + inside) / 2 + [0, 0.05, 0.35], inside, 11)
        near = [lead[::-1] * (1 - u) + np.vstack([rims[2][int(round(u * 10))] * (1 - k) + edge[int(round(k * 10))] * k if False else (wrist * (1 - u) + tips[2] * u) * (1 - k) + (root * (1 - u) + inside * u) * k for k in np.linspace(0, 1, 11)]) * u for u in np.linspace(0, 1, 9)]
        near = np.array(near)
        near[:, :, 2] += np.outer(np.linspace(0, 1, 9) ** 2, np.sin(np.linspace(0, np.pi, 11))) * 0.22
        b.sheet(near, web, "a04f30", arm)
    b.shapes.append(b.skin)
    # A blade at the end of the tail.
    for s in (-1, 1):
        b.cone((0, 0.61, -3.30), (s * 0.20, 0.62, -3.62), 0.06, dark, skin, 5, (s * 0.20, 0.62, -3.36), deep=0.3)
    return b


def hound(fur, dark, pale, high, long, bulk, snout, ear, brush, eyes, tip=None):
    """A fox or a wolf: `high` at the shoulder, `long` from chest to hips."""
    b = Beast()
    h, l, w = high, long, bulk
    chest, hips = np.array([0, h * 0.86, l * 0.42]), np.array([0, h * 0.88, -l * 0.45])
    head = np.array([0, h * 1.28, l * 0.42 + h * 0.36])
    b.joint("body", None, (0, h * 0.86, 0))
    b.joint("neck_0", "body", chest + [0, h * 0.12, h * 0.06])
    b.joint("head", "neck_0", head)
    size = h * 0.165 * w
    b.joint("jaw", "head", head + [0, -size * 0.35, size * 0.4])
    ends = [hips + np.array([0, h * 0.02 - h * 0.13 * i - h * 0.02 * i * i, -h * (0.10 + 0.27 * i)]) * [1, 1, 1] for i in range(4)]
    for i, at in enumerate(ends):
        b.joint("tail_%d" % i, "body" if i == 0 else "tail_%d" % (i - 1), at)
    b.spine([(hips + [0, -h * 0.02, -h * 0.13], h * 0.09 * w), (hips, h * 0.185 * w), ((0, h * 0.86, -l * 0.12), h * 0.18 * w), ((0, h * 0.84, l * 0.2), h * 0.215 * w), (chest, h * 0.215 * w),
        (chest + [0, h * 0.2, h * 0.17], h * 0.17 * w), (head + [0, -h * 0.02, -h * 0.03], h * 0.13 * w)], ["body", "neck_0", "head"], fur, pale, -0.5, 18, 40, squash=0.82)
    skin = lambda p: b.chain(["body", "neck_0", "head"], p)
    # Ruff: tufts round the neck and down the chest.
    rng = np.random.default_rng(3)
    for k in np.linspace(0.62, 0.94, 6):
        for turn in np.arange(-3.1, 3.1, 0.62):
            at, out, on = b.at_line(k, turn + rng.uniform(-0.15, 0.15), 0.93)
            s = h * 0.085 * w
            b.cone(at + on * s * 0.3, at - on * s * 1.9 + out * s * 0.55, s * 0.62, pale if abs(abs(turn) - np.pi) < 1.0 else (dark if abs(turn) < 0.5 and tip != "fox" else fur), skin, 5, deep=0.45, shine=0.0)
    # Head and muzzle.
    hold = b.one("head")
    b.lump(head + [0, 0, 0], (size * 1.02, size * 0.92, size * 1.08), fur, hold, rows=10, cols=18)
    for s in (-1, 1):
        b.lump(head + [s * size * 0.52, -size * 0.36, size * 0.34], (size * 0.52, size * 0.46, size * 0.62), pale, hold)
        for k in range(3):  # cheek fur
            root = head + [s * size * 0.72, -size * (0.12 + 0.24 * k), size * 0.1]
            b.cone(root, root + [s * size * 0.62, -size * 0.30, -size * 0.55], size * 0.26, pale, hold, 5, deep=0.5)
        root = head + [s * size * 0.55, size * 0.55, -size * 0.12]
        b.cone(root, root + [s * size * 0.30, size * ear, -size * 0.10], size * 0.40, fur if tip != "fox" else dark, hold, 7, deep=0.42, count=7)
        b.cone(root + [0, 0, size * 0.13], root + [s * size * 0.27, size * ear * 0.80, size * 0.02], size * 0.26, pale, hold, 6, deep=0.42, count=6)
        b.eye(head + [s * size * 0.47, size * 0.17, size * 0.80], size * 0.20, eyes, "head", (s * 0.42, 0.05, 0.9), slit=tip == "fox")
        points, faces = tube(bent(head + [s * size * 0.20, size * 0.34, size * 0.98], head + [s * size * 0.52, size * 0.52, size * 0.92], head + [s * size * 0.78, size * 0.40, size * 0.66], 7), size * np.array([0.03, 0.07, 0.09, 0.10, 0.08, 0.06, 0.02]), size * 0.05, 6)
        b.body.add(points, faces, dark, hold(points))
    points, faces = tube([head + [0, -size * 0.16 - size * 0.06 * k, size * (0.6 + snout * k)] for k in np.linspace(0, 1, 7)], size * np.linspace(0.52, 0.24, 7), size * np.linspace(0.42, 0.21, 7), 12, (0, 1, 0))
    b.body.add(points, faces, (np.append(np.tile(np.sin(np.linspace(0, 2 * np.pi, 12, endpoint=False)) < 0.1, 7), [False, True]), fur, pale), hold(points))
    b.lump(head + [0, -size * 0.10, size * (0.64 + snout)], (size * 0.15, size * 0.12, size * 0.11), "1c1614", hold, 0.5)
    points, faces = tube([head + [0, -size * 0.50 + size * 0.02 * k, size * (0.45 + (snout - 0.05) * k)] for k in np.linspace(0, 1, 5)], size * np.linspace(0.32, 0.15, 5), size * np.linspace(0.12, 0.08, 5), 10, (0, 1, 0))
    b.body.add(points, faces, pale, b.on("jaw", len(points)))
    # A brush of a tail.
    path = np.array([bent(hips + [0, 0, -h * 0.08], ends[2] + [0, h * 0.10, 0], ends[3] + [0, 0, -h * 0.26], 16)])[0]
    t = np.linspace(0, 1, 16)
    size_ = h * brush * curve([(0, 0.35), (0.25, 0.75), (0.6, 1.0), (0.85, 0.7), (1, 0.05)], t)
    tail = ["tail_%d" % i for i in range(4)]
    points, faces = tube(path, size_, sides=12)
    far = np.append(np.repeat(t, 12), [0, 1])
    b.body.add(points, faces, (far > 0.72, fur, pale if tip == "fox" else dark), b.chain(tail, points), 0.0)
    for i in range(3, 14):
        for q in np.arange(0, 6.2, 1.25) + i * 0.6:
            across, over = frames(path)
            out = across[i] * np.cos(q) + over[i] * np.sin(q)
            on = path[i + 1] - path[i]
            root = path[i] + out * size_[i] * 0.82
            b.cone(root, root + on / np.linalg.norm(on) * size_[i] * 1.15 + out * size_[i] * 0.30, size_[i] * 0.36, (pale if tip == "fox" else dark) if t[i] > 0.70 else fur, lambda p: b.chain(tail, p), 5, deep=0.5, shine=0.0)
    for s, side in ((1, "l"), (-1, "r")):
        x = h * 0.13 * w
        b.leg("leg_f" + side, [(s * x, h * 0.78, chest[2] - h * 0.02), (s * x * 1.05, h * 0.46, chest[2] - h * 0.06), (s * x, h * 0.16, chest[2]), (s * x, h * 0.045, chest[2] + h * 0.02)],
            h * w * np.array([0.115, 0.066, 0.042, 0.042]), fur, dark, 10, line=0.5)
        b.leg("leg_b" + side, [(s * x * 0.9, h * 0.80, hips[2] + h * 0.02), (s * x * 1.1, h * 0.48, hips[2] + h * 0.10), (s * x, h * 0.22, hips[2] - h * 0.14), (s * x, h * 0.045, hips[2] - h * 0.07)],
            h * w * np.array([0.155, 0.090, 0.043, 0.042]), fur, dark, 10, line=0.62)
        for leg, zz in (("leg_f" + side, chest[2] + h * 0.055), ("leg_b" + side, hips[2] - h * 0.03)):
            b.lump((s * x, h * 0.042, zz), (h * 0.058 * w, h * 0.042, h * 0.085), dark, b.one(leg + "_2"))
    return b


def fox():
    return hound("c4632a", "35231d", "e8dcc6", 0.42, 0.50, 1.05, 0.95, 1.25, 0.135, "e0a030", "fox")


def wolf():
    return hound("767c88", "3d424e", "c9ccd0", 0.80, 0.86, 1.08, 1.12, 0.92, 0.115, "e8c04a")


def owl():
    """A round, brown owl with a pale face and big amber eyes."""
    b = Beast()
    brown, dark, pale, cream = "7a5636", "4a3322", "c8a97a", "e4d6b8"
    b.joint("body", None, (0, 0.22, 0))
    b.joint("head", "body", (0, 0.40, 0.02))
    b.joint("tail_0", "body", (0, 0.13, -0.10))
    hold, top = b.one("body"), b.one("head")
    b.lump((0, 0.235, 0), (0.135, 0.19, 0.125), brown, hold, rows=12, cols=20)
    b.lump((0, 0.225, 0.030), (0.112, 0.160, 0.105), cream, hold, rows=12, cols=20)
    for row, y in enumerate(np.linspace(0.34, 0.12, 6)):  # barred breast feathers
        for x in np.linspace(-0.075, 0.075, 5 if row % 2 else 4):
            z = 0.030 + 0.105 * np.sqrt(max(0.05, 1 - (x / 0.112) ** 2 - ((y - 0.225) / 0.16) ** 2))
            b.cone((x, y + 0.012, z - 0.004), (x, y - 0.022, z + 0.006), 0.012, brown, hold, 5, deep=0.4, shine=0.0, count=4)
    b.lump((0, 0.445, 0.015), (0.128, 0.112, 0.112), brown, top, rows=12, cols=20)
    for s in (-1, 1):
        b.lump((s * 0.052, 0.445, 0.072), (0.064, 0.072, 0.060), cream, top, rows=10, cols=16)
        for q in np.linspace(0, 2 * np.pi, 15)[:-1]:  # the ring of the face
            at = np.array([s * 0.052 + np.cos(q) * 0.066, 0.445 + np.sin(q) * 0.074, 0.078])
            b.cone(at * [1, 1, 1], at + [np.cos(q) * 0.018, np.sin(q) * 0.020, 0.006], 0.012, dark, top, 5, deep=0.5, shine=0.0, count=4)
        b.eye((s * 0.050, 0.450, 0.110), 0.034, "e8982a", "head", (s * 0.22, 0, 1), slit=False, glow=0.2)
        b.cone((s * 0.075, 0.520, 0.030), (s * 0.120, 0.620, 0.000), 0.032, dark, top, 6, deep=0.5)
        b.cone((s * 0.020, 0.492, 0.118), (s * 0.110, 0.545, 0.075), 0.016, dark, top, 5, deep=0.5)
        # Wings: two bones and rows of feathers.
        side = "l" if s > 0 else "r"
        joints = [(s * 0.115, 0.335, 0.0), (s * 0.30, 0.360, 0.03), (s * 0.44, 0.350, 0.0)]
        for i, at in enumerate(joints):
            b.joint("wing_%s_%d" % (side, i), "body" if i == 0 else "wing_%s_%d" % (side, i - 1), at)
        bones = ["wing_%s_%d" % (side, i) for i in range(3)]
        arm = lambda p, bones=bones: b.chain(bones, p, 0.3)
        points, faces = tube([np.array(joints[0]) * (1 - k) + np.array(joints[2]) * k + [0, 0.02 * np.sin(k * np.pi), 0.02 * np.sin(k * np.pi)] for k in np.linspace(0, 1, 9)], np.linspace(0.036, 0.014, 9), sides=8)
        b.body.add(points, faces, brown, arm(points))
        for rank, (long, tint, up) in enumerate([(0.27, dark, 0.0), (0.17, brown, 0.010), (0.10, pale, 0.018)]):
            for k in np.linspace(0.02, 1.0, 13):
                root = np.array(joints[0]) * (1 - k) + np.array(joints[2]) * k + [0, up, 0.005]
                fan = smooth(0.45, 1.0, k) * 1.15
                way = np.array([s * np.sin(fan), -0.05, -np.cos(fan)])
                size = long * (0.85 + 0.25 * np.sin(k * 2.4))
                points, faces = tube(np.linspace(root, root + way * size, 5), np.array([0.013, 0.020, 0.022, 0.018, 0.004]), 0.0035, 6, (0, 1, 0))
                b.body.add(points, faces, tint if (int(k * 12) + rank) % 3 else pale, arm(root + (points - root) * [0.4, 1, 0.4]))
        # Feet.
        b.joint("leg_f%s_0" % side, "body", (s * 0.052, 0.10, 0.01))
        foot = b.one("leg_f%s_0" % side)
        points, faces = tube([(s * 0.052, 0.11, 0.0), (s * 0.055, 0.02, 0.012)], [0.030, 0.014], sides=8)
        b.body.add(points, faces, cream, foot(points))
        for q in (-0.5, 0.0, 0.5):
            b.cone((s * 0.055, 0.016, 0.012), (s * 0.055 + np.sin(q) * 0.055, 0.004, 0.012 + np.cos(q) * 0.060), 0.010, "c99a3c", foot, 5)
    b.cone((0, 0.425, 0.128), (0, 0.392, 0.150), 0.016, "d9a43c", top, 6, (0, 0.428, 0.160), 0.3)
    for k in np.linspace(-0.45, 0.45, 7):
        way = np.array([np.sin(k), -0.55, -np.cos(k)])
        points, faces = tube(np.linspace((np.sin(k) * 0.03, 0.14, -0.09), np.array([0, 0.14, -0.09]) + way * 0.17, 5), np.array([0.014, 0.020, 0.022, 0.020, 0.006]), 0.004, 6, (0, 1, 0))
        b.body.add(points, faces, brown if int(k * 10) % 2 else dark, b.on("tail_0", len(points)))
    return b


def golem():
    """A baby golem: a few mossy stones that decided to be somebody."""
    b = Beast()
    stone, dark, light, moss, glow = "858a94", "5d626e", "a3a8b0", "5f8a42", "7fe8ff"
    rng = np.random.default_rng(8)

    def rock(at, size, tint, bone, seed=0):
        points, faces = ball((0, 0, 0), (1, 1, 1), 7, 9)
        r = np.random.default_rng(seed + 11)
        points = points * r.uniform(0.86, 1.10, (len(points), 1))
        points = np.sign(points) * np.abs(points) ** 0.72 * 0.92  # squarer than a ball
        points = points * size + at
        flat = points[faces].reshape(-1, 3)  # its own corners for every face: hard edges
        jitter = flat + np.repeat(np.arange(len(faces)), 3)[:, None] * 2e-5
        b.body.add(jitter, np.arange(len(flat)).reshape(-1, 3), tint, b.on(bone, len(flat)), 0.0)

    b.joint("body", None, (0, 0.36, 0))
    b.joint("head", "body", (0, 0.58, 0.02))
    b.joint("eyes", "head", (0, 0.745, 0.215))
    rock((0, 0.42, 0), (0.24, 0.20, 0.19), stone, "body", 1)
    rock((0, 0.27, 0.0), (0.18, 0.11, 0.15), dark, "body", 2)
    rock((0, 0.74, 0.03), (0.255, 0.195, 0.205), stone, "head", 3)
    rock((0.11, 0.905, -0.02), (0.11, 0.055, 0.11), moss, "head", 4)
    rock((-0.08, 0.915, 0.01), (0.10, 0.050, 0.10), moss, "head", 5)
    rock((0.15, 0.60, -0.10), (0.10, 0.05, 0.09), moss, "body", 6)
    head = b.one("head")
    for s, side in ((1, "l"), (-1, "r")):
        b.lump((s * 0.095, 0.745, 0.215), (0.046, 0.058, 0.026), "1d2026", b.one("eyes"))
        b.lump((s * 0.095, 0.745, 0.228), (0.030, 0.042, 0.022), glow, b.one("eyes"), 3.0)
        b.joint("arm_%s_0" % side, "body", (s * 0.27, 0.50, 0))
        b.joint("arm_%s_1" % side, "arm_%s_0" % side, (s * 0.33, 0.34, 0.01))
        rock((s * 0.30, 0.47, 0), (0.095, 0.095, 0.095), light, "arm_%s_0" % side, 7)
        rock((s * 0.34, 0.24, 0.03), (0.105, 0.125, 0.105), stone, "arm_%s_1" % side, 8)
        b.joint("leg_f%s_0" % side, "body", (s * 0.11, 0.23, 0))
        rock((s * 0.115, 0.10, 0.02), (0.095, 0.105, 0.115), dark, "leg_f%s_0" % side, 9)
    for path in ([(-0.10, 0.50), (-0.03, 0.45), (-0.06, 0.38), (0.03, 0.34)], [(0.13, 0.49), (0.08, 0.43)]):  # light through the cracks
        points, faces = tube([(x, y, 0.182 - abs(x) * 0.25) for x, y in path], 0.0085, sides=5)
        b.body.add(points, faces, glow, b.on("body", len(points)), 3.0)
    # A sprout on top.
    points, faces = tube(bent((0.02, 0.92, 0), (0.02, 1.0, 0), (0.05, 1.05, 0.01), 6), 0.008, sides=6)
    b.body.add(points, faces, moss, head(points))
    for s in (-1, 1):
        points, faces = tube(bent((0.05, 1.045, 0.01), (0.05 + s * 0.06, 1.10, 0.01), (0.05 + s * 0.12, 1.06, 0.02), 7), 0.030 * np.array([0.2, 0.7, 1, 1, 0.8, 0.5, 0.05]), 0.005, 6)
        b.body.add(points, faces, "86bb55", head(points))
    return b


PETS = {"dragon": dragon, "fox": fox, "wolf": wolf, "owl": owl, "golem": golem}

if __name__ == "__main__":
    FOLDER.mkdir(parents=True, exist_ok=True)
    for which in sys.argv[1:] or PETS:
        PETS[which]().write(which, FOLDER)
