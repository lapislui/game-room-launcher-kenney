"""Makes the lifelike trees of the High look, all from code (no downloads):
leaf and needle pictures, and six trees as glTF, each as tall and wide as the
drawn tree it stands in for (Nature.MODELS).
  python3 tools/nature/trees.py        needs numpy and Pillow"""
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2] / "assets"
BIG = 2048  # drawn this big, kept at OUT
OUT = 512


# ---------------------------------------------------------------- pictures

def leaf(colour, height, at, way, long, wide, tint, rng):
    """One pointed leaf with its veins; height gets its bulge."""
    side = np.array([-way[1], way[0]])
    t = np.linspace(0, 1, 26)
    half = wide * np.sin(np.pi * t ** 0.8) ** 0.85 * (1 - 0.25 * t)
    jag = 1 + 0.07 * np.sin(t * 60 + rng.uniform(0, 6))
    bend = side * (0.10 * long * np.sin(t * 2.4))[:, None] * rng.uniform(-1, 1)
    mid = at + way * (t * long)[:, None] + bend
    left, right = mid + side * (half * jag)[:, None], mid - side * (half * jag)[:, None]
    draw, bump = ImageDraw.Draw(colour), ImageDraw.Draw(height)
    base = np.array(tint, float)
    for edge, shade, lift in ((left, 1.10, 150), (right, 0.90, 105)):  # each half catches the light its own way
        shape = [tuple(p) for p in mid] + [tuple(p) for p in edge[::-1]]
        draw.polygon(shape, fill=tuple(np.clip(base * shade, 0, 255).astype(int)) + (255,))
        bump.polygon(shape, fill=lift)
    pale = tuple(np.clip(base * 1.32 + 10, 0, 255).astype(int)) + (255,)
    for k in range(3, 23, 3):  # veins, slanting to the tip
        for edge in (left, right):
            draw.line([tuple(mid[k]), tuple(mid[k] + (edge[min(k + 3, 25)] - mid[k]) * 0.85)], fill=pale, width=3)
    draw.line([tuple(p) for p in mid], fill=pale, width=7)
    bump.line([tuple(p) for p in mid], fill=60, width=9)


def spread_out(values, r):
    """A box blur."""
    for axis in (0, 1):
        run = np.cumsum(np.pad(values, [(r + 1, r) if a == axis else (0, 0) for a in (0, 1)], mode="edge"), axis=axis)
        high, low = np.take(run, range(2 * r + 1, run.shape[axis]), axis), np.take(run, range(0, run.shape[axis] - 2 * r - 1), axis)
        values = (high - low) / (2 * r + 1)
    return values


def finish(name, colour, height, seed):
    """Blotches, colour bled out under the edges, and a normal map."""
    rng = np.random.default_rng(seed)
    pic = np.asarray(colour.resize((OUT, OUT), Image.LANCZOS)).astype(float)
    blot = Image.fromarray(rng.integers(0, 255, (24, 24), dtype=np.uint8)).resize((OUT, OUT), Image.BICUBIC)
    pic[..., :3] *= (0.86 + 0.28 * np.asarray(blot)[..., None] / 255.0)
    alpha = pic[..., 3]
    fill = pic[..., :3] * (alpha > 128)[..., None]
    weight = (alpha > 128).astype(float)
    for r in (2, 4, 8, 16, 32, 64):  # or mipmaps pull black in round the leaves
        soft = np.stack([spread_out(fill[..., c], r) for c in range(3)], -1)
        w = spread_out(weight, r)
        new = (weight == 0) & (w > 1e-4)
        fill[new] = soft[new] / w[new][:, None]
        weight[new] = 1
    out = np.dstack([np.clip(fill, 0, 255), alpha]).astype(np.uint8)
    folder = ROOT / "textures" / name
    folder.mkdir(parents=True, exist_ok=True)
    Image.fromarray(out).save(folder / "albedo.png", optimize=True)
    h = np.asarray(height.resize((OUT, OUT), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.2))).astype(float) / 255.0
    dy, dx = np.gradient(h)
    n = np.dstack([-dx * 7, dy * 7, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(folder / "normal.png", optimize=True)


def broad_picture():
    rng = np.random.default_rng(4)
    colour, height = Image.new("RGBA", (BIG, BIG), (70, 92, 40, 0)), Image.new("L", (BIG, BIG), 30)
    greens = [(74, 104, 40), (88, 118, 46), (62, 92, 36), (104, 126, 52), (80, 98, 38)]
    twigs = [((1024, 2030), (0, -1), 1650), ((1024, 1500), (-0.80, -0.6), 900), ((1024, 1330), (0.82, -0.57), 900), ((1024, 950), (-0.62, -0.78), 640), ((1024, 900), (0.66, -0.75), 600)]
    draw = ImageDraw.Draw(colour)
    leaves = []
    for start, way, long in twigs:
        start, way = np.array(start, float), np.array(way) / np.linalg.norm(way)
        side = np.array([-way[1], way[0]])
        draw.line([tuple(start), tuple(start + way * long)], fill=(82, 62, 44, 255), width=15)
        n = int(long / 88)
        for k in range(2, n + 1):
            at = start + way * long * k / n
            flip = 1 if k % 2 else -1
            turn = way * rng.uniform(0.35, 0.8) + side * flip * rng.uniform(0.6, 1.0)
            if k == n:
                turn = way
            leaves.append((at, turn / np.linalg.norm(turn), rng.uniform(250, 340), rng.uniform(62, 86)))
    rng.shuffle(leaves)
    for at, way, long, wide in leaves:
        end = at + way * long
        if end.min() > 20 and end.max() < BIG - 20:
            leaf(colour, height, at, way, long, wide, np.array(greens[rng.integers(5)]) * rng.uniform(0.85, 1.12), rng)
    finish("leaves_broad", colour, height, 1)


def needle_picture():
    rng = np.random.default_rng(9)
    colour, height = Image.new("RGBA", (BIG, BIG), (44, 66, 44, 0)), Image.new("L", (BIG, BIG), 40)
    draw, bump = ImageDraw.Draw(colour), ImageDraw.Draw(height)
    twigs = [((1024, 2040), (0, -1), 1960)]
    for k in range(9):
        y = 1800 - k * 185
        for flip in (-1, 1):
            twigs.append(((1024, y + flip * 40), (flip * 0.85, -0.62), (1000 - k * 88) * rng.uniform(0.85, 1.0)))
    for start, way, long in twigs:
        start, way = np.array(start, float), np.array(way) / np.linalg.norm(way)
        side = np.array([-way[1], way[0]])
        draw.line([tuple(start), tuple(start + way * long)], fill=(78, 58, 42, 255), width=13)
        for k in range(int(long / 7)):
            at = start + way * (k * 7 + 30)
            flip = 1 if k % 2 else -1
            turn = way * rng.uniform(0.5, 1.0) + side * flip * rng.uniform(0.5, 1.0)
            end = at + turn / np.linalg.norm(turn) * rng.uniform(95, 135) * (1 - 0.35 * k * 7 / long)
            tint = np.array([(46, 74, 44), (56, 88, 50), (38, 64, 42), (70, 98, 54)][rng.integers(4)]) * rng.uniform(0.85, 1.15)
            draw.line([tuple(at), tuple(end)], fill=tuple(tint.astype(int)) + (255,), width=9)
            bump.line([tuple(at), tuple(end)], fill=int(rng.uniform(90, 220)), width=8)
    finish("leaves_needle", colour, height, 2)


# ---------------------------------------------------------------- shapes

class Part:
    def __init__(self):
        self.p, self.n, self.uv, self.i = [], [], [], []

    def tube(self, points, radii, sides, along=0.0):
        """A bent, tapering limb. The bark goes round it at its real size."""
        first, points = len(self.p), np.array(points, float)
        lean = np.gradient(points, axis=0)
        lean /= np.linalg.norm(lean, axis=1)[:, None]
        ref = np.array([1.0, 0, 0]) if abs(lean[0][0]) < 0.8 else np.array([0, 0, 1.0])
        turns = max(1, round(radii[0] * 6.28 / 0.5))
        for k, (at, way, r) in enumerate(zip(points, lean, radii)):
            a = np.cross(way, ref)
            a /= np.linalg.norm(a)
            b = np.cross(way, a)
            along += np.linalg.norm(at - points[k - 1]) if k else 0
            for s in range(sides + 1):
                t = s / sides * 2 * np.pi
                out = a * np.cos(t) + b * np.sin(t)
                self.p.append(at + out * r)
                self.n.append(out)
                self.uv.append((s / sides * turns, along))
        ring = sides + 1
        for k in range(len(points) - 1):
            for s in range(sides):
                q = first + k * ring + s
                self.i += [q, q + 1, q + ring, q + 1, q + ring + 1, q + ring]

    def card(self, at, way, face, long, wide, middle, droop=0.0):
        """A spray of leaves from `at` along `way`, lit like the crown it's part of."""
        way = way / np.linalg.norm(way)
        side = np.cross(way, face)
        side /= np.linalg.norm(side)
        first = len(self.p)
        for t in (0.0, 0.5, 1.0):
            spine = at + way * long * t - np.array([0, droop * long * t * t, 0])
            for s in (-1, 1):
                p = spine + side * wide * 0.5 * s
                out = p - middle
                out = out / (np.linalg.norm(out) + 1e-6) + np.array([0, 0.35, 0])
                self.p.append(p)
                self.n.append(out / np.linalg.norm(out))
                self.uv.append(((s + 1) / 2, 1 - t))
        for k in (0, 2):
            q = first + k
            self.i += [q, q + 1, q + 2, q + 1, q + 3, q + 2]


def unit(v):
    return v / np.linalg.norm(v)


def limb(start, way, long, r, rng, wander, lift, n=5):
    points, radii, at, way = [np.array(start, float)], [r], np.array(start, float), unit(np.array(way, float))
    for k in range(1, n + 1):
        way = unit(way + rng.normal(size=3) * wander + np.array([0, lift, 0]))
        at = at + way * long / n
        points.append(at)
        radii.append(r * (1 - 0.72 * k / n))
    return points, radii


def broadleaf(tall, wide, seed, start, spread):
    """start: where the crown begins (share of the height). spread: how flat the boughs lie."""
    rng = np.random.default_rng(seed)
    bark, leaves = Part(), Part()
    trunk, tr = limb((0, -0.15, 0), (rng.normal() * 0.05, 1, rng.normal() * 0.05), tall * 0.86, tall * 0.034, rng, 0.07, 0.10, 9)
    tr[0] *= 1.7  # roots flare
    tr[1] *= 1.05
    bark.tube(trunk, tr, 9)
    trunk = np.array(trunk)
    middle = np.array([0, tall * (start + 1) * 0.5, 0])
    tips = []
    boughs = 11
    crown = np.array([wide * 0.46, tall * (1.0 - start) * 0.47, wide * 0.46])

    def inside(points):  # a rounded crown: whatever reaches out of it is drawn back in
        out = []
        for p in points:
            far = np.linalg.norm((p - middle) / crown)
            lump = 1.0 + 0.13 * np.sin(p[0] * 2.7 + seed) * np.cos(p[2] * 2.3 + p[1] * 1.9)
            out.append(middle + (p - middle) * lump / far if far > lump else p)
        return out

    for b in range(boughs):
        t = start + (0.93 - start) * b / (boughs - 1)
        k = min(t / 0.86 * 9, 8.6)
        at = trunk[int(k)] + (trunk[int(k) + 1] - trunk[int(k)]) * (k % 1)
        turn = b * 2.4 + rng.uniform(-0.4, 0.4)
        share = (t - start) / (1 - start)
        reach = wide * 0.5 * np.sin(np.pi * (0.22 + 0.73 * share)) * rng.uniform(0.85, 1.1)
        way = np.array([np.sin(turn), spread + share * 0.8, np.cos(turn)])
        points, radii = limb(at, way, reach, tall * 0.012 * (1.25 - share), rng, 0.16, 0.07)
        points = inside(points)
        bark.tube(points, radii, 6)
        for k in range(1, 6):
            tips.append((points[k], way, 1.0))
            for _ in range(2):
                off = unit(way + rng.normal(size=3) * 0.9)
                twig, r2 = limb(points[k], off, reach * rng.uniform(0.25, 0.45), radii[k] * 0.6 + 0.004, rng, 0.2, 0.05, 3)
                twig = inside(twig)
                if k % 2:
                    bark.tube(twig, r2, 4)
                tips += [(twig[2], off, 0.9), (twig[3], off, 1.0)]
    tips += [(trunk[-1], np.array([rng.normal(), 1.5, rng.normal()]), 1.0) for _ in range(7)]
    size = tall * 0.155
    for at, way, much in tips:
        for _ in range(3):
            v = unit(unit(way) * 0.5 + unit(at - middle + 1e-3) * 0.6 + rng.normal(size=3) * 0.6)
            long = size * much * rng.uniform(0.8, 1.2)
            leaves.card(at - v * long * 0.15, v, unit(rng.normal(size=3) + np.array([0, 0.8, 0])), long, long, middle, rng.uniform(0.1, 0.4))
    return bark, leaves


def pine(tall, wide, seed, start, rows, tip=0.12):
    rng = np.random.default_rng(seed)
    bark, needles = Part(), Part()
    trunk, tr = limb((0, -0.15, 0), (0, 1, 0), tall * 1.0, tall * 0.021, rng, 0.012, 0.1, 9)
    tr[0] *= 1.5
    bark.tube(trunk, tr, 8)
    trunk = np.array(trunk)
    count = rows * 8
    for b in range(count):  # up in a spiral, unevenly: whorls look like a comb
        share = np.clip(b / (count - 1) + rng.normal() * 0.022, 0, 1)
        y = start + (0.96 - start) * share ** 0.9
        k = min(y * 9, 8.95)
        at = trunk[int(k)] + (trunk[int(k) + 1] - trunk[int(k)]) * (k % 1)
        long = wide * 0.5 * ((1 - share) ** 0.85 * (1 - tip) + tip) * rng.uniform(0.66, 1.15)
        turn = b * 2.4 + rng.uniform(-0.3, 0.3)
        way = np.array([np.sin(turn), -0.12 + share * 0.75 + rng.uniform(-0.12, 0.12), np.cos(turn)])
        if share < 0.7:
            bark.tube(*limb(at, way - np.array([0, 0.12, 0]), long * 0.75, tall * 0.0045, rng, 0.03, 0.02, 3), 3)
        side = np.array([np.cos(turn), 0, -np.sin(turn)])
        middle = np.array([0, at[1] - tall * 0.1, 0])
        droop = 0.42 - share * 0.3
        for roll in (-0.75, 0.75):  # two sprays, tilted like a roof
            needles.card(at, way, unit(np.array([0, 1.0, 0]) + side * roll), long * 1.1, long * 0.85 + 0.15, middle, droop)
        for _ in range(2):  # and hanging ones that fill the gaps between
            out = at + unit(way) * long * rng.uniform(0.25, 0.6)
            needles.card(out, way * 0.7 + side * rng.uniform(-0.6, 0.6) - np.array([0, 0.45, 0]), side + np.array([0, rng.uniform(0, 0.5), 0]), long * 0.55 + 0.1, long * 0.45 + 0.1, middle, 0.3)
    for b in range(4):
        turn = b * np.pi / 2
        needles.card(trunk[-1] - np.array([0, tall * 0.07, 0]), np.array([np.sin(turn) * 0.25, 1, np.cos(turn) * 0.25]), np.array([np.sin(turn), 0, np.cos(turn)]), tall * 0.10, tall * 0.05, trunk[-1] - np.array([0, 1.0, 0]))
    return bark, needles


def bush(tall, wide, seed):
    """Stems from one foot, leaves all the way down."""
    rng = np.random.default_rng(seed)
    bark, leaves = Part(), Part()
    middle = np.array([0, tall * 0.25, 0])
    for b in range(15):
        turn, lean = b * 2.4, 0.15 + 1.25 * (b / 14)
        way = np.array([np.sin(turn) * lean, 1.0, np.cos(turn) * lean])
        points, radii = limb((0, -0.02, 0), way, tall * rng.uniform(0.75, 0.95) * (1 + lean * 0.12), tall * 0.02, rng, 0.12, 0.02, 4)
        bark.tube(points, radii, 4)
        for k in range(1, 5):
            for _ in range(5):
                v = unit(unit(way) * 0.5 + rng.normal(size=3) * 0.7 + np.array([0, 0.2, 0]))
                long = tall * rng.uniform(0.28, 0.42)
                leaves.card(points[k] - v * long * 0.2, v, unit(rng.normal(size=3) + np.array([0, 0.8, 0])), long, long, middle, rng.uniform(0.1, 0.4))
    return bark, leaves


def write(name, parts, tall, wide):
    """A glb with one mesh: a surface per part, named after its material. Fitted to height and width."""
    points = np.concatenate([np.array(p.p) for _, p in parts])
    top, across = points[:, 1].max(), np.abs(points[:, [0, 2]]).max(axis=0).max() * 2
    fit = np.array([wide / across, tall / top, wide / across])
    blob, views, access, prims, mats = b"", [], [], [], []
    def add(data, kind, comp, target, ends=False):
        nonlocal blob
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        item = {"bufferView": len(views) - 1, "componentType": comp, "count": len(data), "type": kind}
        if ends:
            item |= {"min": data.min(axis=0).tolist(), "max": data.max(axis=0).tolist()}
        access.append(item)
        blob += data.tobytes() + b"\0" * (-data.nbytes % 4)
        return len(access) - 1
    faces = 0
    for material, p in parts:
        n = np.array(p.n) / fit
        n /= np.linalg.norm(n, axis=1)[:, None]
        faces += len(p.i) // 3
        prims.append({"attributes": {"POSITION": add((np.array(p.p) * fit).astype("<f4"), "VEC3", 5126, 34962, True), "NORMAL": add(n.astype("<f4"), "VEC3", 5126, 34962),
            "TEXCOORD_0": add(np.array(p.uv).astype("<f4"), "VEC2", 5126, 34962)}, "indices": add(np.array(p.i).astype("<u4"), "SCALAR", 5125, 34963), "material": len(mats)})
        mats.append({"name": material, "doubleSided": material != "bark"})
    doc = {"asset": {"version": "2.0", "generator": "tools/nature/trees.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": name}],
        "meshes": [{"name": name, "primitives": prims}], "materials": mats, "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path = ROOT / "models/real/trees" / f"{name}.glb"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    print(f"{name}: {faces} triangles, {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    broad_picture()
    needle_picture()
    # name: tall and wide in metres, a little fuller than the drawn ones
    for name, tall, wide, seed, start, spread in (("tree_oak", 5.2, 3.5, 3, 0.30, 0.45), ("tree_default", 5.6, 3.0, 8, 0.32, 0.75), ("tree_detailed", 5.0, 3.6, 15, 0.28, 0.35)):
        bark, leaves = broadleaf(tall, wide, seed, start, spread)
        write(name, [("bark", bark), ("broad", leaves)], tall, wide)
    write("bush", [("bark", (b := bush(0.42, 0.66, 11))[0]), ("broad", b[1])], 0.42, 0.66)
    for name, tall, wide, seed, start, rows in (("tree_pineTallA", 6.2, 2.5, 5, 0.12, 13), ("tree_pineTallB", 7.0, 2.6, 6, 0.10, 15), ("tree_pineRoundA", 5.4, 3.0, 7, 0.08, 11)):
        bark, needles = pine(tall, wide, seed, start, rows)
        write(name, [("bark", bark), ("needle", needles)], tall, wide)
