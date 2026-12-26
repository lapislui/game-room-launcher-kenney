"""Paints the drawn-style ground, wall and cloth pictures and the clouds.
Everything is made here in code.

    python3 tools/paint/paint.py [name ...]     needs numpy and pillow

Writes assets/textures/painted/<set>.png, one for each photo set in
assets/textures (it keeps the photo's average colour, so the game's tints
still fit), and assets/sky/clouds.png. All tile without a seam.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PHOTOS = ROOT / "assets/textures"
OUT = PHOTOS / "painted"
N = 512


def base_colour(name):
    c = np.asarray(Image.open(PHOTOS / name / "albedo.jpg").convert("RGB").resize((32, 32), Image.BOX), float).mean((0, 1)) / 255
    grey = c.mean()
    return np.clip(grey + (c - grey) * 1.35, 0, 1)


def noise(rng, cells, n=N):
    """Soft bumps, 0..1, that tile."""
    small = rng.random((cells, cells))
    wrapped = np.tile(small, (3, 3))
    im = Image.fromarray((wrapped * 255).astype(np.uint8)).resize((n * 3, n * 3), Image.BICUBIC)
    a = np.asarray(im, float)[n:2 * n, n:2 * n] / 255
    return (a - a.min()) / (np.ptp(a) + 1e-9)


class Sheet:
    """Tones (1 is the base colour) drawn twice as big, wrapped at the edges."""

    def __init__(self, seed, tone=1.0):
        self.rng = np.random.default_rng(seed)
        self.n = N * 2
        self.im = Image.new("F", (self.n, self.n), tone)
        self.pen = ImageDraw.Draw(self.im)

    def poly(self, points, tone):
        p = np.asarray(points, float) * self.n
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                q = p + [dx * self.n, dy * self.n]
                if q[:, 0].max() < 0 or q[:, 1].max() < 0 or q[:, 0].min() > self.n or q[:, 1].min() > self.n:
                    continue
                self.pen.polygon([tuple(v) for v in q], fill=tone)

    def dab(self, x, y, length, wide, turn, tone):
        """A brush mark: pointed at both ends."""
        t = np.linspace(0, 1, 9)
        w = np.sin(t * np.pi) ** 0.7 * wide / 2
        side = np.concatenate([np.stack([t * length - length / 2, w], 1), np.stack([t * length - length / 2, -w], 1)[::-1]])
        c, s = np.cos(turn), np.sin(turn)
        self.poly(side @ np.array([[c, s], [-s, c]]) + [x, y], tone)

    def dabs(self, count, length, wide, turn, tones, wobble=0.3):
        for _ in range(count):
            self.dab(*self.rng.random(2), length * self.rng.uniform(0.6, 1.3), wide * self.rng.uniform(0.7, 1.2),
                     turn + self.rng.normal(0, wobble), float(self.rng.choice(tones)))

    def tones(self):
        return np.asarray(self.im.resize((N, N), Image.BOX), float)


def blotches(seed, cells, steps):
    """Flat patches: `steps` is [(below, tone), ...]."""
    v = noise(np.random.default_rng(seed), cells) * 0.7 + noise(np.random.default_rng(seed + 1), cells * 2) * 0.3
    out = np.full_like(v, steps[-1][1])
    for limit, tone in reversed(steps[:-1]):
        out = np.where(v < limit, tone, out)
    return sum(np.roll(out, (y, x), (0, 1)) for x in (-1, 0, 1) for y in (-1, 0, 1)) / 9


def rows(seed, down, across, gap, tones, shift=0.5, line=0.62, grain=0):
    """Bricks, tiles, planks: rows of flat pieces with darker lines between."""
    s = Sheet(seed, line)
    for r in range(down):
        off = (r * shift) % 1 / across + (0 if shift != -1 else s.rng.random())
        for c in range(across):
            x0, x1 = c / across + off + gap / 2, (c + 1) / across + off - gap / 2
            y0, y1 = r / down + gap / 2, (r + 1) / down - gap / 2
            tone = float(s.rng.choice(tones))
            s.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], tone)
            hi = (y1 - y0) * 0.10
            s.poly([(x0, y0), (x1, y0), (x1, y0 + hi), (x0, y0 + hi)], tone * 1.07)
            for _ in range(grain):
                y = s.rng.uniform(y0 + hi * 1.5, y1 - hi)
                mid = s.rng.uniform(x0, x1)
                long = min(x1 - x0, s.rng.uniform(0.1, 0.35))
                a, b = max(x0, mid - long / 2), min(x1, mid + long / 2)
                s.dab((a + b) / 2, y, b - a, 0.004, 0, tone * 0.86)
    return s.tones()


def herringbone(seed):
    s = Sheet(seed, 0.6)
    k = 1 / 8  # a plank's width; three long
    for i in range(-4, 12):
        for j in range(-4, 12):
            for flip in (0, 1):
                x, y = (i + j) * k + 0, (j - i) * k
                if not (-0.6 < x < 1.6 and -0.6 < y < 1.6):
                    continue
                w, h = (2 * k, k) if flip == 0 else (k, 2 * k)
                x0, y0 = (x, y) if flip == 0 else (x + 2 * k - k, y + k)
                g = 0.004
                rng = np.random.default_rng((round(x0 / k) % 8) * 31 + (round(y0 / k) % 8) * 7 + flip + seed)
                tone = float(rng.choice([0.92, 1.0, 1.08]))
                s.pen.rectangle([(x0 + g) * s.n, (y0 + g) * s.n, (x0 + w - g) * s.n, (y0 + h - g) * s.n], fill=tone)
    return s.tones()


def grass():
    s = Sheet(3, 1.0)
    s.im = Image.fromarray(np.repeat(np.repeat(blotches(5, 5, [(0.4, 0.94), (0.68, 1.0), (1, 1.06)]), 2, 0), 2, 1).astype(np.float32))
    s.pen = ImageDraw.Draw(s.im)
    for _ in range(110):  # little tufts: three blades from one spot
        x, y = s.rng.random(2)
        tone = float(s.rng.choice([0.82, 0.86, 1.14, 1.18]))
        for lean in (-0.45, 0.0, 0.45):
            turn = -np.pi / 2 + lean
            s.dab(x + np.cos(turn) * 0.014, y + np.sin(turn) * 0.014, 0.032, 0.007, turn, tone)
    return s.tones()


def rock():
    s = Sheet(8, 1.0)
    s.dabs(90, 0.30, 0.07, 0.5, [0.86, 0.93, 1.0, 1.08], 0.25)
    s.dabs(35, 0.16, 0.008, 0.5, [0.62], 0.3)
    return s.tones()


def leaves(seed, dark=0.78):
    s = Sheet(seed, dark)
    for tone in (0.88, 0.98, 1.1):
        s.dabs(420, 0.055, 0.028, 0, [tone], 3)
    return s.tones()


def bark():
    s = Sheet(12, 1.0)
    s.dabs(60, 0.4, 0.05, np.pi / 2, [0.9, 1.08], 0.06)
    s.dabs(50, 0.3, 0.012, np.pi / 2, [0.62], 0.05)
    return s.tones()


def cobbles(seed, down, across, tones, line=0.50):
    """Rounded stones in rows, each a little different."""
    s = Sheet(seed, line)
    for r in range(down):
        for c in range(across):
            x = (c + 0.5 + (r % 2) * 0.5) / across + s.rng.normal(0, 0.05) / across
            y = (r + 0.5) / down + s.rng.normal(0, 0.04) / down
            w, h = s.rng.uniform(0.41, 0.47) / across, s.rng.uniform(0.40, 0.46) / down
            t = np.linspace(0, 2 * np.pi, 12, endpoint=False)
            ring = np.stack([np.sign(np.cos(t)) * np.abs(np.cos(t)) ** 0.6 * w, np.sign(np.sin(t)) * np.abs(np.sin(t)) ** 0.6 * h], 1) * s.rng.uniform(0.92, 1.05, (12, 1))
            tone = float(s.rng.choice(tones))
            s.poly(ring + [x, y], tone * 0.86)
            s.poly(ring * [0.92, 0.84] + [x, y - h * 0.10], tone)
            if s.rng.random() < 0.35:
                s.dab(x - w * 0.2, y - h * 0.5, w * 0.8, h * 0.16, 0, tone * 1.10)
    return s.tones()


def flags(seed, tones, line=0.6):
    """Big paving stones of different widths."""
    s = Sheet(seed, line)
    for r in range(5):
        cuts = np.cumsum(s.rng.uniform(0.7, 1.4, 4))
        cuts = cuts / cuts[-1] + s.rng.random()
        for a, b in zip(np.concatenate([[cuts[-1] - 1], cuts[:-1]]), cuts):
            y0, y1, g = r / 5 + 0.005, (r + 1) / 5 - 0.005, 0.005
            tone, c = float(s.rng.choice(tones)), 0.012
            s.poly([(a + g + c, y0), (b - g - c, y0), (b - g, y0 + c), (b - g, y1 - c), (b - g - c, y1), (a + g + c, y1), (a + g, y1 - c), (a + g, y0 + c)], tone)
            s.dab((a + b) / 2, y0 + 0.02, (b - a) * 0.7, 0.008, 0, tone * 1.08)
            if s.rng.random() < 0.5:
                x = s.rng.uniform(a + 0.05, b - 0.05)
                s.dab(x, s.rng.uniform(y0 + 0.05, y1 - 0.04), 0.09, 0.004, s.rng.uniform(0.3, 1.2), tone * 0.8)
    return s.tones()


def speckled(seed, steps, count, tones, size=0.012):
    s = Sheet(seed)
    s.im = Image.fromarray(np.repeat(np.repeat(blotches(seed, 4, steps), 2, 0), 2, 1).astype(np.float32))
    s.pen = ImageDraw.Draw(s.im)
    s.dabs(count, size, size * 0.7, 0, tones, 3)
    return s.tones()


def cloth(seed, tones=(0.96, 1.0, 1.04)):
    return blotches(seed, 6, [(0.36, tones[0]), (0.66, tones[1]), (1, tones[2])])


PICTURES = {
    "aerial_rocks_02": rock,
    "asphalt_02": lambda: cobbles(21, 12, 9, [0.90, 0.97, 1.0, 1.05, 1.14]),
    "bark_brown_02": bark,
    "beige_wall_001": lambda: cloth(31, (0.98, 1.0, 1.02)),
    "brick_wall_10": lambda: rows(41, 12, 4, 0.010, [0.9, 1.0, 1.0, 1.1], line=0.66),
    "brown_leather": lambda: cloth(33),
    "brown_planks_05": lambda: rows(42, 8, 1, 0.008, [0.92, 1.0, 1.08], shift=0.37, line=0.5, grain=5),
    "coast_sand_01": lambda: speckled(22, [(0.4, 0.96), (0.7, 1.0), (1, 1.04)], 120, [0.88, 1.08], 0.009),
    "concrete_pavement": lambda: flags(43, [0.93, 1.0, 1.0, 1.07]),
    "concrete_tile_facade": lambda: rows(44, 4, 2, 0.006, [0.97, 1.0, 1.03], line=0.75),
    "dark_brick_wall": lambda: rows(45, 12, 4, 0.010, [0.86, 1.0, 1.0, 1.16], line=0.6),
    "dark_wood": lambda: rows(46, 4, 1, 0.003, [0.96, 1.0, 1.05], shift=0.3, line=0.7, grain=8),
    "flamed_black_veneer": lambda: rows(47, 3, 1, 0.002, [0.95, 1.0, 1.06], shift=0.3, line=0.8, grain=7),
    "forest_leaves_02": lambda: leaves(51),
    "grey_roof_tiles": lambda: rows(48, 10, 8, 0.012, [0.88, 1.0, 1.1], line=0.55),
    "herringbone_parquet": lambda: herringbone(9),
    "knitted_fleece": lambda: rows(49, 16, 16, 0.010, [0.97, 1.0, 1.03], line=0.88),
    "laminate_floor_02": lambda: rows(50, 8, 1, 0.005, [0.9, 1.0, 1.08], shift=0.43, line=0.6, grain=6),
    "leafy_grass": grass,
    "metal_plate": lambda: rows(52, 2, 2, 0.006, [0.98, 1.0, 1.03], shift=0, line=0.75),
    "plastered_wall_04": lambda: cloth(34, (0.97, 1.0, 1.02)),
    "rough_linen": lambda: cloth(35, (0.97, 1.0, 1.02)),
    "smoked_walnut_veneer": lambda: rows(53, 3, 1, 0.002, [0.95, 1.0, 1.06], shift=0.3, line=0.75, grain=8),
    "stucco_grey": lambda: cloth(36, (0.95, 1.0, 1.04)),
    "velour_velvet": lambda: cloth(37),
    "white_planks_clean": lambda: rows(54, 8, 1, 0.006, [0.98, 1.0, 1.02], shift=0.41, line=0.72),
    "wool_boucle": lambda: speckled(23, [(0.4, 0.97), (0.7, 1.0), (1, 1.03)], 300, [0.92, 1.05], 0.02),
}


def clouds(wide=2048, high=512):
    """All the way round (x) from the horizon (bottom) up to 60 degrees. Red:
    where there's cloud. Green: how lit it is, in flat steps."""
    rng = np.random.default_rng(17)
    cover = np.zeros((high, wide))
    lit = np.zeros((high, wide))
    ys, xs = np.mgrid[0:high, 0:wide].astype(float)

    def puff(cx, cy, r, floor):
        for off in (-wide, 0, wide):
            x0, x1 = int(max(0, cx + off - r - 2)), int(min(wide, cx + off + r + 2))
            y0, y1 = int(max(0, cy - r - 2)), int(min(high, cy + r + 2))
            if x0 >= x1 or y0 >= y1:
                continue
            dx, dy = (xs[y0:y1, x0:x1] - cx - off) / r, (ys[y0:y1, x0:x1] - cy) / r
            d = np.hypot(dx, dy)
            a = np.clip((1 - d) * r / 1.5, 0, 1) * np.clip((floor - ys[y0:y1, x0:x1]) / 3, 0, 1)
            up = -dy * 0.75 - dx * 0.35  # light from up and to the left
            tone = np.where(up > 0.18, 1.0, np.where(up > -0.35, 0.72, 0.45))
            old = lit[y0:y1, x0:x1]
            lit[y0:y1, x0:x1] = np.where(a > 0.5, tone, old)
            cover[y0:y1, x0:x1] = np.maximum(cover[y0:y1, x0:x1], a)

    def heap(cx, floor, size):
        spots = []
        for _ in range(int(26 + size / 5)):
            t = rng.uniform(-1, 1)
            top = (1 - abs(t) ** 1.6) * size * 0.62
            spots.append((cx + t * size, floor - rng.uniform(0, 1) * top, size * rng.uniform(0.13, 0.27) * (1.15 - abs(t) * 0.6)))
        for spot in sorted(spots, key=lambda s: s[1]):  # the lower ones in front
            puff(*spot, floor)

    for cx in np.arange(0, wide, wide / 9):  # far heaps standing on the horizon
        heap(cx + rng.uniform(-70, 70), high - rng.uniform(6, 26), rng.uniform(90, 190))
    for cx in np.arange(100, wide, wide / 6):
        heap(cx + rng.uniform(-90, 90), high - rng.uniform(190, 330), rng.uniform(60, 120))
    im = np.stack([cover, lit, np.zeros_like(cover)], 2)
    folder = ROOT / "assets/sky"
    folder.mkdir(exist_ok=True)
    Image.fromarray((im * 255).astype(np.uint8)).save(folder / "clouds.png")


def main():
    OUT.mkdir(exist_ok=True)
    wanted = sys.argv[1:] or [*PICTURES, "clouds"]
    for name in wanted:
        if name == "clouds":
            clouds()
            continue
        tones = PICTURES[name]()
        tones = tones / tones.mean()
        c = base_colour(name)
        # Shadows lean blue and lights lean warm, as if painted.
        lean = np.array([0.10, 0.0, -0.12])
        picture = c * tones[..., None] * (1 + (tones[..., None] - 1) * lean)
        Image.fromarray((np.clip(picture, 0, 1) * 255).astype(np.uint8)).save(OUT / (name + ".png"), optimize=True)


if __name__ == "__main__":
    main()
