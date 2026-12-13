"""Original G001 miniature windmill. No input bitmaps or network dependencies.

Run python -B g001_mill_motion.py <asset-dir> [<second-asset-dir> ...]
The tower is painted in orthographic relief. Its curved shingle courses and
wooden rails follow a common projected arc. The four canvas wings rotate
around (146, 140); keep that point in sync with g001_opening_motion.gd.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SIZE = (288, 352)
HUB = (146, 140)
SS = 3
W, H = (d * SS for d in SIZE)


def rgb(color):
    if not isinstance(color, str):
        return np.asarray(color, dtype=float)
    return np.array(list(bytes.fromhex(color)), dtype=float)


def tint(c, amount):
    return np.clip(rgb(c) + np.asarray(amount)[..., None], 0, 255).astype(np.uint8)


def arc(x, y, w, h, a=-math.pi / 2, b=math.pi / 2, count=22):
    return [(x + w * math.sin(t), y + h * math.cos(t))
            for t in np.linspace(a, b, count + 1)]


def lit(c, x0, r, amount=34):
    """Diffuse light from upper left; a little bounced light on the right."""
    def paint(x, y):
        u = np.clip((x - x0) / r, -1, 1)
        face = np.sqrt(1 - u ** 2) * 0.84 - 0.53 * u
        return tint(c, amount * (face - 0.55) + 4 * np.maximum(u, 0) ** 10)
    return paint


class Plate:
    def __init__(self, seed):
        self.img = Image.new("RGBA", (W, H))
        self.rng = np.random.default_rng(seed)

    def brush(self, pts, paint, width=0, opacity=255, oval=False):
        # Work in local patches so fine woodgrain and directional light do
        # not require high-resolution canvases for each individual shingle.
        pts = [(round(x * SS), round(y * SS)) for x, y in pts]
        pad = math.ceil(width * SS / 2) + 1
        xs, ys = zip(*pts)
        x0, y0 = min(xs) - pad, min(ys) - pad
        x1, y1 = max(xs) + pad + 1, max(ys) + pad + 1
        size = (x1 - x0, y1 - y0)
        mask = Image.new("L", size)
        d = ImageDraw.Draw(mask)
        rel = [(x - x0, y - y0) for x, y in pts]
        if oval:
            d.ellipse(rel, fill=opacity)
        elif width:
            d.line(rel, fill=opacity, width=max(1, round(width * SS)), joint="curve")
        else:
            d.polygon(rel, fill=opacity)
        if callable(paint):
            y, x = np.mgrid[y0:y1, x0:x1] / SS
            patch = Image.fromarray(paint(x, y))
        else:
            patch = Image.new("RGB", size, tuple(np.uint8(rgb(paint))))
        patch.putalpha(mask)
        self.img.alpha_composite(patch, (x0, y0))

    def oval(self, x, y, w, h, paint, opacity=255):
        self.brush([(x - w, y - h), (x + w, y + h)], paint, opacity=opacity, oval=True)

    def bead(self, x, y, w, h, paint):
        def shade(px, py):
            u, v = (px - x) / w, (py - y) / h
            normal = np.sqrt(np.maximum(0, 1 - u*u - v*v))
            return tint(paint, 48 * (normal * .64 - u * .4 - v * .65 - .43))
        self.oval(x, y, w, h, shade)

    def shadow(self, x, y, w, h, opacity):
        for i in range(1, 23):
            self.oval(x, y, w * (i / 22) ** .52, h * (i / 22) ** .56,
                      "413a28", int(opacity * (1 - i / 23)))

    def band(self, x, y, r, drop, height, c, flare=0):
        self.brush(arc(x, y, r, drop) + arc(x, y + height, r + flare, drop)[::-1],
                   lit(c, x, r))
        self.brush(arc(x, y, r, drop), "ffedbd", 1.5, 134)
        self.brush(arc(x, y + height, r + flare, drop), "60462e", 1.7, 125)

    def finish(self):
        # Watercolour paper grain in the sprite itself, no external textures.
        rgba = np.array(self.img.resize(SIZE, Image.Resampling.LANCZOS))
        tooth = self.rng.normal(0, 8.5, (SIZE[1], SIZE[0]))
        for pitch, amplitude in ((8, 2.4), (3, 3.0)):
            grain = self.rng.normal(0, amplitude, (SIZE[1] // pitch, SIZE[0] // pitch))
            tooth += np.asarray(Image.fromarray(grain.astype("f")).resize(SIZE, Image.Resampling.BICUBIC))
        rgba[:, :, :3] = np.clip(rgba[:, :, :3] + tooth[:, :, None], 0, 255)
        rgba[rgba[:, :, 3] == 0] = 0
        return Image.fromarray(rgba)


def roof(p):
    cx = HUB[0]
    # Underside, exposed beam ends, carved eave.
    p.oval(cx, 121, 75, 22, lit("886045", cx, 74))
    for a in np.linspace(-1.25, 1.25, 10):
        x, y = cx + 65 * math.sin(a), 121 + 18 * math.cos(a)
        p.brush([(x, y), (cx + 52 * math.sin(a), y + 13)], "79543d", 6)
        p.brush([(x - 1, y), (cx + 52 * math.sin(a) - 1, y + 11)], "c18a5c", 2)
    p.band(cx, 114, 76, 20, 8, "ad7c52")
    p.band(cx, 111, 78, 20, 4, "edc891")
    # Each course overlaps the row below. Alternating joints break up the
    # silhouette and individual tile bevels catch the same diffuse light.
    courses = [(45, 5), (50, 20), (59, 33), (73, 45), (90, 54), (104, 65), (113, 78)]
    for row in reversed(range(6)):
        y, r = courses[row]
        ey, er = courses[row + 1]
        p.brush(arc(cx, y, r, r * .23) + arc(cx, ey + 2, er, er * .25)[::-1],
                lit("506d62", cx, er))
        n = 5 + row * 2
        angles = np.linspace(-math.pi / 2, math.pi / 2, n + 1)
        for j, (a, b) in enumerate(zip(angles, angles[1:])):
            mid = (a + b) * .5
            top = arc(cx, y - 2, r, r * .23, a, b, 6)
            base = arc(cx, ey, er, er * .25, a, b, 6)
            low = [(u, v + 2.7 * math.sin(k * math.pi / 6)) for k, (u, v) in enumerate(base)]
            brightness = 27 * math.cos(mid) - 27 * math.sin(mid) - 11 + p.rng.uniform(-7, 7)
            color = ("739e90", "84a99a", "80a293", "87aa99")[j % 4]
            p.brush(top + low[::-1], tint(color, brightness))
            p.brush(low, "425f53", 2.2, 152)
            p.brush([(x, y - 1.4) for x, y in low], "e2ecd0", 1.5, 138)
            p.brush([top[0], low[0]], "485e51", 1.1, 160)
            for k in (1, 3, 4):
                p.brush([top[k], (low[k][0], low[k][1] - 2)], "e4efcb", .9, 62)
    p.band(cx, 42, 11, 3, 6, "c08754", 4)
    p.bead(cx, 39, 7, 8, "dfae6b")
    p.oval(cx - 2, 36, 2, 1.8, "fff3c9", 210)


def opening(p, x, y, r, height, door=False):
    def arch(inset, c):
        rad = r - inset
        border = arc(x, y, rad, -rad * .89)
        p.brush(border + [(x + rad, y + height), (x - rad, y + height)], c)
    arch(-4, "c0a47a")
    arch(-1.5, "815740")
    arch(2, "564837")
    rim = arc(x, y, r + 3, -(r + 3) * .89)
    p.brush(rim, "fff0c6", 2.8, 185)
    if door:
        for u in range(-15, 16, 6):
            top = y - math.sqrt(max(0, (r - 4)**2 - u**2)) * .82
            p.brush([(x + u, top + 2), (x + u, y + height - 1)], lit("b7774f", x, 22), 5.5)
            p.brush([(x + u - 1, top + 5), (x + u - 1, y + height - 2)], "ffda98", 1.1, 130)
        p.bead(x, y + 2, 10, 10, "775437")
        p.oval(x, y + 2, 7, 7, "f9d78e")
        p.brush([(x, y - 5), (x, y + 9)], "875737", 2)
        p.brush([(x - 7, y + 2), (x + 7, y + 2)], "875737", 2)
        for v in (15, height - 6):
            p.brush([(x - 18, y + v), (x - 8, y + v)], "654e38", 3)
        p.bead(x + 10, y + 20, 3.6, 3.6, "e7b055")
    else:
        arch(3.5, "769992")
        p.brush([(x - 8, y), (x, y - 7), (x + 6, y - 6), (x - 6, y + 8)], "cde6d4", opacity=202)
        p.brush([(x, y - 9), (x, y + height)], "f0d5a0", 2.5)
        p.brush([(x - 10, y + 4), (x + 10, y + 4)], "f0d5a0", 2.5)
        p.brush([(x - r - 4, y + height), (x + r + 4, y + height)], "865e40", 6)
        p.brush([(x - r - 4, y + height - 2), (x + r + 4, y + height - 2)], "e2b77f", 2)


def planter(p, x, y):
    p.oval(x + 2, y, 16, 4, "513e2d", 85)
    p.band(x, y - 16, 13, 3, 14, "c17d5c", -4)
    p.band(x, y - 19, 15, 4, 5, "d68e69", -1)
    p.oval(x, y - 19, 15, 4, "6b6241")
    for k in range(17):
        t = k * 2.4
        px, py = x + 13 * math.sin(t), y - 23 + 6 * math.cos(t)
        p.bead(px, py, 5, 6, ["99aa65", "779550", "7a9b67"][k % 3])
    for dx, dy, c in [(-9, -27, "fff5d6"), (5, -31, "edbc9e"), (10, -20, "fff1cd")]:
        for j in range(5):
            t = j * math.tau / 5
            p.bead(x + dx + 3 * math.sin(t), y + dy + 3 * math.cos(t), 2.6, 2.6, c)
        p.bead(x + dx, y + dy, 2.2, 2.2, "d29448")


def tower():
    p = Plate(8925)
    x = HUB[0]
    p.shadow(x + 10, 292, 110, 36, 11)
    p.shadow(x + 5, 290, 88, 28, 32)
    # Curved limewash wall, warm falloff under the overhanging roof.
    def plaster(px, py):
        a = np.clip((px - x) / (50 + (py - 120) * .105), -1, 1)
        c = np.sqrt(1 - a ** 2)
        under = np.clip(1 - (py - 118 - 19 * c) / 42, 0, 1) ** 2
        shade = 42 * (.91 * c - .59 * a - .57) - 61 * under
        return tint("e9d8ae", shade)
    p.brush(arc(x, 115, 50, 13) + arc(x, 273, 67, 19)[::-1], plaster)
    for k in range(92):
        a, y = p.rng.uniform(-1.3, 1.3), p.rng.uniform(145, 265)
        r = 50 + (y - 120) * .105
        pt = arc(x, y, r, 16, a, a + .15, 4)
        p.brush(pt, "ad8965" if k % 3 else "fff3d2", 2.2, 58)
    for a in (-1.04, 1.04):
        u, v = math.sin(a), math.cos(a)
        p.brush([(x + 50*u, 124), (x + 66*u, 278 + 17*v)], "8f6848", 6.5)
        p.brush([(x + 50*u - 1, 124), (x + 66*u - 1, 275 + 17*v)], "d3a16a", 2.8)
    p.band(x, 144, 55, 14, 7, "9c704b")
    p.band(x, 207, 62, 16, 6, "a57951")
    p.band(x, 263, 69, 19, 21, "a09176", 2)
    for a in np.linspace(-1.4, 1.4, 10):
        xx, yy = x + 69 * math.sin(a), 267 + 19 * math.cos(a)
        p.brush([(xx, yy), (xx, yy + 15)], "6e624f", 2, 175)
        p.brush([(xx + 2, yy), (xx + 2, yy + 14)], "e6d5b6", 1.5, 180)
    p.band(x, 260, 70, 19, 6, "97704d")
    p.band(x, 282, 72, 19, 5, "847660")
    for dx in (-27, 27):
        opening(p, x + dx, 185, 12, 17)
    opening(p, x, 252, 21, 43, True)
    for row in range(3):
        w, y = 25 + row * 4, 294 + row * 7
        p.band(x, y, w, 2.5, 6, "a78f6f")
        p.oval(x, y, w, 3, lit("dac59f", x, w))
    planter(p, x - 52, 301)
    planter(p, x + 53, 302)
    roof(p)
    return p.finish()


def rotor():
    p = Plate(140)
    for index in range(4):
        angle = math.radians(25 + 90 * index)
        co, si = math.cos(angle), math.sin(angle)

        def pos(v, r):
            return HUB[0] + v * co + r * si, HUB[1] + v * si - r * co

        def beam(a, b, width, c, alpha=255):
            p.brush([pos(*a), pos(*b)], c, width, alpha)

        def span(r):
            return 13 + (r - 31) * .16

        def linen(x, y):
            dx, dy = x - HUB[0], y - HUB[1]
            r = dx * si - dy * co
            v = -(dx * co + dy * si) / span(r)
            bulge = np.sin(v * math.pi)
            warp = np.sin((r - 32) * math.pi / 17) ** 2
            shade = 29 * bulge + 9 * warp - 18 * v - 11
            return tint("ecd7a6", shade)

        # Gently billowed linen bays on tapered wooden spars.
        beam((0, 0), (0, 121), 8, "785035")
        beam((0, 0), (0, 121), 5, "ba8351")
        beam((-1.1, 9), (-1.1, 118), 1.6, "f0c78e")
        p.brush([pos(-span(34), 37), pos(-span(118), 118), pos(-3, 120), pos(-3, 30)], linen)
        beam((-span(34), 36), (-span(118), 118), 3.4, "96623f")
        beam((-span(34) + 1, 36), (-span(118) + 1, 118), 1.2, "f9cf87")
        for k in range(6):
            r = 34 + k * 16.8
            beam((-span(r) - .8, r + 1.5), (2, r - 1), 3.3, "9d6a43")
            beam((-span(r), r + 1), (1.3, r - 1.8), 1.3, "f3ca89")
        beam((-span(113) + 2, 113), (-3, 111), 4.0, "85a897", 234)
        for r in (20, 24, 120):
            beam((-4, r), (4, r), 2, "f6d89c")
        for r in (34, 117):
            p.bead(*pos(0, r), 2.1, 2.1, "ad7e54")
    x, y = HUB
    p.bead(x, y, 15, 15, "75563e")
    p.bead(x, y, 12, 12, "c79662")
    p.bead(x, y, 7, 7, "67462f")
    p.bead(x, y, 5, 5, "d6ad62")
    for t in np.arange(6) * math.tau / 6:
        p.oval(x + 10 * math.sin(t), y + 10 * math.cos(t), 1.3, 1.3, "6f5439")
    return p.finish()


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    body, sails = tower(), rotor()
    rest = Image.alpha_composite(body, sails)
    for directory in map(Path, sys.argv[1:]):
        directory.mkdir(parents=True, exist_ok=True)
        body.save(directory / "g001_mill_body.png", optimize=True)
        sails.save(directory / "g001_mill_sails.png", optimize=True)
        rest.save(directory / "g001_intro_windmill.png", optimize=True)
