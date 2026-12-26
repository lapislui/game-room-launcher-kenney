"""Builds the townspeople, drawn like you and Synvy but light enough for a
street full of them: about 6,000 triangles each, one skeleton, no swinging parts.

    python3 tools/hero/people.py [name ...]     needs numpy and pillow

Writes assets/models/people/<name>.glb. PersonLook puts them on hero.glb's
skeleton. To change someone's looks, edit CAST at the bottom.
"""
import sys

import numpy as np
from PIL import Image

import outfits
from outfits import GOLD, ROOT, Base, Character, Shape, ball, bent, block, curve, lofted, smooth, tube

FOLDER = ROOT / "assets/models/people"
BONES = 0


def coarse(points, faces, weights, cell):
    """The same shape with points closer than `cell` run together."""
    key, back = np.unique(np.round(points / cell).astype(int), axis=0, return_inverse=True)
    back = back.reshape(-1)
    n = np.bincount(back)[:, None]
    p, w = np.zeros((len(key), 3)), np.zeros((len(key), weights.shape[1]))
    np.add.at(p, back, points)
    np.add.at(w, back, weights)
    f = back[faces]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 2] != f[:, 0])]
    _, first = np.unique(np.sort(f, 1), axis=0, return_index=True)
    return p / n, f[first], w / n


class Person(Character):
    def __init__(self, base, slim, stout=0.0):
        super().__init__(base, slim)
        self.stout = stout

    def torso_ring(self, y, grow=0.0, sides=18):
        ring = super().torso_ring(y, grow, sides)
        if self.stout:
            k = self.stout * float(np.exp(-(((y - 1.08) / 0.17) ** 2)))
            ring[:, 0] *= 1 + 0.35 * k
            ring[:, 2] = ring[:, 2] * (1 + 0.45 * k) + 0.03 * k
        return ring

    def head_ring(self, t, sides=30, grow=0.0):
        return super().head_ring(t, sides, grow)

    # The clothes you and Synvy wear, with half the points.

    def cloth(self, sheet, outside, lining, weights, thick=0.006, shape=None):
        sheet = np.asarray(sheet, float)
        for axis, most in ((0, 8), (1, 29)):
            n = sheet.shape[axis]
            if n > most:
                sheet = np.take(sheet, np.round(np.linspace(0, n - 1, most)).astype(int), axis)
        super().cloth(sheet, outside, lining, weights, thick, shape)

    def trim(self, path, tint=GOLD, wide=0.007, weights=None, shine=0.6, shape=None):
        path = np.asarray(path, float)
        if len(path) > 29:
            path = path[np.round(np.linspace(0, len(path) - 1, 29)).astype(int)]
        points, faces = tube(path, wide, wide * 0.7, sides=4)
        self.body.add(points, faces, tint, weights(points) if weights else self.like_body(points), shine)

    def ring_round(self, bone, at, along, radius, tint=GOLD, thick=0.008, shine=0.6, deep=None):
        along = np.asarray(along, float) / np.linalg.norm(along)
        side = np.cross(along, (0, 0, 1))
        side /= np.linalg.norm(side)
        up = np.cross(side, along)
        a = np.linspace(0, 2 * np.pi, 13)
        points, faces = tube(np.asarray(at) + np.outer(np.cos(a), side) * radius + np.outer(np.sin(a), up) * (deep or radius), thick, sides=4, up=along)
        self.body.add(points, faces, tint, self.on(bone, len(points)), shine)

    def scalp(self, tint, low=0.42, grow=0.010):
        self.cap_of_hair(tint, low, grow)

    def combed(self, turn, high, low, flick, wide, tint, swirl=0.0, grow=0.016, lift=0.0, flat=0.34, away=1.0, shape=None, weights=None):
        self.comb(turn, high, low, flick, wide, tint, swirl, grow, lift, away)

    def cape(self, tint, lining, trim, low=0.45, spread=1.0, side=1.75):
        """Hangs down the back from the shoulders and sways with the legs."""
        us, vs = np.linspace(-1, 1, 25), np.linspace(0, 1, 8)
        rows = []
        for v in vs:
            a = np.pi + us * side
            wide = curve([(0, 0.12), (0.12, 0.195), (0.4, 0.235), (1, 0.31)], v) * (1 - 0.1 * self.slim) * spread
            deep = curve([(0, 0.09), (0.12, 0.125), (0.4, 0.17), (1, 0.255)], v) * spread
            fold = np.sin(us * 13) * 0.018 * smooth(0.1, 0.8, v)
            rows.append(np.stack([np.sin(a) * (wide + fold), 1.46 + (low - 1.46) * v - 0.05 * np.abs(us) ** 3 * -v, np.cos(a) * (deep + fold) - 0.01], 1))
        rows = np.array(rows)
        def hold(points):
            p = np.asarray(points, float).reshape(-1, 3)
            up = smooth(0.95, 1.25, p[:, 1])[:, None]
            return self.on("spine_03", len(p)) * up + self.skirt(p, 0.45, 1.05) * (1 - up)
        self.cloth(rows, tint, lining, hold, 0.008)
        for edge in (rows[:, 0], rows[-1], rows[:, -1]):
            self.trim(edge, trim, 0.0075, hold)

    def bell(self, tint, lining, trim, start=0.45, wide=0.085, end=0.98):
        """A sleeve that opens out towards the wrist."""
        for side in "lr":
            elbow, wrist = self.base.at["lowerarm_" + side], self.base.at["hand_" + side]
            along = wrist - elbow
            n = along / np.linalg.norm(along)
            u = np.cross(n, (0, 0, 1))
            u /= np.linalg.norm(u)
            v = np.cross(u, n)
            a = np.linspace(0, 2 * np.pi, 13)
            thin = 1 - 0.18 * self.slim
            rows = [elbow + along * (start + (end - start) * k) + (np.outer(np.cos(a), u) + np.outer(np.sin(a), v)) * (0.050 + (wide - 0.050) * k ** 1.4) * thin for k in np.linspace(0, 1, 4)]
            points = np.array(rows)
            for tone, sheet, flip in ((tint, points, False), (lining, points * 0.98 + (elbow + along * 0.7) * 0.02, True)):
                p = sheet.reshape(-1, 3)
                f = outfits.grid(4, 13, False)
                x, y, z = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]
                mid = elbow + np.outer(((x - elbow) @ n), n)
                if (np.einsum("ij,ij->i", np.cross(y - x, z - x), x - mid).sum() < 0) != flip:
                    f = f[:, ::-1]
                self.body.add(p, f, tone, self.on("lowerarm_" + side, len(p)))
            self.trim(rows[-1], trim, 0.007, lambda p: self.on("lowerarm_" + side, len(p)))

    def boot_tops(self, tint, trim, high=0.62):
        """A folded cuff and a line of trim at the top of the boots."""
        for side in "lr":
            knee, ankle = self.base.at["calf_" + side], self.base.at["foot_" + side]
            at = lambda k: ankle + (knee - ankle) * k
            points, faces = tube(np.array([at(high - 0.10), at(high - 0.09), at(high), at(high + 0.01)]), [0.070, 0.084, 0.088, 0.072], sides=10)
            self.body.add(points, faces, tint, self.on("calf_" + side, len(points)), 0.1)
            self.ring_round("calf_" + side, at(high - 0.10), knee - ankle, 0.080, trim, 0.007)

    def shoulder_plates(self, tint, trim):
        """Two layers of armour on each shoulder."""
        for s, side in ((1, "l"), (-1, "r")):
            joint = self.base.at["upperarm_" + side]
            for k, (out, drop, r) in enumerate(((0.018, -0.026, 0.078), (0.052, -0.062, 0.070))):
                up = np.array([s * (0.45 + 0.35 * k), 1.0, 0.0])
                up /= np.linalg.norm(up)
                over, fore = np.cross(up, (0, 0, 1)), np.array([0, 0, 1.0])
                a, b = np.meshgrid(np.linspace(0, 2 * np.pi, 15), np.linspace(0.02, 1.35, 5))
                rows = joint + [s * out, drop, 0] + (np.cos(b)[..., None] * up * 0.80 + (np.sin(b) * np.cos(a))[..., None] * over + (np.sin(b) * np.sin(a))[..., None] * fore) * r
                hold = lambda p: self.mix(len(np.reshape(p, (-1, 3))), **{"upperarm_" + side: 0.3, "spine_03": 0.7})
                points, f = rows.reshape(-1, 3), outfits.grid(5, 15, False)
                x, y, z = points[f[:, 0]], points[f[:, 1]], points[f[:, 2]]
                if np.einsum("ij,ij->i", np.cross(y - x, z - x), x - joint).sum() < 0:
                    f = f[:, ::-1]
                self.body.add(points, f, tint, hold(points), 0.3)
                self.trim(rows[-1], trim, 0.0065, hold)

    def lacing(self, tint, low=1.10, high=1.34, wide=0.030, grow=0.018):
        """Crossed cords up the front."""
        ys = np.linspace(low, high, 6)
        for way in (-1, 1):
            self.trim([self.on_torso(way * wide * (-1) ** i, y, grow) for i, y in enumerate(ys)], tint, 0.004)

    def fuller(self, tint, shade, seed):
        """More locks over the crown and sides, with points that lift off."""
        rng = np.random.default_rng(seed + 40)
        self.cap_of_hair(tint, 0.44, 0.030, 0.84)
        points, faces = ball((0, self.CROWN - 0.035, self.MIDDLE - 0.006), (0.088, 0.078, 0.094), 7, 14)  # height at the crown
        self.body.add(points, faces, tint, self.on("head", len(points)), 0.05)
        for high, low, count, flick, wide, grow, start in ((0.90, 0.40, 11, 0.045, 0.036, 0.030, 1.15), (0.97, 0.55, 10, 0.040, 0.038, 0.040, 0.95)):
            for k in range(count):
                turn = start + (2 * np.pi - 2 * start) * (k + 0.5 + rng.uniform(-0.2, 0.2)) / count
                self.comb(turn, high, low + rng.uniform(-0.04, 0.04), flick * rng.uniform(0.7, 1.3), wide, shade if k % 4 == 1 else tint, rng.uniform(-0.25, 0.25), grow, -0.18, 0.5)

    def arms(self, sleeve, skin, bare=0.0, puff=1.0, covered=False):
        """bare: how much of the arm shows below the sleeve (0 to 1)."""
        thin = (1 - 0.24 * self.slim) * puff
        b = self.base.at
        for side in "lr":
            sign = 1 if side == "l" else -1
            shoulder, elbow, wrist = b["upperarm_" + side], b["lowerarm_" + side], b["hand_" + side]
            path = np.vstack([np.linspace(shoulder + [-0.05 * sign, 0, 0], elbow, 6)[:-1], np.linspace(elbow, wrist, 6)])
            t = np.linspace(0, 1, len(path))
            path[:3, 1] -= [0.022, 0.016, 0.006]  # shoulders slope
            wide = curve([(0, 0.044), (0.12, 0.054), (0.3, 0.052), (0.52, 0.047), (0.72, 0.045), (1, 0.035)], t) * thin
            wide = wide * np.where(t < 1 - bare, 1.08, 0.92)
            points, faces = tube(path, wide, sides=9)
            along = np.append(np.repeat(t, 9), [0, 1])
            w = self.limb(along, "upperarm_" + side, "lowerarm_" + side, 0.52)
            top = smooth(0.2, 0.0, along)[:, None]
            self.body.add(points, faces, (along > 1 - bare, sleeve, skin) if bare else sleeve, w * (1 - top) + self.like_body(points) * top)
            if covered:  # by a short cape, or nothing to round off
                continue
            points, faces = ball(shoulder + [-0.012 * sign, -0.018, 0], (0.056 * thin, 0.060, 0.060), 6, 10)  # rounds off the joint
            self.body.add(points, faces, sleeve, self.mix(len(points), **{"upperarm_" + side: 0.5, "spine_03": 0.5}))

    def legs(self, tint, skin, bare=0.0, loose=1.0):
        b = self.base.at
        for side in "lr":
            sign = 1 if side == "l" else -1
            hip, knee, ankle = b["thigh_" + side], b["calf_" + side], b["foot_" + side]
            path = np.vstack([np.linspace(hip + [-0.012 * sign, 0, 0], knee, 6)[:-1], np.linspace(knee, ankle + [0, 0.03, 0], 6)])
            t = np.linspace(0, 1, len(path))
            wide = curve([(0, 0.098), (0.2, 0.09), (0.5, 0.062), (0.68, 0.06), (1, 0.043)], t) * (1 - 0.1 * self.slim)
            cover = t < 1 - bare
            wide = wide * np.where(cover, loose + (0.35 * (loose - 0.9)) * t, 0.96) * (1 + 0.12 * self.stout)
            points, faces = tube(path, wide, wide * 1.06, sides=10)
            along = np.append(np.repeat(t, 10), [0, 1])
            w = self.limb(along, "thigh_" + side, "calf_" + side, 0.5)
            top = (smooth(0.16, 0.0, along) * 0.5)[:, None]
            self.body.add(points, faces, (along > 1 - bare, tint, skin) if bare else tint, w * (1 - top) + self.on("pelvis", len(points)) * top)

    def trunk(self, tint, low=0.86, high=1.54, grow=0.0):
        points, faces = lofted(np.array([self.torso_ring(y, grow) for y in np.linspace(low, high, 13)]))
        self.body.add(points, faces, tint, self.like_body(points))

    def small_parts(self, skin, shoes, boot=0.0):
        points, faces = tube(np.linspace([0, 1.47, 0.008], [0, 1.64, 0.035], 4), 0.052 - 0.011 * self.slim, sides=10)
        k = smooth(1.53, 1.63, points[:, 1])
        self.body.add(points, faces, skin, self.mix(len(points), neck_01=1 - k, head=k))
        points, faces, weights = self.base.parts["skin"]
        hand = [i for i, n in enumerate(self.base.names) if n.split("_")[0] in ("hand", "index", "middle", "pinky", "ring", "thumb")]
        faces = faces[(weights[:, hand].sum(1) > 0.35)[faces].all(1)]
        p, f, w = coarse(points, faces, weights, 0.017)
        used = np.unique(f)
        to = np.zeros(len(p), int)
        to[used] = np.arange(len(used))
        self.body.add(p[used], to[f], skin, np.pad(w[used], ((0, 0), (0, len(self.bones) - w.shape[1]))))
        p, f, w = coarse(*self.base.parts["shoes"], 0.03)
        self.body.add(p, f, shoes, np.pad(w, ((0, 0), (0, len(self.bones) - w.shape[1]))), 0.1)
        if boot:
            for side in "lr":
                knee, ankle = self.base.at["calf_" + side], self.base.at["foot_" + side]
                points, faces = tube(np.linspace(ankle + [0, 0.02, 0], ankle + (knee - ankle) * boot, 4), [0.058, 0.06, 0.066, 0.072], sides=10)
                self.body.add(points, faces, shoes, self.on("calf_" + side, len(points)), 0.1)

    def sheet(self, tint, high, low, flare, gap=0.0, grow=0.012, lining=None, trim=None, folds=8, till=np.pi, shift=0.0):
        """Cloth hanging from the waist: a skirt (gap 0), a coat's tails (open by `gap` at the front), an apron (`till` 0.9)."""
        a = np.linspace(gap, 2 * np.pi - gap, 23) if till == np.pi else np.linspace(-till, till, 9)
        top = self.torso_ring(high, grow, 72)
        rows = []
        for k in np.linspace(0, 1, 6):
            spin = (a / (2 * np.pi) * 72) % 72
            i = spin.astype(int) % 72
            f = (spin - np.floor(spin))[:, None]
            edge = top[i] * (1 - f) + top[(i + 1) % 72] * f
            out = np.stack([np.sin(a), np.zeros(len(a)), np.cos(a)], 1)
            fold = 0.012 * np.sin(a * folds) * k
            r = edge + out * ((flare * k + 0.02 * smooth(0, 0.3, k)) + fold)[:, None]
            r[:, 1] = high + (low - high) * k
            rows.append(r)
        rows = np.array(rows)
        self.cloth(rows, tint, lining or tint, lambda p: self.skirt(p, 0.97, max(high, 0.98)), 0.008)
        if trim:
            self.trim(rows[-1], trim, 0.007, lambda p: self.skirt(p, 0.97, max(high, 0.98)))
        return rows

    def plate(self, tint, low, high, half, grow=0.012, back=False):
        """A flat piece on the chest: a shirt front, a bib, a tie."""
        rows = np.array([[self.torso_ring(y, grow, 72)[int(round(((np.pi if back else 0) + u * (half if np.isscalar(half) else curve(half, k))) / (2 * np.pi) * 72)) % 72]
            for u in np.linspace(-1, 1, 7)] for k, y in zip(np.linspace(0, 1, 6), np.linspace(high, low, 6))])
        self.cloth(rows, tint, tint, self.like_body, 0.006)

    def line(self, path, tint, wide=0.006):
        points, faces = tube(np.asarray(path, float), wide, wide * 0.7, sides=4)
        self.body.add(points, faces, tint, self.like_body(points), 0.4)

    def neckband(self, tint, high=0.035, spread=0.02, opening=0.35):
        """A shirt collar or a hood's edge."""
        a = np.linspace(opening, 2 * np.pi - opening, 15)
        rows = np.array([np.stack([np.sin(a) * (0.068 + spread * u) * (1 - 0.12 * self.slim), 1.485 + high * u - 0.03 * np.clip(np.cos(a), 0, 1), np.cos(a) * (0.070 + spread * u) + 0.012], 1) for u in (1, 0.4, 0)])
        self.cloth(rows, tint, tint, lambda p: self.mix(len(np.reshape(p, (-1, 3))), spine_03=0.8, neck_01=0.2), 0.008)

    def hood(self, tint):
        points, faces = tube([(0.11 * np.sin(a), 1.47 - 0.05 * np.cos(a) ** 2 * (np.cos(a) < 0) + 0.0 * a, -0.012 - 0.095 * -np.cos(a)) for a in np.linspace(0.5, 2 * np.pi - 0.5, 13)], 0.03, 0.026, 7, up=(0, 1, 0))
        self.body.add(points, faces, tint, self.on("spine_03", len(points)))

    def buttons(self, tint=GOLD, n=4, x=0.0):
        for y in np.linspace(1.08, 1.36, n):
            points, faces = ball(self.on_torso(x, y, 0.016), (0.009, 0.009, 0.006), 4, 6)
            self.body.add(points, faces, tint, self.like_body(points), 0.5)

    # -- the head

    def face_and_ears(self, eyes, brow, tilt, lash, mouth, skin):
        rings = np.array([self.head_ring(t, 30) for t in np.concatenate([np.linspace(0, 0.6, 15), np.linspace(0.68, 1, 5)])])
        points, faces = lofted(rings)
        uv = np.stack([(points[:, 0] + 0.11) / 0.22 * 0.5, (self.CROWN + 0.01 - points[:, 1]) / 0.274], 1)
        self.face.add(points, faces, "ffffff", self.on("head", len(points)), 0.0, uv)
        for side in (-1, 1):
            points, faces = ball((side * 0.087, 1.682, 0.022), (0.012, 0.026, 0.017), 5, 7)
            self.body.add(points, faces, skin, self.on("head", len(points)))
        self.picture = outfits.face_picture(eyes, brow, tilt, lash, mouth, skin, None).resize((512, 256), Image.LANCZOS)

    def cap_of_hair(self, tint, low=0.42, grow=0.016, line=0.80):
        a = np.linspace(0, 2 * np.pi, 24, endpoint=False)
        edge = curve([(0, line), (0.75, line - 0.03), (1.15, 0.6), (1.45, 0.44), (np.pi, low - 0.2)], np.minimum(a, 2 * np.pi - a))
        fine = np.array([self.head_ring(t, 24, grow) for t in np.linspace(0, 1, 101)])
        rows = []
        for k in np.linspace(0, 1, 11):
            t = (edge + (1 - edge) * k) * 100
            i = np.clip(t.astype(int), 0, 99)
            f = (t - i)[:, None]
            rows.append(fine[i, np.arange(24)] * (1 - f) + fine[i + 1, np.arange(24)] * f)
        points, faces = lofted(np.array(rows), False, True)
        self.body.add(points, faces, tint, self.on("head", len(points)), 0.05)

    def strand(self, path, wide, tint, flat=0.4, up=None, weights=None, tip=0.02):
        """A pointed lock through a few points, smoothed."""
        path = np.asarray(path, float)
        n = max(6, len(path) + 2)
        fine = np.stack([curve(list(zip(range(len(path)), path[:, k])), np.linspace(0, len(path) - 1, n)) for k in range(3)], 1)
        t = np.linspace(0, 1, n)
        size = wide * np.maximum(curve([(0, 0.4), (0.25, 0.9), (0.55, 1.0), (0.8, 0.75), (1, tip)], t), 0.015)
        out = fine[n // 2] - [0, 1.70, self.MIDDLE]
        points, faces = tube(fine, size, size * flat, 6, up=up if up is not None else out / np.linalg.norm(out))
        along = np.append(np.repeat(t, 6), [0, 1])
        self.body.add(points, faces, tint, weights(points) if weights else self.on("head", len(points)), 0.3 * np.exp(-(((along - 0.4) / 0.12) ** 2)))

    def comb(self, turn, high, low, flick, wide, tint, swirl=0.0, grow=0.02, lift=0.0, away=1.0):
        path = [self.scalp_point(turn + swirl * k, high + (low - high) * k, grow * (0.6 + 0.4 * k)) for k in (0, 0.35, 0.7, 1.0)]
        way = path[-1] - path[-2]
        way /= np.linalg.norm(way)
        out = (path[-1] - [0, 1.70, self.MIDDLE]) * [1, 0.2, 1]
        out /= np.linalg.norm(out)
        path += [path[3] + (way * 0.75 + out * (0.1 + 0.2 * k) * away + np.array([0, lift * k, 0])) * flick * k / 2 for k in (1, 2)]
        self.strand(path, wide, tint)

    def fringe(self, tint, kind):
        if kind == "swept":
            spots = [(-0.95, 0.46, -0.05), (-0.62, 0.55, -0.12), (-0.28, 0.60, -0.16), (0.08, 0.62, -0.16), (0.45, 0.60, -0.10), (0.85, 0.52, 0.05)]
        elif kind == "straight":
            spots = [(-0.95, 0.50, 0.0), (-0.62, 0.56, 0.0), (-0.30, 0.575, 0.0), (0.02, 0.575, 0.0), (0.34, 0.575, 0.0), (0.66, 0.56, 0.0), (0.98, 0.50, 0.0)]
        elif kind == "parted":
            spots = [(-1.0, 0.44, -0.12), (-0.72, 0.52, -0.22), (-0.42, 0.62, -0.26), (0.45, 0.62, 0.26), (0.75, 0.52, 0.22), (1.02, 0.44, 0.12)]
        else:  # spiky
            spots = [(-0.95, 0.47, -0.1), (-0.60, 0.54, 0.12), (-0.25, 0.51, 0.14), (0.10, 0.56, -0.12), (0.45, 0.52, 0.10), (0.85, 0.47, 0.1)]
        for turn, low, swirl in spots:
            self.comb(turn, 0.97, low + 0.05, 0.036, 0.030, tint, swirl, 0.026, -0.12, 0.4)

    def hair(self, style, tint, shade, fringe="swept", seed=1):
        rng = np.random.default_rng(seed)
        if style == "bald":
            return
        if style == "ring":  # only round the sides
            for turn in np.linspace(1.35, 2 * np.pi - 1.35, 9):
                self.comb(turn, 0.66, 0.36, 0.02, 0.030, tint, 0, 0.012, 0, 0.3)
            return
        if style == "curls":
            self.cap_of_hair(shade, 0.40, 0.02)
            for turn, t in [(a, h) for h, n in ((0.52, 8), (0.72, 9), (0.88, 7), (0.99, 1)) for a in np.linspace(0.75 if h < 0.8 else 0.0, 2 * np.pi - (0.75 if h < 0.8 else 0.9), n)]:
                points, faces = ball(self.scalp_point(turn, t, 0.03), np.full(3, rng.uniform(0.036, 0.046)), 5, 7)
                self.body.add(points, faces, tint if rng.random() < 0.75 else shade, self.on("head", len(points)), 0.05)
            return
        long = style in ("long", "pony", "twin", "bun", "braid")
        self.cap_of_hair(tint, 0.36, 0.018)
        if style == "spiky":
            for high, low, n, flick, wide, grow, lift, start in ((0.84, 0.28, 8, 0.055, 0.042, 0.018, -0.1, 1.3), (0.96, 0.52, 8, 0.065, 0.046, 0.03, 0.0, 1.05), (0.995, 0.80, 6, 0.065, 0.044, 0.042, 0.12, 0.6)):
                for k in range(n):
                    self.comb(start + (2 * np.pi - 2 * start) * (k + 0.5 + rng.uniform(-0.25, 0.25)) / n, high, low + rng.uniform(-0.04, 0.04), flick * rng.uniform(0.8, 1.25), wide, tint if k % 3 else shade, rng.uniform(-0.4, 0.4), grow, lift)
        elif style == "neat":
            for k in range(9):
                self.comb(1.2 + (2 * np.pi - 2.4) * (k + 0.5) / 9, 0.86, 0.34, 0.02, 0.040, tint if k % 3 else shade, 0.0, 0.016, 0, 0.3)
        elif style == "bob":
            for k in range(13):
                turn = 1.0 + (2 * np.pi - 2.0) * k / 12
                p = [self.scalp_point(turn, t, 0.022) for t in (0.95, 0.72, 0.45)]
                out = np.array([np.sin(turn), 0, np.cos(turn)])
                self.strand(p + [p[2] + out * 0.024 + [0, -0.075, 0], p[2] + out * -0.004 + [0, -0.145 - 0.01 * (k % 2), 0]], 0.036, tint if k % 3 else shade, 0.42, tip=0.25)
        elif long:
            for k in range(9):
                self.comb(1.2 + (2 * np.pi - 2.4) * (k + 0.5) / 9, 0.92, 0.36, 0.015, 0.042, tint if k % 3 else shade, 0.0, 0.016, 0, 0.0)
        hang = lambda p: (lambda k: self.mix(len(p), head=k, spine_03=1 - k))(smooth(1.42, 1.60, p[:, 1]))
        if style == "long":
            for k, u in enumerate(np.linspace(-1, 1, 9)):
                turn = np.pi - u * 1.7
                p = [self.scalp_point(turn, t, 0.022) for t in (0.95, 0.70, 0.42)]
                x = p[2][0] * 1.12
                z = min(p[2][2], 0.02)
                self.strand(p + [(x, 1.56, z - 0.03), (x * 1.12, 1.42, z - 0.065), (x * 1.05, 1.22 + 0.03 * (k % 2), z - 0.07)], 0.042, tint if k % 3 else shade, 0.36, weights=hang)
        elif style in ("pony", "braid"):
            root = self.scalp_point(np.pi, 0.80, 0.03)
            tie, faces = ball(root + [0, 0, -0.012], (0.026, 0.026, 0.022), 5, 8)
            self.body.add(tie, faces, "d8432f", self.on("head", len(tie)))
            for dx, w in ((-0.02, 0.036), (0.02, 0.036), (0.0, 0.044)):
                self.strand([root, root + [dx, 0.012, -0.07], root + [dx * 1.6, -0.12, -0.105], root + [dx * 1.6, -0.28, -0.08], root + [dx, -0.42, -0.06]], w, shade if dx < 0 else tint, 0.6, weights=hang)
        elif style == "twin":
            for side in (-1, 1):
                root = self.scalp_point(np.pi - side * 1.0, 0.78, 0.03)
                tie, faces = ball(root, (0.024, 0.024, 0.024), 5, 8)
                self.body.add(tie, faces, "d8432f", self.on("head", len(tie)))
                for dz, w in ((-0.02, 0.034), (0.02, 0.038)):
                    self.strand([root, root + [side * 0.06, 0.012, dz], root + [side * 0.10, -0.14, dz], root + [side * 0.075, -0.30, dz], root + [side * 0.045, -0.43, dz * 0.5]], w, shade if dz < 0 else tint, 0.6, weights=hang)
        elif style == "bun":
            points, faces = ball(self.scalp_point(np.pi, 0.90, 0.055), (0.052, 0.048, 0.050), 7, 10)
            self.body.add(points, faces, tint, self.on("head", len(points)), 0.1)
        self.fringe(tint, fringe)
        for side in (-1, 1):
            self.comb(side * 1.22, 0.86, 0.33 if not long else 0.22, 0.045 if not long else 0.07, 0.022, tint, 0.02 * side, 0.016, -0.2, 0.4)

    def beard(self, tint, full=True):
        put = lambda path, wide: self.strand(path, wide, tint, 0.5, up=(0, 0, 1))
        for side in (-1, 1):
            put([(side * 0.002, 1.643, 0.135), (side * 0.022, 1.640, 0.132), (side * 0.044, 1.628, 0.118)], 0.0085)
        if full:
            a = np.linspace(-1.45, 1.45, 13)
            for low, high, grow in ((0.04, 0.30, 0.014),):
                rows = []
                for k in np.linspace(0, 1, 5):
                    rows.append([self.scalp_point(x % (2 * np.pi), (low + (0.185 if abs(x) < 0.55 else 0.40 * min(1, abs(x) / 1.2)) * k) * 1.0, grow * (1 - 0.6 * k)) - [0, 0.028 * (1 - k) * np.cos(x), 0] for x in a])
                self.cloth(np.array(rows), tint, tint, lambda p: self.on("head", len(np.reshape(p, (-1, 3)))), 0.004)

    def dome(self, tint, low, grow, rows=7, band=None):
        """The round of a hat."""
        rings = np.array([self.head_ring(t, 22, grow) for t in np.linspace(low, 1, rows)])
        points, faces = lofted(rings, True, True)
        self.body.add(points, faces, tint, self.on("head", len(points)), 0.05)
        if band:
            points, faces = lofted(np.array([self.head_ring(t, 22, grow + 0.004) for t in (low, low + 0.09)]), False, False)
            self.body.add(points, faces, band, self.on("head", len(points)))

    def brim(self, tint, t, grow, reach, front=1.1):
        a = np.linspace(-front, front, 13)
        inner = np.array([self.scalp_point(x % (2 * np.pi), t, grow) for x in a])
        way = np.stack([np.sin(a), np.zeros(13), np.cos(a)], 1)
        k = np.cos(a / front * np.pi / 2) ** 0.6 if front < 3 else np.ones(13)
        outer = inner + way * (reach * k)[:, None] + [0, -0.012, 0]
        self.cloth(np.array([inner, (inner + outer) / 2 + [0, 0.004, 0], outer]), tint, tint, lambda p: self.on("head", len(np.reshape(p, (-1, 3)))), 0.007)

    def hat(self, kind, tint, band="2b2d42"):
        if kind == "cap":
            self.dome(tint, 0.66, 0.036)
            self.brim(tint, 0.68, 0.034, 0.075)
        elif kind == "peak":  # an officer's
            self.dome(tint, 0.66, 0.034, band=band)
            points, faces = lofted(np.array([self.head_ring(0.86, 22, g) + [0, dy, 0] for g, dy in ((0.040, -0.03), (0.075, 0.012), (0.072, 0.026), (0.03, 0.036))]), False, True)
            self.body.add(points, faces, tint, self.on("head", len(points)))
            self.brim("1c1c26", 0.68, 0.036, 0.055)
            points, faces = ball(self.scalp_point(0, 0.80, 0.055), (0.015, 0.018, 0.008), 5, 7)
            self.body.add(points, faces, GOLD, self.on("head", len(points)), 0.6)
        elif kind == "hard":
            self.dome(tint, 0.66, 0.044)
            self.brim(tint, 0.68, 0.040, 0.030, np.pi)
        elif kind == "straw":
            self.dome(tint, 0.68, 0.036, band=band)
            self.brim(tint, 0.70, 0.034, 0.085, np.pi)
        elif kind == "beanie":
            self.dome(tint, 0.60, 0.036, band=band)
        elif kind == "chef":
            self.dome("f7f3ea", 0.72, 0.034, 4)
            for a in np.linspace(0, 2 * np.pi, 7)[:-1]:
                points, faces = ball((np.sin(a) * 0.055, 1.895, 0.02 + np.cos(a) * 0.055), (0.058, 0.055, 0.058), 6, 8)
                self.body.add(points, faces, "f7f3ea", self.on("head", len(points)))
        elif kind == "scarf":  # tied over the hair
            self.dome(tint, 0.62, 0.036)
        elif kind == "hijab":
            self.dome(tint, 0.66, 0.030, 8)
            a = np.linspace(0.62, 2 * np.pi - 0.62, 19)
            rows = [np.array([self.scalp_point(x, 0.80, 0.031) for x in a]), np.array([self.scalp_point(x, 0.45, 0.028) for x in a]), np.array([self.scalp_point(x, 0.10, 0.026) for x in a])]
            rows.append(np.stack([np.sin(a) * 0.10, np.full(19, 1.535), np.cos(a) * 0.10 + 0.02], 1))
            rows.append(np.stack([np.sin(a) * 0.17, np.full(19, 1.455), np.cos(a) * 0.125 + 0.015], 1))
            self.cloth(np.array(rows), tint, tint, lambda p: (lambda k: self.mix(len(np.reshape(p, (-1, 3))), head=k, spine_03=1 - k))(smooth(1.50, 1.60, np.reshape(p, (-1, 3))[:, 1])), 0.006)
            points, faces = ball((0, 1.55, 0.095), (0.075, 0.05, 0.035), 6, 9)
            self.body.add(points, faces, tint, self.mix(len(points), head=0.5, neck_01=0.5))

    def specs(self, tint="1a1a20"):
        w = lambda p: self.on("head", len(p))
        y, z = 1.694, self.MIDDLE + 0.118
        a = np.linspace(0, 2 * np.pi, 13)
        for side in (-1, 1):
            x = side * 0.039 + np.cos(a) * 0.030
            points, faces = tube(np.stack([x, y + np.sin(a) * 0.026, z - x ** 2 * 3.2], 1), 0.0027, sides=4)
            self.body.add(points, faces, tint, w(points))
            points, faces = tube(np.linspace([side * 0.068, y + 0.004, z - 0.015], [side * 0.093, y + 0.006, 0.02], 3), 0.0025, sides=4)
            self.body.add(points, faces, tint, w(points))
        points, faces = tube([(-0.010, y + 0.006, z), (0, y + 0.010, z + 0.002), (0.010, y + 0.006, z)], 0.0026, sides=4)
        self.body.add(points, faces, tint, w(points))


EYES = {"brown": ("2a1d1a", "6b4a33"), "blue": ("274a72", "5f93bd"), "green": ("21523e", "5fae7d"), "amber": ("5a3514", "c98a35"),
    "grey": ("33384a", "7f8aa6"), "violet": ("3a2a63", "8a72c4"), "red": ("5a1a22", "c2505a")}


def make(base, look):
    """look: see CAST."""
    g = lambda key, other=None: look.get(key, other)
    slim, skin = (1.0 if g("body") == "f" else 0.0), g("skin", "ecc09a")
    c = Person(base, slim, g("stout", 0.0))
    top, low, accent = g("top"), g("low"), g("accent", GOLD)
    wear = g("wear", "tee")
    bare = g("bare", {"tee": 0.62, "dress": 0.70, "bib": 0.55}.get(wear, 0.0))
    long_skirt = wear == "dress" or g("skirt")
    c.arms(top if wear not in ("coat", "jacket") else g("over"), skin, bare, 1.08 if wear in ("hoodie", "coat", "jacket") else 1.0, bool(g("mantle")) or not g("robe"))
    c.legs(low if not long_skirt else g("tights", skin), skin, g("shorts", 0.0), g("loose", 1.06))
    c.small_parts(skin, g("shoes", "3a2b2b"), g("boot", 0.0))
    c.trunk(top, 0.96, 1.54, 0.008)
    if not long_skirt:
        c.trunk(low, 0.84, 1.02, 0.006)
    else:
        c.sheet(g("skirt") or top, 1.04, g("hem", 0.62), g("flare", 0.10), trim=accent if g("trimmed", True) else None, lining="4a3440")
    if wear == "tee":
        c.neckband(accent if g("trimmed") else top, 0.012, 0.012, 0.0)
    elif wear == "shirt":
        c.neckband(g("collar", "f4ece0"), 0.035, 0.026)
        c.buttons(g("button", "f4ece0"), 4)
    elif wear == "hoodie":
        c.hood(top)
        c.plate(accent, 1.0, 1.44, 0.045, 0.022)
        c.sheet(top, 1.04, 0.92, 0.012, grow=0.012)
    elif wear in ("jacket", "coat"):
        over = g("over")
        c.trunk(over, 0.94, 1.52, 0.020)
        c.plate(top, 0.95, 1.49, [(0, 0.55), (0.5, 0.30), (1, 0.26)], 0.034)
        c.neckband(over, 0.045, 0.034, 0.55)
        for x in (-1, 1):
            c.line([c.on_torso(x * (0.075 - 0.02 * k), 1.47 - 0.5 * k, 0.038) for k in np.linspace(0, 1, 6)], accent)
        c.sheet(over, 1.0, 0.90 if wear == "jacket" else g("tails", 0.58), 0.02 if wear == "jacket" else 0.07, 0.22, 0.02, trim=accent)
    elif wear == "uniform":
        c.neckband(top, 0.035, 0.026)
        c.buttons(accent, 5)
        for x in () if g("plates") else (-1, 1):
            points, faces = block((x * 0.155, 1.475, 0.0), (0.075, 0.014, 0.05))
            c.body.add(points, faces, accent, c.like_body(points), 0.4)
        points, faces = ball(c.on_torso(0.075, 1.36, 0.016), (0.017, 0.02, 0.007), 5, 6)
        c.body.add(points, faces, accent, c.like_body(points), 0.6)
        c.sheet(top, 1.04, 0.92, 0.015, grow=0.012)
    elif wear == "bib":  # dungarees
        c.plate(low, 0.98, 1.34, 0.55, 0.026)
        for x in (-1, 1):
            c.line([c.on_torso(x * 0.075, 1.33, 0.02), c.on_torso(x * 0.085, 1.42, 0.02), (x * 0.09, 1.512, 0.02), c.on_torso(x * 0.08, 1.42, 0.02, True), c.on_torso(x * 0.04, 1.05, 0.02, True)], low, 0.017)
            points, faces = ball(c.on_torso(x * 0.075, 1.32, 0.034), (0.011, 0.011, 0.007), 4, 6)
            c.body.add(points, faces, accent, c.like_body(points), 0.6)
    elif wear == "dress":
        c.neckband(g("collar", "f4ece0"), 0.012, 0.045)
    if g("belt"):
        c.sheet(g("belt"), 1.045, 1.0, 0.0, grow=0.026, folds=0)
        points, faces = block(c.on_torso(0, 1.022, 0.034), (0.045, 0.04, 0.012))
        c.body.add(points, faces, accent, c.mix(len(points), pelvis=0.7, spine_01=0.3), 0.6)
    if g("tie"):
        c.plate(g("tie"), 1.08, 1.455, [(0, 0.10), (0.15, 0.07), (0.8, 0.14), (1, 0.03)], 0.044 if wear in ("coat", "jacket") else 0.026)
    if g("apron"):
        c.plate(g("apron"), 1.02, 1.38, 0.55, 0.034)
        c.sheet(g("apron"), 1.05, 0.66 if long_skirt else 0.62, g("flare", 0.10) + 0.045 if long_skirt else 0.05, grow=0.036, till=1.0 if long_skirt else 1.15, folds=8 if long_skirt else 3, trim=accent)
        c.line([c.on_torso(x, 1.38 + abs(x) * 0.9, 0.026) if abs(x) > 0.04 else c.on_torso(x, 1.38, 0.026) for x in (-0.085, -0.075)], g("apron"), 0.010)
    if g("vest"):
        c.trunk(g("vest"), 0.98, 1.46, 0.022)
        for y in (1.10, 1.24):
            c.line([c.torso_ring(y, 0.027, 18)[k % 18] for k in range(19)], "f2f0c8", 0.012)
    if g("scarf"):
        points, faces = tube([(np.sin(a) * 0.082, 1.505 + 0.008 * np.cos(a), np.cos(a) * 0.082 + 0.014) for a in np.linspace(0, 2 * np.pi, 13)], 0.026, 0.026, 7, up=(0, 1, 0))
        c.body.add(points, faces, g("scarf"), c.mix(len(points), spine_03=0.7, neck_01=0.3))
        c.strand([(0.03, 1.50, 0.10), (0.045, 1.40, 0.145), (0.05, 1.26, 0.15), (0.05, 1.16, 0.145)], 0.034, g("scarf"), 0.35, up=(0, 0, 1), weights=c.like_body, tip=0.9)
    if g("stethoscope"):
        c.line([(-0.02, 1.33, 0.170), (-0.07, 1.42, 0.135), (-0.085, 1.50, 0.03), (0, 1.515, -0.065), (0.085, 1.50, 0.03), (0.07, 1.42, 0.135), (0.03, 1.33, 0.170)], "2b2d42", 0.006)
    # Layers: a coat's skirts, a cape, a mantle, armour, cuffs, boots.
    lining = g("lining", "4a2226")
    if g("robe"):
        c.trunk(g("robe"), 0.94, 1.50, 0.016)
        c.plate(top, 0.95, 1.47, [(0, 0.50), (0.45, 0.24), (1, 0.16)], 0.030)
        for x in (-1, 1):
            c.trim([c.on_torso(x * (0.070 - 0.045 * k), 1.46 - 0.46 * k, 0.030) for k in np.linspace(0, 1, 7)], accent, 0.0065)
        c.coat(g("robe"), accent, g("robe_low", 0.52), 0.10, 0.16)
        c.belt(1.03, g("strap", "4a2f22"), accent)
    if g("lacing"):
        c.lacing(g("lacing"), grow=0.034 if g("robe") else 0.018)
    if g("bell"):
        c.bell(g("bell"), lining, accent)
    elif g("cuffs"):
        c.cuffs(accent, 0.55, 0.054)
        c.cuffs(accent, 0.86, 0.046)
    if g("cape"):
        c.cape(g("cape"), lining, accent, g("cape_low", 0.42))
    if g("mantle"):
        c.capelet(g("mantle"), lining, accent, g("mantle_low", 1.19), g("opening", ((0, 0.45), (0.3, 0.32), (0.6, 0.55), (1, 0.85))), 0.93)
        points, faces = ball((0, 1.452, 0.118), (0.017, 0.017, 0.010), 5, 8)
        c.body.add(points, faces, g("gem", accent), c.on("spine_03", len(points)), 0.6)
    if g("high_collar"):
        c.collar(g("high_collar"), lining, accent, 0.085, 0.5, 0.04)
    if g("plates"):
        c.shoulder_plates(g("plates"), accent)
    if g("boot_tops"):
        c.boot_tops(g("boot_tops"), accent, g("boot", 0.6) + 0.02)
    dark, light = EYES[g("eyes", "brown")]
    lash = "2a1c18" if slim < 0.5 else "1f1416"
    eyes = {"wide": 0.0195, "high": 0.029 if slim else 0.0245, "slant": g("slant", 0.05 if slim else 0.09), "dark": dark, "light": light, "flick": 0.004 if slim else 0.002}
    hair = g("hair", "3a2a24")
    shade = "".join("%02x" % int(int(hair[i:i + 2], 16) * 0.80) for i in (0, 2, 4))
    c.face_and_ears(eyes, shade, g("tilt", 0.0), lash, {"wide": 0.011, "curl": g("smile", 0.0022), "blush": bool(slim)}, skin)
    hat = g("hat")
    if hat != "hijab":
        style = g("style", "neat")
        if hat and style in ("spiky", "curls"):
            style = "neat"
        c.hair(style, hair, shade, g("fringe", "swept"), g("seed", 1))
        if g("full") and not hat:
            c.fuller(hair, shade, g("seed", 1))
    if hat:
        c.hat(hat, g("hat_tint", top), g("band", "2b2d42"))
    if g("beard"):
        c.beard(hair, g("beard") == "full")
    if g("glasses"):
        c.specs(g("glasses"))
    c.bigger_head(1.13 if slim else 1.10)
    return c


NAVY, WHITE, CREAM = "2b3a66", "f4f0e8", "efe3c8"
TAN, OLIVE, BROWN, DEEP, PALE = "d9a274", "c98d5e", "9a633f", "74472f", "f3cfae"

# body m/f; skin; hair, style (spiky neat bob long pony twin bun braid curls ring bald), fringe (swept straight parted spiky);
# eyes; wear (tee shirt hoodie jacket coat uniform bib dress) with top, low, over, accent; and extras.
CAST = {
    "Asha": dict(body="f", skin=BROWN, hair="2a1c22", style="braid", fringe="parted", eyes="amber", wear="bib", top="f2b84b", low="3f7a4c", hat="straw", hat_tint="e9cf8e", band="3f7a4c", boot=0.35, shoes="6b3d22"),
    "Ravi": dict(skin=BROWN, hair="221a22", style="spiky", eyes="brown", wear="jacket", top=WHITE, low="3a3f55", over="c8492f", hat="cap", hat_tint="c8492f"),
    "Meera": dict(body="f", skin=TAN, hair="3a2440", style="long", fringe="parted", full=True, eyes="violet", wear="dress", top="4a3468", low="4a3468", bare=0.0, hem=0.34, flare=0.15, collar="d8c7a0", robe="6a4c8c", robe_low=0.44, mantle="4a3468", lining="8a6a3a", bell="6a4c8c", gem="5cc4e6", tights="2a2030", shoes="3a2430", boot=0.45),
    "Tom": dict(hair="a86a34", style="spiky", fringe="spiky", full=True, eyes="green", wear="shirt", top="d8c7a0", low="38323a", collar="d8c7a0", robe="35513c", robe_low=0.62, high_collar="35513c", mantle="4a3a2c", mantle_low=1.24, lining="263a2c", strap="4a2f22", cuffs=True, shoes="4a2f22", boot=0.62, boot_tops="6b4530"),
    "Lina": dict(body="f", skin=PALE, hair="d6a852", style="twin", fringe="straight", full=True, eyes="blue", wear="shirt", top="e4dac2", low="2c3654", skirt="2c3654", hem=0.62, flare=0.13, collar="e4dac2", robe="2c3654", robe_low=0.70, lacing="c79a3e", mantle="7a2a2c", lining="caa877", tights="2a2630", cuffs=True, shoes="4a2f22", boot=0.55, boot_tops="6b4530"),
    "Old Joe": dict(skin="e3b48e", hair="d9d6d2", style="neat", eyes="grey", wear="jacket", top="b9a27c", low="5a4a3a", over="6b4a34", beard="full", hat="cap", hat_tint="7a6248", tilt=0.002),
    "Dev": dict(skin=OLIVE, hair="1f1b24", style="spiky", eyes="brown", wear="bib", top="d9dce4", low="34508a", shoes="4a3226", boot=0.3, scarf="c8342f"),
    "Priya": dict(body="f", skin=BROWN, hair="241a22", style="pony", eyes="amber", wear="shirt", top="d8432f", low="2f3850", bare=0.55, hat="cap", hat_tint="d8432f"),
    "Dr. Okafor": dict(skin=DEEP, hair="1c1719", style="neat", eyes="brown", wear="coat", top="7fb2cc", low="3a4158", over=WHITE, accent="9fc4d6", glasses="1a1a20", stethoscope=True, tie=NAVY),
    "Officer Kim": dict(body="f", skin=PALE, hair="1f1c2a", style="bun", fringe="swept", eyes="grey", wear="uniform", top="26304e", low="24232b", robe="2c3a62", robe_low=0.55, high_collar="26304e", plates="8a8f9c", cape="26304e", lining="7a1f27", cuffs=True, hat="peak", hat_tint="26304e", boot=0.66, boot_tops="35303a", shoes="24232b", strap="24232b", slant=0.12),
    "Marco": dict(skin=TAN, hair="4a2a1c", style="neat", eyes="green", wear="jacket", top="2b2d42", low="b8862e", over="d9a13b", accent="f2f0c8", beard="stache", hat="hard", hat_tint="c8342f", boot=0.6, shoes="26262e", loose=1.18),
    "Ms. Haddad": dict(body="f", skin=TAN, eyes="green", wear="coat", top=CREAM, low="5a4660", over="8a6a9a", hat="hijab", hat_tint="b48ac0", glasses="7a4a2c", hair="3a2a24"),
    "Ines": dict(body="f", skin=PALE, hair="a94b39", style="bun", fringe="straight", eyes="green", wear="dress", top="3f6f63", low="3f6f63", glasses="7a4a2c", bare=0.0, tights="33403c", shoes="5a3526", boot=0.3),
    "Captain Nils": dict(skin="e8b48c", hair="e6e2dc", style="neat", eyes="blue", wear="uniform", top=NAVY, low=WHITE, beard="full", hat="peak", hat_tint=WHITE, band=NAVY),
    "Yuki": dict(body="f", skin=PALE, hair="7ba4bf", style="bob", fringe="straight", full=True, eyes="blue", wear="dress", top="e4dac2", low="3c3038", bare=0.0, skirt="5a3a34", hem=0.50, flare=0.13, collar="e4dac2", lacing="3a2a24", bell="e4dac2", apron="7a5a40", mantle="7a2a2c", mantle_low=1.27, lining="caa877", tights="2a2630", shoes="4a2f22", boot=0.5, boot_tops="6b4530"),
    "Sam": dict(skin=OLIVE, hair="3a2a30", style="spiky", eyes="amber", wear="shirt", top="3f9a62", low="3a4158", apron="f2e6c4", bare=0.5),
    "Big Lou": dict(skin="e8b08c", hair="7a4426", style="ring", eyes="brown", wear="shirt", top=WHITE, low="4a4d63", stout=1.0, apron="d8e2ea", hat="chef", beard="stache", scarf="c8342f", loose=1.12),
    "Zara": dict(body="f", skin=BROWN, hair="b84c78", style="twin", fringe="swept", full=True, eyes="violet", wear="tee", top="24232b", low="2a2630", accent="c79a3e", robe="3a2c50", robe_low=0.66, high_collar="3a2c50", mantle="24232b", mantle_low=1.26, lining="8a2a58", cuffs=True, gem="b84c78", bare=0.0, shoes="2a2028", boot=0.66, boot_tops="5a2a48", strap="7a1f4a"),
    "Hugo": dict(skin="ecc09a", hair="5a4030", style="neat", fringe="parted", eyes="blue", wear="uniform", top="b8432f", low="2f3850", hat="peak", hat_tint="b8432f", beard="stache"),
    "Nadia": dict(body="f", skin=TAN, hair="4a2c2c", style="bob", fringe="swept", eyes="brown", wear="jacket", top=WHITE, low="34406a", over="34406a", skirt="34406a", hem=0.66, flare=0.03, tights="2c2430", trimmed=False),
    "Elena": dict(body="f", skin=PALE, hair="6a4a8a", style="long", fringe="parted", eyes="violet", wear="dress", top="2b2d42", low="2b2d42", bare=0.0, hem=0.42, tights="2b2430", accent=GOLD, scarf="b8862e"),
    "Mayor Abe": dict(skin=DEEP, hair="9a9aa2", style="neat", eyes="amber", wear="coat", top=WHITE, low="26304e", over="26304e", tie="c8342f", tails=0.72, stout=0.35, beard="full"),
    "Grace": dict(body="f", skin=DEEP, hair="221a1c", style="pony", eyes="amber", wear="shirt", top="4a6a9a", low="5a4a3a", vest="ee7a2f", hat="hard", hat_tint="f2c14e", boot=0.45, shoes="6b4a2c", loose=1.12),
    "Kofi": dict(skin=DEEP, hair="1a1618", style="curls", eyes="brown", wear="tee", top="e0a63c", low="3f4a3a", stout=0.15, belt="4a3226", boot=0.4, shoes="4a3226"),
    "Lea": dict(body="f", skin=PALE, hair="c98a55", style="pony", fringe="straight", eyes="green", wear="uniform", top="7fc4c0", low="e8eef0", accent=WHITE, shoes=WHITE),
    "Bea": dict(body="f", skin="ecc09a", hair="8a5a3a", style="braid", fringe="straight", eyes="green", wear="dress", top="e8a04a", low="e8a04a", apron="5a8a4a", hat="scarf", hat_tint="5a8a4a", boot=0.4, shoes="6b3d22"),
    "Omar": dict(skin=OLIVE, hair="1f1a1e", style="curls", eyes="amber", wear="shirt", top="f2c14e", low="34508a", beard="full", bare=0.5, apron="34508a"),
    "Pete": dict(skin=TAN, hair="c8542a", style="spiky", fringe="spiky", eyes="blue", wear="shirt", top="a8432f", low="4a4030", bare=0.45, beard="full", belt="6b3d22", apron="7a5a3a", boot=0.4),
    "Hana": dict(body="f", skin=PALE, hair="2a2030", style="bob", fringe="straight", eyes="red", wear="dress", top="d8708a", low="d8708a", apron=CREAM, tights=WHITE),
    "Jun": dict(skin=PALE, hair="2c2a3a", style="spiky", fringe="swept", eyes="grey", wear="jacket", top="2b2d42", low="4a4d63", over="3f8388", hat="beanie", hat_tint="d8432f", band="b8342a"),
    "Carla": dict(body="f", skin=OLIVE, hair="3a2226", style="bun", fringe="parted", eyes="brown", wear="jacket", top=CREAM, low="8e4637", over="a8503f", skirt="8e4637", hem=0.66, flare=0.03, tights="3a2830", glasses="1a1a20"),
    "Theo": dict(skin="ecc09a", hair="4a3a5a", style="neat", fringe="swept", eyes="violet", wear="jacket", top=WHITE, low="3a3f5a", over="4a5078", tie="d9a13b", glasses="1a1a20"),
    "Mina": dict(body="f", skin=TAN, hair="26324a", style="bob", fringe="swept", eyes="amber", wear="shirt", top=WHITE, low=NAVY, skirt=NAVY, hem=0.70, tie="c8342f", tights="26273a", collar=NAVY, shoes="3a2430"),
    "Felix": dict(skin="e3ac86", hair="cfcac4", style="ring", eyes="blue", wear="jacket", top="d8d2c4", low="4a5568", over="e0a63c", hat="beanie", hat_tint="34508a", beard="full", boot=0.7, shoes="4a5a3a"),
    "Rui": dict(skin=TAN, hair="5a3a5a", style="long", fringe="swept", eyes="green", wear="shirt", top="6f9ac4", low="e6dcc4", scarf="d8432f", hat="scarf", hat_tint="b8432f"),
    "Sofia": dict(body="f", skin=OLIVE, hair="d06a3a", style="pony", fringe="swept", eyes="green", wear="tee", top="3fb0a0", low="2b2d42", shorts=0.62, accent=WHITE, trimmed=True, shoes="f4f0e8"),
    "Ben": dict(skin="ecc09a", hair="2f4a5a", style="spiky", fringe="swept", eyes="blue", wear="jacket", top="d8432f", low="2b3350", over="2a2a34", accent="9aa3b8", boot=0.4),
    "Ada": dict(body="f", skin="ecbf9c", hair="d2cede", style="bun", fringe="parted", eyes="blue", wear="dress", top="8a9ac4", low="8a9ac4", scarf="d8a0b0", hem=0.46, bare=0.0, tights="5a5468", glasses="b8862e"),
    "Noor": dict(body="f", skin=BROWN, eyes="amber", wear="coat", top="f2e6c4", low="3a4a5a", over="3f7f86", hat="hijab", hat_tint="e8a04a", hair="2a1c22"),
    "Leo": dict(skin="d9a882", hair="bdb6b0", style="neat", eyes="green", wear="hoodie", top="5a7a5a", low="5a4a3a", beard="stache", glasses="7a4a2c", stout=0.3, accent=CREAM),
    # The Adventurers' Guild (scripts/dungeon/guild_staff.gd).
    "Maeve": dict(body="f", skin=PALE, hair="b8442f", style="braid", fringe="swept", eyes="green", wear="shirt", top=CREAM, low="4a3226", vest="2c3654", bare=0.45, belt="6b3d22", boot=0.5, shoes="4a3226"),
    "Bram": dict(skin=DEEP, hair="2a2226", style="neat", eyes="amber", wear="tee", top="7a2a2c", low="3a3440", beard="full", stout=0.3, apron="5a3f2c", belt="4a3226", boot=0.45, shoes="33241c"),
}


def file_name(who):
    return who.lower().replace(".", "").replace(" ", "_")


def main():
    FOLDER.mkdir(exist_ok=True)
    base = Base()
    for i, who in enumerate(CAST):
        if len(sys.argv) > 1 and file_name(who) not in sys.argv[1:]:
            continue
        make(base, CAST[who] | {"seed": i}).write(file_name(who), FOLDER)


if __name__ == "__main__":
    main()
