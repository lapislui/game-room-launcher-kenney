"""Builds the drawn-style characters that go on the hero's skeleton: you, Synvy
and the heroes' costumes. All shapes and faces are made here in code; only the
hands and shoes come from hero.glb (MakeHuman, CC0).

    python3 tools/hero/outfits.py [name ...]     needs numpy and pillow

Writes assets/models/hero/<name>.glb. They hold no animations: HeroLook puts
their meshes on hero.glb's skeleton, by bone name, and uses its animations.
Units are metres, y up, facing +z, like hero.glb.
"""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
FOLDER = ROOT / "assets/models/hero"
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
SKIN = "ecc09a"
GOLD = "c0913a"
LEATHER = "6b3d22"


# ------------------------------------------------------------- the base body

class Base:
    """hero.glb: its bones, and the vertices to borrow weights and hands from."""

    def __init__(self):
        data = (FOLDER / "hero.glb").read_bytes()
        size = struct.unpack("<I", data[12:16])[0]
        self.doc = json.loads(data[20:20 + size])
        self.bin = data[28 + size:]
        skin = self.doc["skins"][0]
        nodes = self.doc["nodes"]
        self.names = [nodes[n]["name"] for n in skin["joints"]]
        self.inverse = self.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
        self.bind = np.linalg.inv(self.inverse)
        self.at = {n: self.bind[i][:3, 3] for i, n in enumerate(self.names)}
        self.index = {n: i for i, n in enumerate(self.names)}
        self.parent = {}
        for i, n in enumerate(skin["joints"]):
            for child in nodes[n].get("children", []):
                if child in skin["joints"]:
                    self.parent[skin["joints"].index(child)] = i
        self.parts = {}
        for prim in self.doc["meshes"][0]["primitives"]:
            a = prim["attributes"]
            weights = np.zeros((self.doc["accessors"][a["POSITION"]]["count"], len(self.names)))
            joints = self.read(a["JOINTS_0"])
            shares = self.read(a["WEIGHTS_0"]).astype(float)
            for k in range(4):
                weights[np.arange(len(weights)), joints[:, k]] += shares[:, k]
            weights /= weights.sum(1, keepdims=True)
            self.parts[self.doc["materials"][prim["material"]]["name"]] = (
                self.read(a["POSITION"]).astype(float), self.read(prim["indices"]).reshape(-1, 3).astype(int), weights)
        self.cloud = np.concatenate([self.parts["skin"][0], self.parts["outfit"][0]])
        self.cloud_weights = np.concatenate([self.parts["skin"][2], self.parts["outfit"][2]])

    def read(self, i):
        a = self.doc["accessors"][i]
        view = self.doc["bufferViews"][a["bufferView"]]
        kind, wide = TYPES[a["componentType"]], WIDE[a["type"]]
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(self.bin, kind, wide * a["count"], start).reshape(-1, wide)

    def near(self, points, count=12):
        """Weights like the body's nearest to each point."""
        out = np.zeros((len(points), len(self.names)))
        for i in range(0, len(points), 256):
            d = ((points[i:i + 256, None] - self.cloud[None]) ** 2).sum(2)
            pick = np.argpartition(d, count, axis=1)[:, :count]
            share = 1.0 / (np.take_along_axis(d, pick, 1) + 2e-4)
            out[i:i + 256] = (self.cloud_weights[pick] * share[..., None]).sum(1) / share.sum(1)[:, None]
        return out


def colour(text):
    c = np.array([int(text[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def curve(stops, x):
    """A soft line through (x, value) stops."""
    xs = np.array([s[0] for s in stops], float)
    ys = np.array([s[1] for s in stops], float)
    x = np.clip(np.asarray(x, float), xs[0], xs[-1])
    slope = np.gradient(ys, xs)
    i = np.clip(np.searchsorted(xs, x, "right") - 1, 0, len(xs) - 2)
    h = xs[i + 1] - xs[i]
    t = (x - xs[i]) / h
    return ((2 * t**3 - 3 * t**2 + 1) * ys[i] + (t**3 - 2 * t**2 + t) * h * slope[i]
        + (-2 * t**3 + 3 * t**2) * ys[i + 1] + (t**3 - t**2) * h * slope[i + 1])


# ------------------------------------------------------------ what's drawn

class Shape:
    """One mesh. Every face has one colour from the palette, by its u; v is how much it shines."""

    palette = []  # shared by the character being made

    def __init__(self, name):
        self.name = name
        self.points, self.normals, self.uvs, self.weights, self.faces = [], [], [], [], []
        self.count = 0

    def add(self, points, faces, tint, weights, shine=0.0, uv=None):
        points = np.asarray(points, float).reshape(-1, 3)
        faces = np.asarray(faces, int).reshape(-1, 3)
        normals = np.zeros_like(points)
        a, b, c = points[faces[:, 0]], points[faces[:, 1]], points[faces[:, 2]]
        n = np.cross(b - a, c - a)
        # Points in the same place share a normal, so seams don't show.
        _, same = np.unique(points.round(5), axis=0, return_inverse=True)
        same = same.reshape(-1)
        total = np.zeros((same.max() + 1, 3))
        for k in range(3):
            np.add.at(total, same[faces[:, k]], n)
        normals = total[same]
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)
        shine = np.broadcast_to(np.asarray(shine, float), (len(points),))
        if uv is None:
            tints = [tint] if isinstance(tint, str) else list(tint[1:])
            slots = []
            for t in tints:
                if t not in self.palette:
                    self.palette.append(t)
                slots.append((self.palette.index(t) + 0.5) / 64)
            if len(slots) == 1:
                u = np.full(len(points), slots[0])
            else:  # (where, one, other): split between the two, not blended
                second = np.asarray(tint[0])[faces].any(1)
                keep = np.concatenate([np.unique(faces[~second]), np.unique(faces[second])])
                first = len(np.unique(faces[~second]))
                to = np.zeros((2, len(points)), int)
                to[0, keep[:first]] = np.arange(first)
                to[1, keep[first:]] = np.arange(first, len(keep))
                faces = np.concatenate([to[0][faces[~second]], to[1][faces[second]]])
                points, normals, weights, shine = points[keep], normals[keep], weights[keep], shine[keep]
                u = np.where(np.arange(len(keep)) < first, slots[0], slots[1])
            uv = np.stack([u, shine], 1)
        self.points.append(points)
        self.normals.append(normals)
        self.uvs.append(uv)
        self.weights.append(weights)
        self.faces.append(faces + self.count)
        self.count += len(points)


def grid(rows, cols, closed):
    """Faces for a rows x cols sheet of points, closed round the columns or not."""
    out = []
    for r in range(rows - 1):
        for c in range(cols if closed else cols - 1):
            a, b = r * cols + c, r * cols + (c + 1) % cols
            out += [(a, a + cols, b), (b, a + cols, b + cols)]
    return np.array(out)


def lofted(rings, start=True, end=True):
    """A closed tube through the rings, with rounded-off ends."""
    rings = np.asarray(rings, float)
    rows, cols = rings.shape[:2]
    points = rings.reshape(-1, 3)
    faces = grid(rows, cols, True)
    if start:
        points = np.vstack([points, rings[0].mean(0)])
        faces = np.vstack([faces, [(len(points) - 1, c, (c + 1) % cols) for c in range(cols)]])
    if end:
        points = np.vstack([points, rings[-1].mean(0)])
        k = (rows - 1) * cols
        faces = np.vstack([faces, [(len(points) - 1, k + (c + 1) % cols, k + c) for c in range(cols)]])
    # Facing out.
    a, b, c = points[faces[:, 0]], points[faces[:, 1]], points[faces[:, 2]]
    if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() < 0:
        faces = faces[:, ::-1]
    return points, faces


def frames(path, up=(0, 0, 1)):
    """Two directions across a path at each of its points, without twisting."""
    path = np.asarray(path, float)
    along = np.gradient(path, axis=0)
    along /= np.maximum(np.linalg.norm(along, axis=1, keepdims=True), 1e-9)
    side = np.cross(along[0], up)
    if np.linalg.norm(side) < 1e-3:
        side = np.cross(along[0], (1, 0, 0))
    sides, ups = [], []
    for t in along:
        side = side - t * side.dot(t)
        side = side / max(np.linalg.norm(side), 1e-9)
        sides.append(side)
        ups.append(np.cross(side, t))
    return np.array(sides), np.array(ups)


def tube(path, wide, deep=None, sides=12, up=(0, 0, 1)):
    path = np.asarray(path, float)
    wide = np.broadcast_to(np.asarray(wide, float), (len(path),))
    deep = wide if deep is None else np.broadcast_to(np.asarray(deep, float), (len(path),))
    s, u = frames(path, up)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    rings = path[:, None] + s[:, None] * (np.cos(a)[None, :, None] * wide[:, None, None]) \
        + u[:, None] * (np.sin(a)[None, :, None] * deep[:, None, None])
    return lofted(rings)


def bent(a, b, c, count=8):
    """A curve from a to c that leans to b."""
    t = np.linspace(0, 1, count)[:, None]
    a, b, c = (np.asarray(p, float) for p in (a, b, c))
    return (1 - t) ** 2 * a + 2 * t * (1 - t) * b + t**2 * c


def ball(at, size, rows=8, cols=14):
    v = np.linspace(0.06, np.pi - 0.06, rows)
    a = np.linspace(0, 2 * np.pi, cols, endpoint=False)
    ring = np.stack([np.sin(v)[:, None] * np.cos(a), np.repeat(np.cos(v)[:, None], cols, 1), np.sin(v)[:, None] * np.sin(a)], 2)
    points, faces = lofted(ring)
    return points * np.asarray(size) + np.asarray(at), faces


def block(at, size):
    s = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
    faces = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
    return s * np.asarray(size) / 2 + np.asarray(at), np.array(faces)


# --------------------------------------------------------------- characters

class Character:
    """Collects the parts, the extra bones for cloaks and long hair, the face."""

    def __init__(self, base, slim=0.0):
        self.base = base
        self.slim = slim  # 0 for the hero's build, 1 for Synvy's
        self.bones = list(base.names)
        self.rests = [m.copy() for m in base.bind]
        self.parents = dict(base.parent)
        self.body = Shape("Body")
        self.face = Shape("Face")
        self.shapes = [self.body, self.face]
        self.picture = None
        Shape.palette = []

    # -- weights

    def on(self, bone, count):
        w = np.zeros((count, len(self.bones)))
        w[:, self.bones.index(bone)] = 1
        return w

    def mix(self, count, **shares):
        w = np.zeros((count, len(self.bones)))
        for bone, share in shares.items():
            w[:, self.bones.index(bone)] += share
        return w / np.maximum(w.sum(1, keepdims=True), 1e-9)

    def like_body(self, points):
        w = self.base.near(np.asarray(points, float).reshape(-1, 3))
        return np.pad(w, ((0, 0), (0, len(self.bones) - w.shape[1])))

    def skirt(self, points, hold=0.97, top=1.0):
        """Hangs from the hips and goes along with the thighs."""
        p = np.asarray(points, float).reshape(-1, 3)
        down = smooth(top, top - 0.22, p[:, 1]) * hold
        left = smooth(-0.07, 0.07, p[:, 0])
        return self.mix(len(p), pelvis=1 - down, thigh_l=down * left, thigh_r=down * (1 - left))

    def limb(self, along, a, b, turn, soft=0.12):
        """From one bone to the next round a joint at `turn` (0 to 1 along)."""
        k = smooth(turn - soft, turn + soft, along)
        return self.mix(len(along), **{a: 1 - k, b: k})

    def bone(self, name, parent, at):
        rest = np.eye(4)
        rest[:3, 3] = at
        self.bones.append(name)
        self.rests.append(rest)
        self.parents[len(self.bones) - 1] = self.bones.index(parent)
        for shape in self.shapes:
            shape.weights = [np.pad(w, ((0, 0), (0, 1))) for w in shape.weights]

    # -- the body

    def limbs(self, sleeve, glove, trousers, cuff=0.16, puff=1.0, legs=1.0):
        """Arms to the wrists and legs to the ankles, as smooth tubes."""
        b = self.base.at
        thin = 1 - 0.24 * self.slim
        for side in "lr":
            sign = 1 if side == "l" else -1
            shoulder, elbow, wrist = b["upperarm_" + side], b["lowerarm_" + side], b["hand_" + side]
            inner = shoulder + np.array([-0.05 * sign, 0.0, 0])
            path = np.vstack([np.linspace(inner, elbow, 12)[:-1], np.linspace(elbow, wrist, 11)])
            path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
            t = np.linspace(0, 1, len(path))
            wide = curve([(0, 0.066), (0.12, 0.07), (0.3, 0.058), (0.52, 0.05), (0.72, 0.047), (1, 0.036)], t) * thin * puff
            points, faces = tube(path, wide, sides=16)
            along = np.append(np.repeat(t, 16), [0, 1])
            tint = (along > 1 - cuff, sleeve, glove)
            w = self.limb(along, "upperarm_" + side, "lowerarm_" + side, 0.52)
            top = smooth(0.2, 0.0, along)[:, None]
            w = w * (1 - top) + self.like_body(points) * top
            self.body.add(points, faces, tint, w)
            hip, knee, ankle = b["thigh_" + side], b["calf_" + side], b["foot_" + side]
            path = np.vstack([np.linspace(hip + [-0.012 * sign, 0.0, 0], knee, 12)[:-1], np.linspace(knee, ankle + [0, 0.03, 0], 11)])
            t = np.linspace(0, 1, len(path))
            wide = curve([(0, 0.098), (0.2, 0.09), (0.5, 0.062), (0.68, 0.06), (1, 0.043)], t) * (1 - 0.1 * self.slim) * legs
            points, faces = tube(path, wide, wide * 1.06, sides=16)
            along = np.append(np.repeat(t, 16), [0, 1])
            w = self.limb(along, "thigh_" + side, "calf_" + side, 0.5)
            top = (smooth(0.16, 0.0, along) * 0.5)[:, None]
            self.body.add(points, faces, trousers, w * (1 - top) + self.on("pelvis", len(points)) * top)

    def torso_ring(self, y, grow=0.0, sides=36):
        """The outline of the chest, waist or hips at a height."""
        s = self.slim
        wide = curve([(0.86, 0.150), (0.94, 0.158), (1.02, 0.146), (1.1, 0.138), (1.2, 0.150), (1.32, 0.172), (1.42, 0.165), (1.48, 0.105), (1.53, 0.06), (1.6, 0.052)], y)
        slim = curve([(0.86, 0.156), (0.94, 0.158), (1.02, 0.128), (1.1, 0.108), (1.2, 0.124), (1.32, 0.142), (1.42, 0.140), (1.48, 0.085), (1.53, 0.046), (1.6, 0.042)], y)
        deep = curve([(0.86, 0.110), (0.94, 0.112), (1.02, 0.100), (1.1, 0.098), (1.2, 0.108), (1.32, 0.116), (1.42, 0.092), (1.48, 0.068), (1.53, 0.056), (1.6, 0.050)], y)
        middle = curve([(0.86, 0.0), (1.02, 0.0), (1.2, 0.0), (1.42, 0.0), (1.53, 0.012), (1.6, 0.02)], y)
        w = wide * (1 - s) + slim * s + grow
        d = deep * (1 - 0.12 * s) + grow
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        ring = np.stack([np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.88 * w, np.full(sides, y), np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.88 * d + middle], 1)
        # Synvy's chest, under the bodice.
        ring[:, 2] += s * 0.036 * np.exp(-((y - 1.29) / 0.07) ** 2) * np.clip(np.cos(a), 0, 1) ** 1.5
        return ring

    def torso(self, tint, low=0.86, high=1.54, grow=0.0, rows=26):
        rings = np.array([self.torso_ring(y, grow) for y in np.linspace(low, high, rows)])
        points, faces = lofted(rings)
        self.body.add(points, faces, tint, self.like_body(points))

    def on_torso(self, x, y, grow=0.0, back=False):
        """The point of the front (or back) of the chest at x, y."""
        ring = self.torso_ring(y, grow, 180)
        ring = ring[ring[:, 2] < 0] if back else ring[ring[:, 2] >= 0]
        return ring[np.argmin(np.abs(ring[:, 0] - x))]

    def neck(self, tint=SKIN):
        path = np.linspace([0, 1.47, 0.008], [0, 1.64, 0.035], 7)
        points, faces = tube(path, 0.052 - 0.011 * self.slim, sides=16)
        k = smooth(1.53, 1.63, points[:, 1])
        self.body.add(points, faces, tint, self.mix(len(points), neck_01=1 - k, head=k))

    def hands(self, tint):
        """The real fingers, from the base model."""
        points, faces, weights = self.base.parts["skin"]
        hand = [i for i, n in enumerate(self.base.names) if n.split("_")[0] in ("hand", "index", "middle", "pinky", "ring", "thumb")]
        keep = weights[:, hand].sum(1) > 0.35
        faces = faces[keep[faces].all(1)]
        used = np.unique(faces)
        back = np.full(len(points), -1)
        back[used] = np.arange(len(used))
        points = points[used].copy()
        for side in "lr":
            wrist = self.base.at["hand_" + side]
            mine = (points[:, 0] > 0) == (side == "l")
            points[mine] = wrist + (points[mine] - wrist) * (1 - 0.14 * self.slim)
        self.body.add(points, back[faces], tint, np.pad(weights[used], ((0, 0), (0, len(self.bones) - weights.shape[1]))))

    def shoes(self, tint, shaft=0.4, trim=None):
        points, faces, weights = self.base.parts["shoes"]
        self.body.add(points, faces, tint, np.pad(weights, ((0, 0), (0, len(self.bones) - weights.shape[1]))), 0.15)
        for side in "lr":
            knee, ankle = self.base.at["calf_" + side], self.base.at["foot_" + side]
            t = np.linspace(0, 1, 9)
            top = ankle + (knee - ankle) * (shaft / (knee[1] - ankle[1]) - 0.0)
            path = np.linspace(ankle + [0, 0.02, 0], top, 9)
            wide = 0.058 + 0.016 * t
            points, faces = tube(path, wide, wide * 1.08, sides=16)
            self.body.add(points, faces, tint, self.on("calf_" + side, len(points)), 0.15)
            if trim:
                self.ring_round("calf_" + side, top, knee - ankle, 0.077, trim)

    def ring_round(self, bone, at, along, radius, tint=GOLD, thick=0.008, shine=0.6, deep=None):
        """A band round a limb."""
        along = np.asarray(along, float) / np.linalg.norm(along)
        side = np.cross(along, (0, 0, 1))
        side /= np.linalg.norm(side)
        up = np.cross(side, along)
        a = np.linspace(0, 2 * np.pi, 25)
        path = np.asarray(at) + np.outer(np.cos(a), side) * radius + np.outer(np.sin(a), up) * (deep or radius)
        points, faces = tube(path, thick, sides=6, up=along)
        self.body.add(points, faces, tint, self.on(bone, len(points)), shine)

    def cuffs(self, tint=GOLD, along=0.62, radius=0.052):
        for side in "lr":
            elbow, wrist = self.base.at["lowerarm_" + side], self.base.at["hand_" + side]
            self.ring_round("lowerarm_" + side, elbow + (wrist - elbow) * along, wrist - elbow, radius * (1 - 0.24 * self.slim), tint, 0.007)

    def trim(self, path, tint=GOLD, wide=0.007, weights=None, shine=0.6, shape=None):
        """A raised line of gold (or anything) along a path."""
        path = np.asarray(path, float)
        points, faces = tube(path, wide, wide * 0.7, sides=6)
        (shape or self.body).add(points, faces, tint, weights(points) if weights else self.like_body(points), shine)

    def belt(self, y=1.03, tint=LEATHER, buckle=GOLD):
        rings = np.array([self.torso_ring(y + h, g) for h, g in [(-0.024, 0.016), (-0.022, 0.024), (0.022, 0.024), (0.024, 0.016)]])
        points, faces = lofted(rings, False, False)
        self.body.add(points, faces, tint, self.mix(len(points), pelvis=0.7, spine_01=0.3), 0.15)
        front = self.on_torso(0, y, 0.026)
        w, h, d = 0.032, 0.027, front[2]
        path = [(-w, y - h, d), (w, y - h, d), (w, y + h, d), (-w, y + h, d), (-w, y - h, d)]
        fine = np.vstack([np.linspace(path[i], path[i + 1], 5)[:-1] for i in range(4)] + [[path[4]]])
        points, faces = tube(fine, 0.0055, sides=6)
        self.body.add(points, faces, buckle, self.mix(len(points), pelvis=0.7, spine_01=0.3), 0.7)
        points, faces = block((0.012, y, d + 0.002), (0.04, 0.006, 0.006))
        self.body.add(points, faces, buckle, self.mix(len(points), pelvis=0.7, spine_01=0.3), 0.7)

    def coat(self, tint, trim, bottom=0.6, flare=0.07, gap=0.16, top=1.02):
        """The skirts of a coat, open at the front, edged all the way."""
        turn = np.linspace(gap, 2 * np.pi - gap, 41)
        down = np.linspace(0, 1, 11)
        sheet = np.zeros((len(down), len(turn), 3))
        for i, t in enumerate(down):
            y = top + (bottom - top) * t
            ring = self.torso_ring(max(y, 0.9), 0.012 + flare * t**0.9, 361)
            a = np.linspace(0, 2 * np.pi, 361)
            sheet[i, :, 0] = np.interp(turn, a[:-1], ring[:-1, 0]) + np.sin(turn * 9) * 0.004 * t
            sheet[i, :, 2] = np.interp(turn, a[:-1], ring[:-1, 2])
            # Points at the front corners, like the picture's.
            sheet[i, :, 1] = y + 0.05 * t * smooth(0.0, 0.9, np.minimum(turn, 2 * np.pi - turn) - gap) * (bottom > 0.4)
        self.cloth(sheet, tint, tint, self.skirt)
        for edge in (sheet[:, 0], sheet[-1], sheet[:, -1]):
            self.trim(edge, trim, 0.0065, self.skirt)
        return sheet

    def cloth(self, sheet, outside, lining, weights, thick=0.006, shape=None):
        """A sheet with two sides. Its rows go down, its columns round."""
        rows, cols = sheet.shape[:2]
        points = sheet.reshape(-1, 3)
        across = np.gradient(sheet, axis=1)
        along = np.gradient(sheet, axis=0)
        normal = np.cross(along, across)
        normal /= np.maximum(np.linalg.norm(normal, axis=2, keepdims=True), 1e-9)
        out = sheet - np.array([0, 0, 0.0])
        out = out * [1, 0, 1]
        if (normal * out).sum() < 0:
            normal = -normal
        inner = (sheet - normal * thick).reshape(-1, 3)
        faces = grid(rows, cols, False)
        a, b, c = points[faces[:, 0]], points[faces[:, 1]], points[faces[:, 2]]
        n = np.cross(b - a, c - a)
        if (n * normal.reshape(-1, 3)[faces[:, 0]]).sum() < 0:
            faces = faces[:, ::-1]
        w = weights(points)
        shape = shape or self.body
        shape.add(points, faces, outside, w)
        shape.add(inner, faces[:, ::-1], lining, w)

    def capelet(self, tint, lining, trim, bottom=1.12, opening=((0, 0.5), (0.5, 0.05), (0.62, 0.05), (1, 0.62)), wide=1.0):
        """The short cape over the shoulders, with its gold edge. `opening` is the gap at the front on the way down."""
        down = np.linspace(0, 1, 18)
        sheet = np.zeros((len(down), 57, 3))
        slim = (1 - 0.13 * self.slim) * wide
        for i, t in enumerate(down):
            gap = float(curve(opening, t))
            turn = np.linspace(gap, 2 * np.pi - gap, 57)
            front = np.clip(np.cos(turn), 0, 1)
            across = curve([(0, 0.080), (0.2, 0.165), (0.4, 0.248), (0.6, 0.298), (0.8, 0.325), (1, 0.345)], t) * slim
            deep = curve([(0, 0.080), (0.2, 0.120), (0.4, 0.148), (0.6, 0.168), (0.8, 0.185), (1, 0.200)], t)
            y = curve([(0, 1.530), (0.2, 1.515), (0.4, 1.478), (0.6, 1.385), (0.8, 1.255), (1, bottom)], t)
            fold = np.sin(turn * 9 + 0.6) * 0.007 * smooth(0.35, 1, t)
            sheet[i, :, 0] = np.sin(turn) * (across + fold)
            sheet[i, :, 1] = y - 0.055 * front * smooth(0.0, 0.4, t) + 0.035 * front * smooth(0.6, 1, t)
            sheet[i, :, 2] = np.cos(turn) * (deep + fold) + 0.012 + self.slim * 0.025 * front * smooth(0.3, 0.7, t)
        self.cloth(sheet, tint, lining, self.draped)
        for edge in (sheet[:, 0], sheet[-1], sheet[:, -1]):
            self.trim(edge, trim, 0.0085, self.draped)
        return sheet

    # -- costumes

    def panel(self, low, high, half, grow, tint, back=False, shine=0.1, rows=9, cols=17, tilt=0.0, tail=None):
        """A plate over the chest or back: `half` is how far round it goes (radians), a number or stops by height."""
        out = np.zeros((rows, cols, 3))
        for i, k in enumerate(np.linspace(0, 1, rows)):
            reach = half if np.isscalar(half) else float(curve(half, k))
            for j, u in enumerate(np.linspace(-1, 1, cols)):
                y = high + (low - high) * k + tilt * abs(u)
                a = (np.pi if back else 0) + u * reach
                ring = self.torso_ring(y, grow, 180)
                at = (a / (2 * np.pi) * 180) % 180
                n = int(at)
                out[i, j] = ring[n] * (1 - at + n) + ring[(n + 1) % 180] * (at - n)
        self.cloth(out, tint, tint, self.like_body, 0.012)
        return out

    def shell(self, a, b, start, end, stops, tint, shine=0.2):
        """An armour sleeve along a limb, from joint a to joint b on both sides."""
        for side in "lr":
            one, two = self.base.at[a + "_" + side], self.base.at[b + "_" + side]
            t = np.linspace(0, 1, 9)
            path = one + np.outer(start + (end - start) * t, two - one)
            wide = curve(stops, t)
            points, faces = tube(path, wide, sides=16)
            self.body.add(points, faces, tint, self.on(a + "_" + side, len(points)), shine)

    def pads(self, tint, size=(0.095, 0.062, 0.095), shine=0.2, drop=0.0):
        """Rounded plates on the shoulders."""
        for side, sign in (("l", 1), ("r", -1)):
            at = self.base.at["upperarm_" + side] + [0.012 * sign, 0.028 - drop, 0]
            points, faces = ball(at, size)
            self.body.add(points, faces, tint, self.mix(len(points), **{"upperarm_" + side: 0.6, "clavicle_" + side: 0.4}), shine)

    def emblem(self, shape, at, tint, wide=0.007, shine=3.0):
        """Lines on the chest: points (x, y) from the middle of it."""
        path = [self.on_torso(at[0] + x, at[1] + y, 0.022) for x, y in shape]
        fine = np.vstack([np.linspace(path[i], path[i + 1], 6)[:-1] for i in range(len(path) - 1)] + [[path[-1]]])
        self.trim(fine, tint, wide, shine=shine)

    def on_head(self, turn, low, high, grow, tint, half=0.3, shine=0.2):
        """A plate over part of the head."""
        sheet = np.array([[self.scalp_point(turn + u * half, t, grow) for u in np.linspace(-1, 1, 15)] for t in np.linspace(high, low, 11)])
        self.cloth(sheet, tint, tint, lambda p: self.on("head", len(np.reshape(p, (-1, 3)))), 0.008)

    def head_line(self, spots, tint, wide=0.004, grow=0.004, shine=0.2):
        """A line over the head through (turn, height) spots."""
        fine = [np.array(spots[i]) * (1 - k) + np.array(spots[i + 1]) * k for i in range(len(spots) - 1) for k in np.linspace(0, 1, 8)]
        self.trim([self.scalp_point(a, t, grow) for a, t in fine], tint, wide, lambda p: self.on("head", len(p)), shine)

    def draped(self, points):
        """Rests on the shoulders: lifts a little with the arms."""
        p = np.asarray(points, float).reshape(-1, 3)
        out = smooth(0.18, 0.36, np.abs(p[:, 0])) * 0.36
        left = p[:, 0] > 0
        return self.mix(len(p), spine_03=1 - out, upperarm_l=out * left, upperarm_r=out * ~left)

    def collar(self, tint, lining, trim, high=0.1, opening=0.5, spread=0.05):
        """Stands up round the neck and folds open at the front."""
        turn = np.linspace(opening, 2 * np.pi - opening, 33)
        down = np.linspace(0, 1, 6)
        sheet = np.zeros((len(down), len(turn), 3))
        for i, t in enumerate(down):
            up = 1 - t
            front = np.clip(np.cos(turn), 0, 1)
            sheet[i, :, 0] = np.sin(turn) * (0.078 + spread * up) * (1 - 0.1 * self.slim)
            sheet[i, :, 1] = 1.475 + high * up * (0.75 + 0.25 * np.clip(-np.cos(turn) + 0.4, 0, 1)) - 0.035 * front
            sheet[i, :, 2] = np.cos(turn) * (0.078 + spread * 0.75 * up) + 0.012
        w = lambda p: self.mix(len(np.asarray(p).reshape(-1, 3)), spine_03=0.75, neck_01=0.25)
        self.cloth(sheet, tint, lining, w, 0.007)
        for edge in (sheet[:, 0], sheet[0], sheet[:, -1]):
            self.trim(edge, trim, 0.0065, w)

    def cloak(self, tint, lining, trim, bottom=0.2, spread=1.0):
        """The long cloak, on its own bones so it can swing."""
        shape = Shape("Cloak")
        self.shapes.append(shape)
        half = 1.75
        where = np.array([-0.84, -0.42, 0.0, 0.42, 0.84])
        steps = np.array([0.1, 0.32, 0.54, 0.76, 1.0])

        def at(u, v):
            a = np.pi + u * half
            wide = curve([(0, 0.13), (0.12, 0.2), (0.4, 0.265), (1, 0.36)], v) * (1 - 0.1 * self.slim) * spread
            deep = curve([(0, 0.09), (0.12, 0.125), (0.4, 0.19), (1, 0.3)], v) * spread
            fold = np.sin(u * 13) * 0.016 * smooth(0.1, 0.8, v)
            return np.stack([np.sin(a) * (wide + fold), 1.45 + (bottom - 1.45) * v + 0 * u, np.cos(a) * (deep + fold) - 0.01], -1)

        for i, u in enumerate(where):
            up = "spine_03"
            for k, v in enumerate(steps):
                name = "cloak_%d_%d" % (i, k)
                self.bone(name, up, at(u, v))
                up = name
        first = self.bones.index("cloak_0_0")

        def weights(points):
            p = np.asarray(points, float).reshape(-1, 3)
            v = np.clip((1.45 - p[:, 1]) / (1.45 - bottom), 0, 1)
            a = np.arctan2(p[:, 0], p[:, 2] + 0.01)
            u = np.clip((np.where(a < 0, a + 2 * np.pi, a) - np.pi) / half, -1, 1)
            w = np.zeros((len(p), len(self.bones)))
            hold = smooth(0.2, 0.04, v)
            w[:, self.bones.index("spine_03")] = hold
            f = np.clip((u - where[0]) / (where[1] - where[0]), 0, 4)
            g = np.clip(np.interp(v, steps, np.arange(5)) - 0.5, 0, 3)  # a bone moves what's below it
            for i0 in (0, 1):
                for k0 in (0, 1):
                    i, k = np.minimum(np.floor(f).astype(int) + i0, 4), np.minimum(np.floor(g).astype(int) + k0, 3)
                    share = np.abs(1 - i0 - (f - np.floor(f))) * np.abs(1 - k0 - (g - np.floor(g))) * (1 - hold)
                    np.add.at(w, (np.arange(len(p)), first + i * 5 + k), share)
            return w / w.sum(1, keepdims=True)

        us, vs = np.linspace(-1, 1, 45), np.linspace(0, 1, 18)
        sheet = np.array([at(us, np.full(len(us), v)) for v in vs])
        self.cloth(sheet, tint, lining, weights, 0.008, shape)
        for edge in (sheet[:, 0], sheet[-1], sheet[:, -1]):
            self.trim(edge, trim, 0.0075, weights, shape=shape)

    # -- the head

    CHIN, CROWN, MIDDLE = 1.578, 1.832, 0.03

    def head_ring(self, t, sides=48, grow=0.0):
        """The head at t (0 the chin, 1 the crown), round from the front."""
        s = self.slim
        wide = curve([(0, 0.016), (0.05, 0.043), (0.14, 0.065), (0.27, 0.079), (0.42, 0.085), (0.56, 0.088), (0.7, 0.086), (0.83, 0.073), (0.93, 0.048), (1, 0.006)], t) * (1 - 0.03 * s)
        front = curve([(0, 0.080), (0.05, 0.088), (0.14, 0.093), (0.27, 0.097), (0.42, 0.099), (0.56, 0.101), (0.7, 0.097), (0.83, 0.080), (0.93, 0.053), (1, 0.006)], t)
        back = curve([(0, -0.055), (0.05, -0.040), (0.14, -0.005), (0.27, 0.045), (0.42, 0.083), (0.56, 0.100), (0.7, 0.101), (0.83, 0.086), (0.93, 0.057), (1, 0.006)], t)
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        z = np.cos(a)
        x = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.92 * (wide + grow)
        z = np.where(z > 0, np.abs(z) ** 0.85 * (front + grow), -np.abs(z) * (back + grow)) + self.MIDDLE
        ring = np.stack([x, np.full(sides, self.CHIN + (self.CROWN - self.CHIN) * t + grow * (2 * t - 1)), z], 1)
        nose = 0.013 * np.exp(-(((t - 0.335) / 0.045) ** 2)) + 0.005 * np.exp(-(((t - 0.42) / 0.06) ** 2))
        ring[:, 2] += nose * np.exp(-((ring[:, 0] / 0.010) ** 2)) * (np.cos(a) > 0)
        return ring

    def head(self, eyes, brow, brow_tilt, lash, mouth, skin=SKIN, mask=None):
        rings = np.array([self.head_ring(t, 72) for t in np.linspace(0, 1, 44)])
        points, faces = lofted(rings)
        uv = np.stack([(points[:, 0] + 0.11) / 0.22 * 0.5, (self.CROWN + 0.01 - points[:, 1]) / 0.274], 1)
        self.face.add(points, faces, "ffffff", self.on("head", len(points)), 0.0, uv)
        for side in (-1, 1):
            points, faces = ball((side * 0.087, 1.682, 0.022), (0.012, 0.026, 0.017))
            self.body.add(points, faces, skin if mask is None else mask, self.on("head", len(points)))
        self.picture = face_picture(eyes, brow, brow_tilt, lash, mouth, skin, mask)

    def lock(self, root, bend, tip, wide, tint, weights=None, flat=0.45, count=9, blunt=0.0, shape=None):
        """A tapering lock of hair."""
        path = bent(root, bend, tip, count)
        t = np.linspace(0, 1, count)
        size = wide * np.maximum(curve([(0, 0.75), (0.25, 1.0), (0.6, 0.8), (1, 0.03 + blunt)], t), 0.02)
        out = np.asarray(root) - [0, 1.70, self.MIDDLE]
        points, faces = tube(path, size, size * flat, 8, up=out / max(np.linalg.norm(out), 1e-6))
        # A lighter band part way down, like a drawn highlight.
        along = np.append(np.repeat(t, 8), [0, 1])
        shine = 0.35 * np.exp(-(((along - 0.38) / 0.1) ** 2))
        (shape or self.body).add(points, faces, tint, self.on("head", len(points)) if weights is None else weights(points), shine)

    def scalp(self, tint, low=0.42, grow=0.010):
        """Hair close to the head, everywhere but the face."""
        rows, sides = 26, 48
        rings = []
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        line = curve([(0, 0.80), (0.75, 0.77), (1.15, 0.6), (1.45, 0.44), (np.pi, low - 0.2)], np.minimum(a, 2 * np.pi - a))
        fine = np.array([self.head_ring(t, sides, grow) for t in np.linspace(0, 1, 101)])
        for k in np.linspace(0, 1, rows):
            t = (line + (1 - line) * k) * 100
            i = np.clip(t.astype(int), 0, 99)
            f = (t - i)[:, None]
            rings.append(fine[i, np.arange(sides)] * (1 - f) + fine[i + 1, np.arange(sides)] * f)
        points, faces = lofted(np.array(rings), False, True)
        self.body.add(points, faces, tint, self.on("head", len(points)), 0.05)

    def scalp_point(self, turn, t, grow=0.004):
        """On the head, `turn` round from the front and t up from the chin."""
        ring = self.head_ring(float(np.clip(t, 0, 1)), 72, grow)
        k = (turn / (2 * np.pi) * 72) % 72
        i = int(k)
        return ring[i] * (1 - k + i) + ring[(i + 1) % 72] * (k - i)

    def combed(self, turn, high, low, flick, wide, tint, swirl=0.0, grow=0.016, lift=0.0, flat=0.34, away=1.0, shape=None, weights=None):
        """A broad lock that lies along the head from `high` down to `low`, then flicks out to a point."""
        steps = 9
        path = [self.scalp_point(turn + swirl * k / steps, high + (low - high) * k / steps, grow * (0.5 + 0.5 * min(1, k / 3))) for k in range(steps)]
        way = path[-1] - path[-3]
        way /= np.linalg.norm(way)
        out = (path[-1] - [0, 1.70, self.MIDDLE]) * [1, 0.2, 1]
        out /= np.linalg.norm(out)
        for k in (1, 2, 3):
            path.append(path[steps - 1] + (way * 0.75 + out * (0.10 + 0.20 * k) * away + np.array([0, lift * k, 0])) * flick * k / 3)
        path = np.array(path)
        count = len(path)
        t = np.linspace(0, 1, count)
        size = wide * np.maximum(curve([(0, 0.35), (0.25, 0.85), (0.5, 1.0), (0.7, 0.98), (0.86, 0.60), (1, 0.02)], t), 0.015)
        points, faces = tube(path, size, size * flat, 8, up=out)
        along = np.append(np.repeat(t, 8), [0, 1])
        shine = 0.3 * np.exp(-(((along - 0.42) / 0.07) ** 2))
        (shape or self.body).add(points, faces, tint, self.on("head", len(points)) if weights is None else weights(points), shine)

    def messy_hair(self, tint, shade, seed=4):
        """A thick mop, layered from the crown, with points flicking out all round."""
        rng = np.random.default_rng(seed)
        self.scalp(tint, grow=0.022)
        # high, low, how many, flick, width, thickness off the head, lift, how far round from the front it starts
        for high, low, count, flick, wide, grow, lift, start in [
                (0.80, 0.22, 13, 0.060, 0.032, 0.018, -0.12, 1.32), (0.92, 0.40, 13, 0.064, 0.036, 0.028, -0.06, 1.18),
                (0.98, 0.58, 12, 0.066, 0.038, 0.036, 0.00, 1.00), (0.995, 0.75, 10, 0.066, 0.037, 0.042, 0.06, 0.80), (0.998, 0.90, 7, 0.056, 0.032, 0.044, 0.16, 0.3)]:
            for k in range(count):
                turn = start + (2 * np.pi - 2 * start) * (k + 0.5 + rng.uniform(-0.25, 0.25)) / count
                self.combed(turn, high, low + rng.uniform(-0.04, 0.04), flick * rng.uniform(0.75, 1.3), wide * rng.uniform(0.9, 1.15), tint if k % 4 else shade,
                    rng.uniform(-0.45, 0.45), grow, lift, 0.42)
        # The fringe falls over the brows and between the eyes.
        for turn, low, swirl, wide in [(-0.98, 0.42, -0.16, 0.022), (-0.74, 0.50, -0.05, 0.023), (-0.50, 0.545, 0.10, 0.023), (-0.27, 0.50, 0.14, 0.022), (-0.05, 0.55, 0.13, 0.021),
                (0.17, 0.515, -0.12, 0.021), (0.40, 0.57, 0.12, 0.022), (0.62, 0.53, 0.10, 0.022), (0.84, 0.47, 0.12, 0.023), (1.05, 0.40, 0.10, 0.022)]:
            self.combed(turn, 0.97, low + 0.05, 0.040, wide * 1.12, tint, swirl, 0.030, -0.10, away=0.45)
        for side in (-1, 1):  # in front of the ears
            self.combed(side * 1.22, 0.86, 0.33, 0.045, 0.019, tint, 0.02 * side, 0.016, -0.2)

    def long_hair(self, tint, shade):
        """Straight and heavy, to the hips, with a soft fringe. The back swings."""
        self.scalp(tint, 0.3, 0.014)
        spots = np.array([-0.8, -0.4, 0.0, 0.4, 0.8])
        steps = [1.60, 1.44, 1.27, 1.10, 0.93]

        def behind(u, y):
            fall = curve([(0.80, 1.0), (1.0, 0.9), (1.2, 0.68), (1.38, 0.38), (1.5, 0.13), (1.6, 0.0), (1.7, 0.0)], y)
            wide = 0.112 + 0.10 * fall
            return np.array([np.sin(u * 1.3) * wide, y, self.MIDDLE - np.cos(u * 1.3) * 0.112 - 0.012 - fall * (0.10 + 0.09 * np.cos(u * 1.1))])

        for i, u in enumerate(spots):
            up = "head"
            for k, y in enumerate(steps):
                self.bone("hair_%d_%d" % (i, k), up, behind(u, y))
                up = "hair_%d_%d" % (i, k)
        first = self.bones.index("hair_0_0")

        def weights(points, u):
            p = np.asarray(points, float).reshape(-1, 3)
            w = np.zeros((len(p), len(self.bones)))
            hold = smooth(1.52, 1.62, p[:, 1])
            w[:, self.bones.index("head")] = hold
            f = float(np.clip((u / 0.8 + 1) * 2, 0, 4))
            g = np.clip(np.interp(-p[:, 1], -np.array(steps), np.arange(5)) - 0.5, 0, 3)
            for i0 in (0, 1):
                for k0 in (0, 1):
                    i, k = min(int(f) + i0, 4), np.minimum(np.floor(g).astype(int) + k0, 3)
                    share = abs(1 - i0 - (f - int(f))) * np.abs(1 - k0 - (g - np.floor(g))) * (1 - hold)
                    np.add.at(w, (np.arange(len(p)), first + i * 5 + k), share)
            return w / w.sum(1, keepdims=True)

        shape = Shape("Hair")
        self.shapes.append(shape)
        rng = np.random.default_rng(5)
        for layer, (count, low, wide, tuck) in enumerate([(11, 0.90, 0.036, 0.0), (10, 0.97, 0.034, -0.012)]):
            for k in range(count):
                u = -1.0 + 2.0 * k / (count - 1) if layer == 0 else -0.9 + 1.8 * k / (count - 1)
                bottom = low + rng.uniform(-0.05, 0.05) + abs(u) * 0.04
                turn = np.pi - u * 1.55
                path = [self.scalp_point(turn, t, g) for t, g in ((0.995, 0.010), (0.93, 0.013), (0.80, 0.017), (0.64, 0.018))] + [behind(u, y) for y in (1.62, 1.54, 1.44, 1.32, 1.18, 1.04, bottom)]
                path = np.array(path)
                path[4:, 2] += tuck * np.cos(u)
                fine = np.stack([curve(list(zip(range(len(path)), path[:, a])), np.linspace(0, len(path) - 1, 30)) for a in range(3)], 1)
                fine[1:-1] = (fine[:-2] + 2 * fine[1:-1] + fine[2:]) / 4
                t = np.linspace(0, 1, 30)
                fine[:, 0] += np.sin(t * 6 + k) * 0.007 * t
                size = wide * curve([(0, 0.3), (0.15, 0.8), (0.5, 1), (0.8, 0.8), (1, 0.03)], t)
                points, faces = tube(fine, size, size * 0.34, 8, up=(0, 0, -1))
                along = np.append(np.repeat(t, 8), [0, 1])
                shape.add(points, faces, shade if (k + layer) % 3 == 1 else tint, weights(points, u), 0.3 * np.exp(-(((along - 0.12) / 0.03) ** 2)))
        for turn, low, swirl, wide in [(-0.96, 0.46, -0.10, 0.021), (-0.72, 0.53, -0.05, 0.022), (-0.49, 0.585, -0.04, 0.021), (-0.27, 0.57, 0.02, 0.020), (-0.07, 0.59, 0.05, 0.019),
                (0.13, 0.565, 0.05, 0.020), (0.34, 0.595, 0.05, 0.020), (0.56, 0.57, 0.06, 0.021), (0.78, 0.52, 0.06, 0.022), (1.0, 0.45, 0.10, 0.021)]:
            self.combed(turn, 0.985, low + 0.05, 0.034, wide * 1.1, tint, swirl, 0.020, -0.16, away=0.0)
        for side in (-1, 1):  # long locks that frame the face and fall in front
            for x, z, low, wide in [(0.092, 0.072, 1.30, 0.019), (0.101, 0.045, 1.16, 0.024)]:
                path = np.array([self.scalp_point(side * (1.0 + 0.2 * (x > 0.095)), 0.95, 0.018), (side * x * 0.93, 1.765, z), (side * x, 1.70, z), (side * x * 0.98, 1.61, z + 0.006),
                    (side * (x + 0.012), 1.51, z + 0.05), (side * (x + 0.020), 1.40, z + 0.105), (side * (x + 0.004), low, z + 0.135)])
                fine = np.stack([curve(list(zip(range(7), path[:, a])), np.linspace(0, 6, 22)) for a in range(3)], 1)
                t = np.linspace(0, 1, 22)
                size = wide * curve([(0, 0.4), (0.25, 1), (0.75, 0.75), (1, 0.03)], t)
                points, faces = tube(fine, size, size * 0.4, 8, up=(side, 0, 0.3))
                k = smooth(1.5, 1.62, points[:, 1])
                self.body.add(points, faces, tint, self.mix(len(points), head=k, neck_01=(1 - k) * 0.35, spine_03=(1 - k) * 0.65), 0.05)

    def glasses(self):
        shape = Shape("Glasses")
        self.shapes.append(shape)
        w = lambda p: self.on("head", len(p))
        y, z = 1.694, self.MIDDLE + 0.118
        a = np.linspace(0, 2 * np.pi, 29)
        for side in (-1, 1):
            ring = np.stack([side * 0.039 + np.cos(a) * 0.031, y + np.sin(a) * 0.028, z - np.abs(side * 0.039 + np.cos(a) * 0.031) ** 2 * 3.2], 1)
            points, faces = tube(ring, 0.0026, sides=6)
            shape.add(points, faces, "1a1a20", w(points), 0.5)
            arm = np.linspace([side * 0.068, y + 0.004, z - 0.015], [side * 0.093, y + 0.006, 0.02], 6)
            points, faces = tube(arm, 0.0024, sides=6)
            shape.add(points, faces, "1a1a20", w(points), 0.4)
        points, faces = tube(bent((-0.011, y + 0.004, z), (0, y + 0.013, z + 0.003), (0.011, y + 0.004, z)), 0.0026, sides=6)
        shape.add(points, faces, "1a1a20", w(points), 0.5)

    def headphones(self):
        shape = Shape("Headphones")
        self.shapes.append(shape)
        a = np.linspace(-0.12, np.pi + 0.12, 25)
        band = np.stack([np.cos(a) * 0.128, 1.705 + np.sin(a) * 0.170, np.full(25, 0.022)], 1)
        points, faces = tube(band, 0.015, 0.007, 8, up=(0, 0, 1))
        shape.add(points, faces, "202026", self.on("head", len(points)), 0.25)
        for side in (-1, 1):
            for x, r, long, tint in [(0.108, 0.043, 0.022, "26262b"), (0.126, 0.046, 0.012, "b8432a"), (0.139, 0.040, 0.014, "26262b"), (0.148, 0.022, 0.006, "3e3e45")]:
                path = np.linspace([side * (x - long / 2), 1.682, 0.022], [side * (x + long / 2), 1.682, 0.022], 4)
                points, faces = tube(path, [r * 0.93, r, r, r * 0.93], sides=22, up=(0, 1, 0))
                shape.add(points, faces, tint, self.on("head", len(points)), 0.3)

    def sword(self):
        """In its scabbard at the left hip."""
        w = lambda p: self.skirt(p, 0.45, 1.05)
        top, low = np.array([0.185, 1.06, 0.075]), np.array([0.30, 0.42, -0.20])
        way = (low - top) / np.linalg.norm(low - top)
        points, faces = tube(np.linspace(top, low, 14), np.linspace(0.021, 0.013, 14), np.linspace(0.011, 0.008, 14), 10, up=(1, 0, 0))
        self.body.add(points, faces, "3a2418", w(points), 0.2)
        points, faces = tube(np.linspace(low - way * 0.05, low + way * 0.012, 4), 0.016, 0.011, 10, up=(1, 0, 0))
        self.body.add(points, faces, GOLD, w(points), 0.7)
        across = np.cross(way, (1, 0, 0))
        across /= np.linalg.norm(across)
        points, faces = tube(np.linspace(top - across * 0.075, top + across * 0.075, 7), [0.012, 0.009, 0.009, 0.013, 0.009, 0.009, 0.012], sides=8)
        self.body.add(points, faces, GOLD, w(points), 0.7)
        points, faces = tube(np.linspace(top, top - way * 0.14, 6), 0.0125, sides=10)
        self.body.add(points, faces, "2a2a30", w(points), 0.2)
        points, faces = ball(top - way * 0.15, (0.019, 0.019, 0.019))
        self.body.add(points, faces, GOLD, w(points), 0.7)

    def bigger_head(self, size):
        """Drawn proportions: the head and all that's on it, grown from the neck."""
        foot = np.array([0, 1.578, 0.02])
        head = self.bones.index("head")
        for shape in self.shapes:
            for i, p in enumerate(shape.points):
                w = shape.weights[i][:, head] if shape.name != "Hair" else smooth(1.45, 1.62, p[:, 1])
                p += (p - foot) * (size - 1) * smooth(0, 1, w)[:, None]

    # -- writing it out

    def write(self, name, folder=FOLDER):
        doc = {"asset": {"version": "2.0", "generator": "tools/hero/outfits.py"}, "scene": 0, "bufferViews": [], "accessors": [],
            "materials": [], "meshes": [], "nodes": [], "skins": [], "scenes": []}
        blob = bytearray()

        def view(data, target=None):
            while len(blob) % 4:
                blob.append(0)
            doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)} | ({"target": target} if target else {}))
            blob.extend(data)
            return len(doc["bufferViews"]) - 1

        def accessor(array, kind, wide, target=None, limits=False):
            array = np.ascontiguousarray(array)
            out = {"bufferView": view(array.tobytes(), target), "componentType": kind, "count": len(array), "type": wide}
            if limits:
                out |= {"min": array.min(0).tolist(), "max": array.max(0).tolist()}
            doc["accessors"].append(out)
            return len(doc["accessors"]) - 1

        for i, bone in enumerate(self.bones):
            up = self.parents.get(i)
            local = np.linalg.inv(self.rests[up]) @ self.rests[i] if up is not None else self.rests[i]
            children = [c for c, p in self.parents.items() if p == i]
            doc["nodes"].append({"name": bone, "matrix": local.T.reshape(-1).tolist()} | ({"children": children} if children else {}))
        inverse = np.array([np.linalg.inv(m).T.reshape(-1) for m in self.rests], np.float32)
        doc["skins"].append({"joints": list(range(len(self.bones))), "inverseBindMatrices": accessor(inverse, 5126, "MAT4")})
        paint = Image.new("RGB", (64, 4))
        for i, tint in enumerate(Shape.palette):
            paint.paste("#" + tint, (i, 0, i + 1, 4))
        doc["images"] = []
        for what, picture in (("paint", paint), ("face", self.picture)):
            buffer = io.BytesIO()
            picture.save(buffer, "PNG", optimize=True)
            doc["images"].append({"name": what, "mimeType": "image/png", "bufferView": view(buffer.getvalue())})
        doc["textures"] = [{"source": 0}, {"source": 1}]
        doc["materials"] = [{"name": n, "pbrMetallicRoughness": {"baseColorTexture": {"index": i}}} for i, n in enumerate(("paint", "face"))]
        total = 0
        for shape in self.shapes:
            weights = np.concatenate([np.pad(w, ((0, 0), (0, len(self.bones) - w.shape[1]))) for w in shape.weights])
            pick = np.argsort(-weights, 1)[:, :4]
            share = np.take_along_axis(weights, pick, 1)
            share /= share.sum(1, keepdims=True)
            faces = np.concatenate(shape.faces)
            total += len(faces)
            attributes = {
                "POSITION": accessor(np.concatenate(shape.points).astype(np.float32), 5126, "VEC3", 34962, True),
                "NORMAL": accessor(np.concatenate(shape.normals).astype(np.float32), 5126, "VEC3", 34962),
                "TEXCOORD_0": accessor(np.concatenate(shape.uvs).astype(np.float32), 5126, "VEC2", 34962),
                "JOINTS_0": accessor(pick.astype(np.uint16), 5123, "VEC4", 34962),
                "WEIGHTS_0": accessor(share.astype(np.float32), 5126, "VEC4", 34962)}
            doc["meshes"].append({"name": shape.name, "primitives": [{"attributes": attributes, "material": 1 if shape is self.face else 0,
                "indices": accessor(faces.reshape(-1).astype(np.uint32), 5125, "SCALAR", 34963)}]})
            doc["nodes"].append({"name": shape.name, "mesh": len(doc["meshes"]) - 1, "skin": 0})
        roots = [i for i in range(len(self.bones)) if i not in self.parents]
        doc["scenes"].append({"nodes": roots + list(range(len(self.bones), len(doc["nodes"])))})
        doc["buffers"] = [{"byteLength": len(blob)}]
        text = json.dumps(doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        blob.extend(b"\0" * (-len(blob) % 4))
        out = b"glTF" + struct.pack("<II", 2, 28 + len(text) + len(blob)) + struct.pack("<I", len(text)) + b"JSON" + text + struct.pack("<I", len(blob)) + b"BIN\0" + bytes(blob)
        (folder / (name + ".glb")).write_bytes(out)
        print("%s: %d triangles, %d bones, %.1f MB" % (name, total, len(self.bones), len(out) / 1e6))


def face_picture(eyes, brow, brow_tilt, lash, mouth, skin, mask):
    """The drawn face: eyes open on the left half, shut on the right."""
    size, big = 512, 4
    out = Image.new("RGB", (size * 2, size), "#" + (mask or skin))
    for shut in (False, True):
        art = Image.new("RGB", (size * big, size * big), "#" + skin)
        draw = ImageDraw.Draw(art)
        k = size * big / 0.22
        ky = size * big / 0.274
        spot = lambda x, y: ((x + 0.11) * k, (Character.CROWN + 0.01 - y) * ky)
        line = lambda path, tint, wide: (draw.line([spot(*p) for p in path], fill=tint, width=int(wide * k), joint="curve"),
            [draw.ellipse([spot(*p)[0] - wide * k / 2, spot(*p)[1] - wide * k / 2, spot(*p)[0] + wide * k / 2, spot(*p)[1] + wide * k / 2], fill=tint) for p in path])
        ink = "#2a1c18"
        shade = "#" + "".join("%02x" % int(int(skin[i:i + 2], 16) * f) for i, f in ((0, 0.90), (2, 0.76), (4, 0.70)))
        if mask:  # a cowl: only what's inside the opening is skin
            draw.rectangle([0, 0, size * big, size * big], fill="#" + mask)
            if not eyes.get("covered"):
                draw.polygon([spot(x, y) for x, y in [(-0.052, 1.655), (-0.03, 1.662), (0, 1.668), (0.03, 1.662), (0.052, 1.655), (0.05, 1.57), (-0.05, 1.57)]], fill="#" + skin)
        for side in (-1, 1):
            cx, cy, w, h = side * 0.040, 1.696, eyes["wide"], eyes["high"]
            lid = [(cx + side * u * w, cy + h * (0.55 - 0.62 * u * u + eyes["slant"] * u)) for u in np.linspace(-1, 1, 17)]
            low = [(cx + side * u * w * 0.86, cy - h * (0.5 - 0.42 * u * u - eyes["slant"] * 0.6 * u)) for u in np.linspace(1, -1, 13)]
            if eyes.get("none"):
                continue
            if shut and not eyes.get("blank"):
                curve_ = [(cx + side * u * w, cy - h * 0.22 + h * 0.3 * u * u) for u in np.linspace(-1, 1, 13)]
                line(curve_, "#" + lash, 0.0034)
            elif eyes.get("blank"):  # a mask's white lenses
                draw.polygon([spot(*p) for p in lid + low], fill="#" + eyes["blank"])
                line(lid + low + lid[:1], ink, 0.002)
            else:
                patch = Image.new("L", art.size, 0)
                ImageDraw.Draw(patch).polygon([spot(*p) for p in lid + low], fill=255)
                eye = Image.new("RGB", art.size, "#fbf8f4")
                pen = ImageDraw.Draw(eye)
                disc = lambda x, y, rx, ry, tint: pen.ellipse([*spot(x - rx, y + ry), *spot(x + rx, y - ry)], fill=tint)
                ix, r = cx - side * 0.0015, h * 0.5
                pen.rectangle([*spot(cx - 0.03, cy + h * 0.62), *spot(cx + 0.03, cy + h * 0.3)], fill="#cfc6cc")
                disc(ix, cy, r * 0.80, r * 1.08, ink)
                disc(ix, cy, r * 0.70, r * 0.98, "#" + eyes["dark"])
                disc(ix, cy - r * 0.30, r * 0.56, r * 0.60, "#" + eyes["light"])
                disc(ix, cy + r * 0.04, r * 0.30, r * 0.44, "#0c0a10")
                disc(ix - r * 0.26, cy + r * 0.44, r * 0.21, r * 0.24, "#ffffff")
                disc(ix + r * 0.28, cy - r * 0.44, r * 0.11, r * 0.13, "#ffffff")
                art.paste(eye, (0, 0), patch)
                draw = ImageDraw.Draw(art)
                line(lid, "#" + lash, 0.0036)
                line([lid[-1], (lid[-1][0] + side * 0.004, lid[-1][1] - 0.002 + eyes["flick"])], "#" + lash, 0.003)
                line(low[3:10], "#" + lash, 0.0011)
                line([(x, y + 0.0058) for x, y in lid[4:14]], shade, 0.0013)
            if not eyes.get("blank") and not mask:
                ends = [(side * 0.017, 1.716 - brow_tilt), (side * 0.038, 1.7265 - brow_tilt * 0.1), (side * 0.064, 1.7225 + brow_tilt * 0.45)]
                fine = [tuple(p) for p in bent([*ends[0], 0], [*ends[1], 0], [*ends[2], 0], 12)[:, :2]]
                for i in range(11):
                    line(fine[i:i + 2], "#" + brow, 0.0052 * (1 - 0.055 * i))
        if eyes.get("covered"):
            out.paste(art.resize((size, size), Image.LANCZOS), (size if shut else 0, 0))
            continue
        line([(0.0015, 1.6575), (0.0035, 1.6545), (0.0005, 1.6535)], shade, 0.0016)
        line([(x, 1.6245 + mouth["curl"] * (x / mouth["wide"]) ** 2) for x in np.linspace(-mouth["wide"], mouth["wide"], 9)], "#8a4436", 0.0021)
        line([(-0.005, 1.6145), (0.005, 1.6145)], shade, 0.0014)
        if mouth.get("blush"):
            glow = Image.new("L", art.size, 0)
            pen = ImageDraw.Draw(glow)
            for side in (-1, 1):
                pen.ellipse([*spot(side * 0.052 - 0.012, 1.668), *spot(side * 0.052 + 0.012, 1.657)], fill=70)
            art.paste(Image.new("RGB", art.size, "#f08c7c"), (0, 0), glow.resize((64, 64)).resize(art.size, Image.BICUBIC))
        out.paste(art.resize((size, size), Image.LANCZOS), (size if shut else 0, 0))
    return out


# ------------------------------------------------------------------ the cast

def you(base):
    """Keval's own character: a dark cape edged in gold, slate tunic, messy black hair."""
    c = Character(base)
    cape, tunic, dark, lining, brown = "34363a", "2f3b45", "23262c", "5a2226", "5a3826"
    c.limbs(tunic, brown, dark, 0.27, 1.1, 1.05)
    c.torso(tunic, grow=0.004)
    c.neck()
    c.hands(SKIN)
    c.shoes("3d2a20", 0.33, GOLD)
    c.cuffs(GOLD, 0.44, 0.058)
    sheet = c.coat(tunic, GOLD, 0.54)
    for k in (7, 33):
        c.trim(sheet[:, k] * [1.02, 1, 1.02], GOLD, 0.006, c.skirt)
    c.belt()
    for x in (-0.085, -0.03, 0.03, 0.085):
        c.trim([c.on_torso(x * (1 + 0.15 * k), 1.05 + 0.34 * k, 0.006) for k in np.linspace(0, 1, 12)], GOLD, 0.006)
    # The strap across the chest.
    path = np.array([c.on_torso(-0.125 + 0.21 * k, 1.05 + 0.33 * k, 0.012) for k in np.linspace(0, 1, 14)])
    points, faces = tube(path, 0.021, 0.006, 8)
    c.body.add(points, faces, LEATHER, c.like_body(points), 0.1)
    c.collar(cape, lining, GOLD, 0.095, 0.5, 0.05)
    c.capelet(cape, lining, GOLD)
    c.cloak(cape, lining, GOLD)
    hold = lambda p: c.on("spine_03", len(p))
    points, faces = ball((0, 1.375, 0.182), (0.017, 0.017, 0.010))
    c.body.add(points, faces, GOLD, hold(points), 0.6)
    c.head({"wide": 0.0195, "high": 0.0255, "slant": 0.10, "dark": "2a1d1a", "light": "57402f", "flick": 0.002}, "17151b", 0.004, "17151b", {"wide": 0.011, "curl": 0.0})
    c.messy_hair("1f1f25", "191920")
    c.glasses()
    c.headphones()
    c.bigger_head(1.13)
    return c


def synvy(base):
    """Long golden hair, blue eyes, crimson and gold, a sword at her side."""
    c = Character(base, 1.0)
    red, deep, wine = "9a3444", "7a2636", "56192a"
    c.limbs(SKIN, deep, "3a2a30", 0.60, 0.96)
    c.torso(red, grow=0.003)
    c.neck()
    c.hands(deep)
    c.shoes("543226", 0.40, GOLD)
    c.cuffs(GOLD, 0.04 - 0.2, 0.062)
    c.cuffs(GOLD, 0.86, 0.044)
    sheet = c.coat(red, GOLD, 0.62, 0.11, 0.12)
    c.coat(wine, GOLD, 0.67, 0.06, 0.02)
    c.belt()
    for x in (-0.05, 0.05):
        c.trim([c.on_torso(x * (1 + 0.5 * k), 1.05 + 0.33 * k, 0.005) for k in np.linspace(0, 1, 12)], GOLD, 0.006)
    c.trim([c.on_torso(0, y, 0.005) for y in np.linspace(1.05, 1.33, 12)], GOLD, 0.0065)
    c.trim([c.on_torso(x, 1.33 + 0.045 * (abs(x) / 0.09) ** 0.8, 0.006) for x in np.linspace(-0.1, 0.1, 21)], GOLD, 0.0065)
    c.collar(red, wine, GOLD, 0.075, 0.42, 0.035)
    c.capelet(red, wine, GOLD, 1.19, ((0, 0.42), (0.3, 0.30), (0.6, 0.62), (1, 0.95)))
    c.cloak(red, wine, GOLD, 0.2, 1.0)
    hold = lambda p: c.on("spine_03", len(p))
    points, faces = ball((0, 1.445, 0.128), (0.015, 0.015, 0.008))
    c.body.add(points, faces, GOLD, hold(points), 0.6)
    c.trim(bent((-0.055, 1.462, 0.105), (0, 1.435, 0.14), (0.055, 1.462, 0.105)), GOLD, 0.005, hold)
    c.sword()
    c.head({"wide": 0.0195, "high": 0.030, "slant": 0.04, "dark": "274a72", "light": "5f93bd", "flick": 0.004}, "8a5f2a", -0.0015, "33211a", {"wide": 0.010, "curl": 0.0022, "blush": True})
    c.long_hair("d6a03f", "c08c33")
    c.bigger_head(1.10)
    return c


HIS_EYES = {"wide": 0.0195, "high": 0.0255, "slant": 0.10, "dark": "2a1d1a", "light": "57402f", "flick": 0.002}
NO_MOUTH = {"wide": 0.011, "curl": 0.0}


def his_head(c):
    c.head(HIS_EYES, "17151b", 0.004, "17151b", NO_MOUTH)
    c.messy_hair("1f1f25", "191920")
    c.glasses()


def web(base):
    """For the Web Slinger: ink blue and bone white, thread lines, a full mask."""
    c = Character(base)
    ink, bone, teal = "232c44", "bdb8aa", "2c9c91"
    c.limbs(ink, bone, ink, 0.30, 0.90, 0.92)
    c.torso(ink)
    c.neck(ink)
    c.hands(bone)
    c.shoes(bone, 0.26)
    c.panel(1.10, 1.47, [(0, 1.5), (0.35, 1.25), (0.7, 0.62), (1, 0.12)], 0.006, bone, shine=0.05)
    c.panel(1.22, 1.47, [(0, 1.5), (0.4, 1.0), (1, 0.12)], 0.006, bone, back=True, shine=0.05)
    middle = np.array([0, 1.33])
    for k in range(8):  # threads out from the middle of the chest
        a = k * np.pi / 4 + np.pi / 8
        c.emblem([middle * 0 + np.array([np.cos(a), np.sin(a)]) * r for r in (0.012, 0.05, 0.095)], middle, teal, 0.0035, 0.3)
    for r in (0.035, 0.068):
        c.emblem([np.array([np.cos(a), np.sin(a)]) * r * (0.9 if k % 2 else 1.0) for k, a in enumerate(np.linspace(np.pi / 8, 2 * np.pi + np.pi / 8, 17))], middle, teal, 0.003, 0.3)
    for side in "lr":
        elbow, wrist = base.at["lowerarm_" + side], base.at["hand_" + side]
        c.ring_round("lowerarm_" + side, elbow + (wrist - elbow) * 0.9, wrist - elbow, 0.047, teal, 0.012)
    c.belt(1.02, bone, teal)
    c.head({"wide": 0.030, "high": 0.034, "slant": 0.36, "blank": "f2fbff", "covered": True, "dark": "000000", "light": "000000", "flick": 0}, ink, 0, "10131c", NO_MOUTH, ink, ink)
    for a in np.linspace(-1.35, 1.35, 7):
        c.head_line([(0, 0.40), (a * 0.7, 0.62), (a, 0.9)] if abs(a) < 1.2 else [(0, 0.40), (a, 0.36)], teal, 0.0022, 0.002)
    c.head_line([(0, 0.40), (0, 0.06)], teal, 0.0022, 0.002)
    c.on_head(np.pi, 0.2, 0.96, 0.004, bone, 0.9)
    c.bigger_head(1.06)
    return c


def suit(base):
    """For the Flight Suit: pearl and steel-blue plates over graphite, lit from inside."""
    c = Character(base)
    under, pearl, blue, light = "2a2f37", "a9b4bf", "2f587f", "7fe6ff"
    c.limbs(under, under, under, 0.2, 1.0, 1.0)
    c.torso(under)
    c.neck(under)
    c.hands(blue)
    c.shoes(blue, 0.4)
    c.panel(1.20, 1.49, [(0, 1.45), (0.6, 1.5), (1, 1.2)], 0.022, pearl, shine=0.4, tilt=-0.03)
    c.panel(1.05, 1.19, [(0, 0.9), (1, 0.7)], 0.014, blue, shine=0.4)
    c.panel(1.14, 1.49, [(0, 1.45), (0.6, 1.5), (1, 1.0)], 0.022, pearl, back=True, shine=0.4)
    c.panel(0.90, 1.0, [(0, 1.3), (1, 0.8)], 0.018, pearl, shine=0.4)
    c.panel(0.90, 1.0, [(0, 1.3), (1, 0.8)], 0.018, pearl, back=True, shine=0.4)
    c.pads(blue, (0.098, 0.072, 0.098), 0.4)
    c.shell("upperarm", "lowerarm", 0.42, 0.9, [(0, 0.066), (0.5, 0.071), (1, 0.060)], pearl, 0.4)
    c.shell("lowerarm", "hand", 0.12, 0.92, [(0, 0.056), (0.3, 0.066), (1, 0.050)], pearl, 0.4)
    c.shell("thigh", "calf", 0.22, 0.86, [(0, 0.103), (0.4, 0.104), (1, 0.080)], pearl, 0.4)
    c.shell("calf", "foot", 0.10, 0.9, [(0, 0.075), (0.35, 0.086), (1, 0.066)], pearl, 0.4)
    front = c.on_torso(0, 1.335, 0.030)
    points, faces = ball(front, (0.034, 0.034, 0.012))
    c.body.add(points, faces, light, c.on("spine_03", len(points)), 3.0)
    c.trim([front + [np.cos(a) * 0.043, np.sin(a) * 0.043, 0.0] for a in np.linspace(0, 2 * np.pi, 25)], blue, 0.009, lambda p: c.on("spine_03", len(p)), 0.4)
    for side in "lr":
        elbow, wrist = base.at["lowerarm_" + side], base.at["hand_" + side]
        c.ring_round("lowerarm_" + side, elbow + (wrist - elbow) * 0.9, wrist - elbow, 0.052, light, 0.005, 3.0)
        knee, ankle = base.at["calf_" + side], base.at["foot_" + side]
        c.ring_round("calf_" + side, knee + (ankle - knee) * 0.5, ankle - knee, 0.087, light, 0.005, 3.0)
    c.head({"wide": 0.02, "high": 0.02, "slant": 0.1, "none": True, "covered": True, "dark": "000000", "light": "000000", "flick": 0}, blue, 0, under, NO_MOUTH, pearl, pearl)
    c.on_head(np.pi, 0.16, 0.995, 0.016, blue, 1.9)
    c.on_head(0, 0.62, 0.995, 0.018, blue, 1.3)
    for s in (-1, 1):  # eye slits, cheek lines
        c.head_line([(s * 0.12, 0.445), (s * 0.45, 0.475), (s * 0.80, 0.51)], under, 0.0135, 0.001)
        c.head_line([(s * 0.18, 0.45), (s * 0.45, 0.475), (s * 0.72, 0.50)], light, 0.0065, 0.008, 3.0)
        c.head_line([(s * 0.5, 0.34), (s * 0.42, 0.18), (s * 0.2, 0.08)], under, 0.003, 0.002)
        points, faces = ball((s * 0.103, 1.69, 0.02), (0.014, 0.030, 0.030))
        c.body.add(points, faces, pearl, c.on("head", len(points)), 0.4)
    c.head_line([(-0.2, 0.17), (0.2, 0.17)], under, 0.003, 0.002)
    c.bigger_head(1.06)
    return c


def speed(base):
    """For Super Speed: amber and charcoal, a white streak, goggles."""
    c = Character(base)
    amber, coal, white = "dd8f22", "2b2e38", "f2ead8"
    c.limbs(amber, coal, coal, 0.34, 0.90, 0.92)
    c.torso(amber)
    c.neck(coal)
    c.hands(coal)
    c.shoes(amber, 0.34, white)
    for back in (False, True):
        c.panel(0.88, 1.47, [(0, 0.35), (0.35, 0.95), (0.7, 0.55), (1, 0.5)], 0.005, coal, back=back, shine=0.05)
    c.emblem([(0.050, 0.075), (-0.035, -0.012), (0.030, 0.002), (-0.045, -0.105)], (0, 1.32), white, 0.011, 0.4)
    c.shell("thigh", "calf", 0.55, 0.95, [(0, 0.074), (1, 0.068)], amber, 0.1)
    c.cuffs(white, 0.30, 0.058)
    c.belt(1.0, white, amber)
    c.head(dict(HIS_EYES), "17151b", 0.004, "17151b", {"wide": 0.013, "curl": 0.0025}, SKIN, coal)
    c.on_head(np.pi, 0.2, 0.97, 0.003, coal, 2.0)
    for s in (-1, 1):  # goggles, and fins that sweep back
        a = np.linspace(0, 2 * np.pi, 25)
        rim = np.stack([s * 0.040 + np.cos(a) * 0.033, 1.694 + np.sin(a) * 0.026, np.full(25, c.MIDDLE + 0.118) - np.abs(s * 0.040 + np.cos(a) * 0.033) * 0.34], 1)
        c.trim(rim, white, 0.0075, lambda p: c.on("head", len(p)), 0.5)
        c.head_line([(s * 0.85, 0.44), (s * 1.6, 0.46), (s * 2.4, 0.46), (np.pi * s, 0.46)], white, 0.007, 0.006)
        c.lock((s * 0.088, 1.70, 0.03), (s * 0.112, 1.735, -0.05), (s * 0.116, 1.785, -0.15), 0.026, amber, flat=0.3)
    c.head_line([(0, 0.62), (0, 0.8), (0, 0.97)], amber, 0.011, 0.004)
    c.bigger_head(1.08)
    return c


def jade(base):
    """For the Light Ring: near-black and jade, seams of green light, the ring itself."""
    c = Character(base)
    night, green, light = "1f2524", "2b6e4a", "8dffb4"
    c.limbs(night, green, night, 0.30, 0.94, 0.96)
    c.torso(night)
    c.neck()
    c.hands(green)
    c.shoes(green, 0.36, light)
    c.panel(1.24, 1.485, [(0, 1.56), (0.5, 1.45), (1, 0.75)], 0.012, green, tilt=0.05)
    c.panel(1.20, 1.485, [(0, 1.56), (0.5, 1.45), (1, 0.35)], 0.012, green, back=True, tilt=0.05)
    c.pads(green, (0.088, 0.058, 0.088), 0.15)
    hexagon = [(np.sin(k * np.pi / 3) * 0.046, np.cos(k * np.pi / 3) * 0.046) for k in range(7)]
    c.emblem(hexagon, (0, 1.345), light, 0.0065)
    c.emblem([(np.sin(a) * 0.018, np.cos(a) * 0.018) for a in np.linspace(0, 2 * np.pi, 13)], (0, 1.345), light, 0.005)
    for s in (-1, 1):
        c.trim([c.on_torso(s * (0.115 - 0.045 * k), 1.235 - 0.2 * k, 0.007) for k in np.linspace(0, 1, 12)], light, 0.0045, shine=3.0)
    sheet = c.coat(green, light, 0.70, 0.05, 0.55)
    c.belt(1.03, night, light)
    c.cuffs(light, 0.40, 0.056)
    # The ring, on the right hand.
    one, two = base.at["middle_01_r"], base.at["middle_02_r"]
    c.ring_round("middle_01_r", one + (two - one) * 0.5, two - one, 0.0115, light, 0.0045, 3.0)
    c.collar(green, night, light, 0.05, 0.45, 0.02)
    his_head(c)
    c.bigger_head(1.13)
    return c


def sorcerer(base):
    """For the Sorcerer: plum robes, an ivory sash, a midnight cloak with a tall collar."""
    c = Character(base)
    plum, dark, ivory, midnight, amber = "4f3a60", "2a2338", "cfc2a6", "242840", "ffb648"
    c.limbs(plum, "6b4630", dark, 0.40, 1.16, 1.02)
    c.torso(plum, grow=0.005)
    c.neck()
    c.hands(SKIN)
    c.shoes("4a3226", 0.32, GOLD)
    for k in (0.10, 0.36, 0.62, 0.88):  # wrapped forearms
        c.cuffs(ivory, k, 0.053 - 0.006 * k)
    c.coat(dark, GOLD, 0.50, 0.08, 0.05)
    c.coat(plum, GOLD, 0.58, 0.10, 0.30)
    for s in (-1, 1):  # the robe crosses over at the front
        c.trim([c.on_torso(s * (0.085 - 0.13 * k), 1.47 - 0.40 * k, 0.012 + 0.003 * s) for k in np.linspace(0, 1, 14)], ivory if s > 0 else GOLD, 0.013, shine=0.1)
    rings = np.array([c.torso_ring(y, g) for y, g in [(0.98, 0.016), (0.985, 0.026), (1.085, 0.026), (1.09, 0.016)]])
    points, faces = lofted(rings, False, False)
    c.body.add(points, faces, ivory, c.mix(len(points), pelvis=0.6, spine_01=0.4))
    c.belt(1.035)
    points, faces = tube(np.array([c.on_torso(0.05, 1.0, 0.045) + [0.01 * k, -0.36 * k, 0.03 * k] for k in np.linspace(0, 1, 9)]), 0.034, 0.006, 8)
    c.body.add(points, faces, ivory, c.skirt(points))
    c.cloak(midnight, "7a4a24", GOLD, 0.16, 1.06)
    c.collar(midnight, "7a4a24", GOLD, 0.15, 0.75, 0.075)
    front = c.on_torso(0, 1.32, 0.030)
    points, faces = ball(front, (0.020, 0.020, 0.010))
    c.body.add(points, faces, amber, c.on("spine_03", len(points)), 3.0)
    hold = lambda p: c.on("spine_03", len(p))
    for r in (0.028, 0.040):
        c.trim([front + [np.cos(a) * r, np.sin(a) * r, 0] for a in np.linspace(0, 2 * np.pi, 25)], GOLD, 0.005, hold)
    for s in (-1, 1):
        c.trim(bent(front + [s * 0.03, 0.03, 0], (s * 0.06, 1.42, 0.125), (s * 0.075, 1.485, 0.06)), GOLD, 0.004, hold)
    his_head(c)
    c.bigger_head(1.13)
    return c


CAST = {"you": you, "synvy": synvy, "web": web, "suit": suit, "speed": speed, "jade": jade, "sorcerer": sorcerer}

if __name__ == "__main__":
    body = Base()
    for who in sys.argv[1:] or CAST:
        CAST[who](body).write(who)
