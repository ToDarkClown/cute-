"""Build the S7 postcard art from its recorded source PNGs."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps


ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "research/garden-guard/s7-lobby"
REFERENCES = ROOT / "design/garden-guard/s7-lobby-final/reference"
ASSETS = ROOT / "game/assets"
OUTPUT = ASSETS / "garden_guard_s7_lobby"
SIZE = (1240, 560)
RESAMPLE = Image.Resampling.LANCZOS


def read(path):
    with Image.open(path) as image:
        return image.copy()


def lighting(top, bottom, glow=(0.58, 0.47)):
    y, x = np.mgrid[:SIZE[1], :SIZE[0]] / np.array(SIZE[::-1])[:, None, None]
    halo = np.exp(-((x - glow[0]) ** 2 * 8 + (y - glow[1]) ** 2 * 4))
    t = np.clip(halo * 0.89 + (1 - y) * 0.12, 0, 1)[..., None]
    return Image.fromarray(np.uint8(np.array(bottom) * (1 - t) + np.array(top) * t)).convert("RGBA")


def paste_with_shadow(canvas, art, position, radius=15):
    shadow = Image.new("RGBA", art.size, (6, 4, 14, 0))
    shadow.putalpha(art.getchannel("A").point(lambda a: int(a * 0.70)))
    x, y = position
    shadow_layer = Image.new("RGBA", canvas.size)
    shadow_layer.alpha_composite(shadow, (x + 8, y + 12))
    canvas.alpha_composite(shadow_layer.filter(ImageFilter.GaussianBlur(radius)))
    canvas.alpha_composite(art, position)


def project(image, points):
    width, height = image.size
    source_corners = [(0, 0), (width, 0), (width, height), (0, height)]
    matrix, values = [], []
    for (x, y), (u, v) in zip(points, source_corners):
        matrix.extend(([x, y, 1, 0, 0, 0, -u * x, -u * y],
                       [0, 0, 0, x, y, 1, -v * x, -v * y]))
        values.extend((u, v))
    perspective = np.linalg.solve(matrix, values)
    return image.transform(SIZE, Image.Transform.PERSPECTIVE, perspective, Image.Resampling.BICUBIC)


def cabinet(name, crop, perspective, palette):
    face = read(REFERENCES / f"play_{name}.png").crop(crop).convert("RGBA")
    if name == "fruit":
        plaque = read(ASSETS / "garden_guard/s5_fruit_kit/result_blank.png").convert("RGBA")
        plaque = plaque.resize((310, 147), RESAMPLE)
        face.alpha_composite(plaque, (312, 145))
    face = ImageEnhance.Color(face).enhance(1.12)
    artwork = project(face, perspective)
    canvas = lighting(*palette)
    halo = artwork.filter(ImageFilter.GaussianBlur(47))
    halo.putalpha(halo.getchannel("A").point(lambda a: int(a * 0.52)))
    canvas.alpha_composite(halo)
    paste_with_shadow(canvas, artwork, (0, 0))
    return canvas.convert("RGB")


def card_pack():
    assets = ASSETS / "garden_guard_s5/card_pack"
    canvas = lighting((91, 66, 127), (17, 14, 31), glow=(0.60, 0.46))
    cards = [("card_back", 228, 28, (818, 55)),
             ("card_back", 235, 15, (758, 101)),
             ("card_back", 245, -13, (670, 127)),
             ("pack_normal", 239, 18, (100, 112)),
             ("pack_deluxe", 256, -15, (304, 80)),
             ("pack_premium", 296, 4, (471, 55))]
    for name, height, angle, position in cards:
        card = read(assets / f"{name}.png").convert("RGBA")
        # Use the embossed front panel, above the in-game text plate.
        if name.startswith("pack_"):
            card = card.crop((20, 20, 460, 535))
        width = round(height * card.width / card.height)
        card = card.resize((width, height), RESAMPLE)
        card = card.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True)
        paste_with_shadow(canvas, card, position)
    particles = Image.new("RGBA", SIZE)
    draw = ImageDraw.Draw(particles)
    for x, y, size in [(187, 154, 4), (303, 238, 8), (477, 105, 4), (733, 82, 9),
                       (908, 178, 5), (971, 302, 6), (614, 387, 5), (801, 352, 8)]:
        draw.polygon([(x, y - size), (x + size // 3, y), (x, y + size), (x - size // 3, y)],
                     fill=(237, 209, 255, 177))
    canvas.alpha_composite(particles.filter(ImageFilter.GaussianBlur(6)))
    canvas.alpha_composite(particles)
    return canvas.convert("RGB")


def cutout(image, height):
    bounds = image.getchannel("A").point(lambda alpha: 255 if alpha >= 20 else 0).getbbox()
    if bounds is None:
        raise ValueError("An opaque subject is required")
    subject = image.crop(bounds)
    width = round(subject.width * (height - 12) / subject.height)
    canvas = Image.new("RGBA", (width + 12, height))
    canvas.alpha_composite(subject.resize((width, height - 12), RESAMPLE), (6, 6))
    return canvas


def build():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    images = {}
    for name in ("bubble", "pea", "marble", "ball", "pinball", "sky"):
        original = read(SOURCES / f"play_{name}.png").convert("RGB")
        # Keep the taller hero original. The other compositions share a middle
        # action band that survives the game's three aspect ratios.
        if name == "bubble":
            images[f"play_{name}"] = ImageOps.fit(original, (1240, 588), RESAMPLE)
        else:
            images[f"play_{name}"] = ImageOps.fit(original, SIZE, RESAMPLE)
    images["play_fruit"] = cabinet("fruit", (110, 160, 1033, 580),
                                    [(116, 92), (1134, 65), (1174, 475), (101, 451)],
                                    ((41, 107, 63), (8, 27, 23)))
    images["play_slots"] = cabinet("slots", (37, 267, 1103, 756),
                                    [(45, 36), (1181, 92), (1125, 492), (19, 502)],
                                    ((133, 56, 35), (36, 14, 17)))
    images["play_pack"] = card_pack()
    images["peek"] = cutout(read(SOURCES / "peek.png"), 320)
    actor = read(ASSETS / "garden_guard_s5/life_hd/deepseek/idle.png").crop((0, 0, 512, 512))
    images["greeter"] = cutout(actor, 416)
    for name, image in images.items():
        image.save(OUTPUT / f"{name}.png", optimize=True)


if __name__ == "__main__":
    build()
