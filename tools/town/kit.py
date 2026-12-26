"""Shapes for the drawn town: boxes, roofs, tubes and blobs in flat colours,
written as .glb files that all share one small picture of colour swatches.
Metres, y up; the front of everything faces +z here and is turned to -z (as
the game expects) when it's written.
"""
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
FOLDER = ROOT / "assets/models/drawn"
SLOTS = 128

# The first six are glass, side by side: shops/world/interiors.gd makes the
# ground floor's see-through, and night.png lights the ones named here.
GLASS = {"shop": "4b5a68", "shop_shine": "8fa3ad", "pane": "465463", "pane_shine": "879aa5", "dim": "3b4653", "dim_shine": "74868f"}
NAMED = {**GLASS, "lamp": "f0b45a", "crystal": "5fb6cf", "crystal_light": "a9e2ea"}  # these glow too, but aren't see-through
NIGHT = {"lamp": "f0a040", "crystal": "50b8d8", "crystal_light": "90dcec", "shop": "e8a850", "shop_shine": "f6c070", "pane": "f09a3c", "pane_shine": "ffb458"}
_slots = list(GLASS)


def swatch(tint):
    if tint not in _slots:
        _slots.append(tint)
        assert len(_slots) <= SLOTS, "more colours than the picture holds"
    return (_slots.index(tint) + 0.5) / SLOTS


def rgb(text):
    return [int(text[i:i + 2], 16) for i in (0, 2, 4)]


def save_pictures(name="town"):
    day = np.zeros((4, SLOTS, 3), np.uint8)
    night = np.zeros((4, SLOTS, 3), np.uint8)
    for i, tint in enumerate(_slots):
        day[:, i] = rgb(NAMED.get(tint, tint))
        if tint in NIGHT:
            night[:, i] = rgb(NIGHT[tint])
    Image.fromarray(day).save(FOLDER / (name + ".png"))
    if name == "town":
        Image.fromarray(night).save(FOLDER / "town_night.png")


class Model:
    def __init__(self):
        self.points, self.normals, self.us, self.faces = [], [], [], []
        self.count = 0
        self.place = np.eye(4)

    def at(self, x=0.0, y=0.0, z=0.0, turn=0.0):
        """Everything after this is put here, turned about y (radians)."""
        c, s = np.cos(turn), np.sin(turn)
        self.place = np.array([[c, 0, s, x], [0, 1, 0, y], [-s, 0, c, z], [0, 0, 0, 1.0]])
        return self

    def _add(self, points, normals, faces, tint):
        p = np.asarray(points, float) @ self.place[:3, :3].T + self.place[:3, 3]
        n = np.asarray(normals, float) @ self.place[:3, :3].T
        self.points.append(p)
        self.normals.append(n)
        self.us.append(np.full(len(p), swatch(tint)))
        self.faces.append(np.asarray(faces, int) + self.count)
        self.count += len(p)

    def poly(self, points, tint):
        """A flat shape with corners anticlockwise from outside."""
        p = np.asarray(points, float)
        n = np.zeros(3)
        for i in range(len(p)):
            n += np.cross(p[i], p[(i + 1) % len(p)])
        n /= max(np.linalg.norm(n), 1e-9)
        self._add(p, [n] * len(p), [(0, i, i + 1) for i in range(1, len(p) - 1)], tint)

    def box(self, x, y, z, w, h, d, tint, skip="", top=None):
        """Middle of its bottom at x, y, z. skip: faces not needed (l r b t f k: k is the back)."""
        a, b = x - w / 2, x + w / 2
        c, e = y, y + h
        f, g = z - d / 2, z + d / 2
        sides = {
            "f": [(a, c, g), (b, c, g), (b, e, g), (a, e, g)], "k": [(b, c, f), (a, c, f), (a, e, f), (b, e, f)],
            "l": [(a, c, f), (a, c, g), (a, e, g), (a, e, f)], "r": [(b, c, g), (b, c, f), (b, e, f), (b, e, g)],
            "t": [(a, e, g), (b, e, g), (b, e, f), (a, e, f)], "b": [(a, c, f), (b, c, f), (b, c, g), (a, c, g)]}
        for key, corners in sides.items():
            if key not in skip:
                self.poly(corners, top if key == "t" and top else tint)

    def sweep(self, outline, x0, x1, tint, ends=None):
        """A side view (z, y), anticlockwise seen from +x's far side, pulled along x."""
        o = np.asarray(outline, float)
        area = sum(o[i][0] * o[(i + 1) % len(o)][1] - o[(i + 1) % len(o)][0] * o[i][1] for i in range(len(o)))
        if area < 0:
            o = o[::-1]
        for i in range(len(o)):
            (z0, y0), (z1, y1) = o[i], o[(i + 1) % len(o)]
            self.poly([(x1, y0, z0), (x0, y0, z0), (x0, y1, z1), (x1, y1, z1)][::-1], tint)
        self.poly([(x1, y, z) for z, y in o][::-1], ends or tint)
        self.poly([(x0, y, z) for z, y in o], ends or tint)

    def beam(self, a, b, z, wide, tint, deep=0.09):
        """A straight timber on a wall facing +z, from (x, y) to (x, y)."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        along = (b - a) / np.linalg.norm(b - a)
        side = np.array([-along[1], along[0]]) * wide / 2
        c = [a - side, b - side, b + side, a + side]
        self.poly([(x, y, z + deep) for x, y in c], tint)
        for p, q in ((c[0], c[1]), (c[2], c[3])):
            self.poly([(*p, z), (*q, z), (*q, z + deep), (*p, z + deep)], tint)

    def tube(self, a, b, r0, r1, tint, sides=8, caps=True):
        a, b = np.asarray(a, float), np.asarray(b, float)
        along = (b - a) / np.linalg.norm(b - a)
        side = np.cross(along, (0, 0, 1) if abs(along[2]) < 0.9 else (1, 0, 0))
        side /= np.linalg.norm(side)
        up = np.cross(along, side)
        t = np.arange(sides) / sides * 2 * np.pi
        ring = np.cos(t)[:, None] * side + np.sin(t)[:, None] * up
        faces = []
        for i in range(sides):
            j = (i + 1) % sides
            faces += [(i, j, sides + j), (i, sides + j, sides + i)]
        self._add(np.concatenate([a + ring * r0, b + ring * r1]), np.concatenate([ring, ring]), faces, tint)
        if caps:
            for middle, r, way in ((a, r0, -1), (b, r1, 1)):
                if r > 0.001:
                    self._add(middle + ring * r, [along * way] * sides, [(0, i, i + 1)[::way] for i in range(1, sides - 1)], tint)

    def lathe(self, stops, tint, sides=12, x=0.0, z=0.0):
        """Turned round y: stops are (radius, height)."""
        t = np.arange(sides) / sides * 2 * np.pi
        spin = np.stack([np.sin(t), np.zeros(sides), np.cos(t)], 1)
        s = np.asarray(stops, float)
        points, normals, faces = [], [], []
        for k in range(len(s)):
            d = s[min(k + 1, len(s) - 1)] - s[max(k - 1, 0)]
            n = spin * d[1] + np.array([0, -d[0], 0])
            points.append(spin * s[k][0] + (x, s[k][1], z))
            normals.append(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9))
        for k in range(len(s) - 1):
            for i in range(sides):
                j = (i + 1) % sides
                a, b = k * sides, (k + 1) * sides
                faces += [(a + i, a + j, b + j), (a + i, b + j, b + i)]
        self._add(np.concatenate(points), np.concatenate(normals), faces, tint)

    def blob(self, x, y, z, r, tint, tall=1.0, bumps=0.0, seed=0, rows=7, cols=11):
        """A round lump, for leaves."""
        rng = np.random.default_rng(seed)
        ways = rng.normal(size=(9, 3))
        ways /= np.linalg.norm(ways, axis=1, keepdims=True)
        v, u = np.meshgrid(np.linspace(0, np.pi, rows), np.arange(cols) / cols * 2 * np.pi, indexing="ij")
        n = np.stack([np.sin(v) * np.sin(u), -np.cos(v), np.sin(v) * np.cos(u)], 2).reshape(-1, 3)
        grow = 1 + bumps * np.max(np.clip(n @ ways.T, 0, 1) ** 6, axis=1)
        p = n * grow[:, None] * r * (1, tall, 1) + (x, y, z)
        faces = []
        for i in range(rows - 1):
            for j in range(cols):
                k = (j + 1) % cols
                a, b = i * cols, (i + 1) * cols
                if i > 0:
                    faces.append((a + j, a + k, b + k))
                if i < rows - 2:
                    faces.append((a + j, b + k, b + j))
        self._add(p, n, faces, tint)

    def shell(self, rings, tint, closed=True, smooth=True):
        """Skin over a stack of rings, bottom to top, anticlockwise seen from above.
        tint: a colour, or a function of (row, column) for painting single faces."""
        r = np.asarray(rings, float)
        rows, cols = r.shape[:2]
        across = cols if closed else cols - 1
        normals = np.zeros_like(r)
        flat = {}
        for i in range(rows - 1):
            for j in range(across):
                k = (j + 1) % cols
                n = np.cross(r[i, k] - r[i, j], r[i + 1, j] - r[i, j]) + np.cross(r[i + 1, j] - r[i + 1, k], r[i, k] - r[i + 1, k])
                flat[i, j] = n
                for a, b in ((i, j), (i, k), (i + 1, j), (i + 1, k)):
                    normals[a, b] += n
        normals /= np.maximum(np.linalg.norm(normals, axis=2, keepdims=True), 1e-9)
        for (i, j), n in flat.items():
            k = (j + 1) % cols
            size = np.linalg.norm(n)
            if size < 1e-9:
                continue
            c = tint(i, j) if callable(tint) else tint
            if c is None:
                continue
            spots = ((i, j), (i, k), (i + 1, k), (i + 1, j))
            self._add([r[a] for a in spots], [normals[a] if smooth else n / size for a in spots], [(0, 1, 2), (0, 2, 3)], c)

    def write(self, path, shrink=1.0, turned=True):
        """shrink: how many metres one unit in the file is."""
        return write_parts(path, [(Path(path).stem, self, (0, 0, 0))], shrink, turned)


def write_parts(path, parts, shrink=1.0, turned=True, picture="town.png"):
    """One file of several models, each a node of its own: [(name, Model, where)]."""
    path = FOLDER / path
    path.parent.mkdir(parents=True, exist_ok=True)
    up = "../" * (len(path.relative_to(FOLDER).parts) - 1)
    doc = {
        "asset": {"version": "2.0", "generator": "tools/town"}, "scene": 0, "scenes": [{"nodes": list(range(len(parts)))}],
        "nodes": [], "meshes": [],
        "materials": [{"name": "town", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 1}}],
        "textures": [{"source": 0, "sampler": 0}], "samplers": [{"magFilter": 9728, "minFilter": 9728}],
        "images": [{"uri": up + picture}], "accessors": [], "bufferViews": []}
    data, total, lows, highs = b"", 0, [], []
    for k, (name, model, where) in enumerate(parts):
        p = np.concatenate(model.points) / shrink
        n = np.concatenate(model.normals)
        if turned:
            p, n = p * (-1, 1, -1), n * (-1, 1, -1)
        f = np.concatenate(model.faces)
        uv = np.stack([np.concatenate(model.us), np.full(len(p), 0.5)], 1)
        first = len(doc["accessors"])
        for a, (values, kind, code) in enumerate(((p, "VEC3", "<f4"), (n, "VEC3", "<f4"), (uv, "VEC2", "<f4"), (f, "SCALAR", "<u4"))):
            raw = values.astype(code).tobytes()
            doc["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": len(raw), "target": 34963 if a == 3 else 34962})
            data += raw
            about = {"bufferView": first + a, "componentType": 5125 if a == 3 else 5126, "count": values.size if a == 3 else len(values), "type": kind}
            if a == 0:
                about |= {"min": p.min(0).tolist(), "max": p.max(0).tolist()}
            doc["accessors"].append(about)
        doc["meshes"].append({"name": name, "primitives": [{"attributes": {"POSITION": first, "NORMAL": first + 1, "TEXCOORD_0": first + 2}, "indices": first + 3, "material": 0}]})
        node = {"mesh": k, "name": name}
        if any(where):
            node["translation"] = [float(x) for x in where]
        doc["nodes"].append(node)
        total += len(f)
        lows.append(p.min(0) + where)
        highs.append(p.max(0) + where)
    doc["buffers"] = [{"byteLength": len(data)}]
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(data)) + struct.pack("<II", len(text), 0x4E4F534A)
                     + text + struct.pack("<II", len(data), 0x004E4942) + data)
    return total, (np.min(lows, 0) * shrink).round(2), (np.max(highs, 0) * shrink).round(2)
