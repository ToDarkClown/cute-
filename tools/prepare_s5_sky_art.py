"""Derive compact game textures from the archived Radish Sky master images."""
from pathlib import Path
import argparse

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "research/garden-guard/sky"


def clean_ship(image: Image.Image, maximum: int) -> Image.Image:
    rgba = np.array(image.convert("RGBA"))
    alpha = rgba[:, :, 3]
    labels, _ = ndimage.label(alpha > 84)
    areas = np.bincount(labels.ravel())
    areas[0] = 0
    if not areas.any():
        raise ValueError("Ship crop has no opaque subject")
    support = ndimage.binary_dilation(labels == areas.argmax(), iterations=5)
    alpha[:] = np.where(support, np.clip((alpha.astype(float) - 8) * 255 / 232, 0, 255), 0)
    rgba[alpha == 0] = 0
    ship = Image.fromarray(rgba)
    ship = ship.crop(ship.getbbox())
    ship.thumbnail((maximum, maximum), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (ship.width + 8, ship.height + 8))
    canvas.paste(ship, (4, 4))
    return canvas


def prepare(output: Path) -> None:
    output.mkdir(parents=True, exist_ok=True)
    atlas = Image.open(SOURCE / "craft_atlas.png")
    rows = (0, 311, 619, 913, atlas.height)
    columns = (0, 313, 627, 941, atlas.width)
    ids = [*(f"ship_{n:02d}" for n in range(12)), "boss_0", "boss_1", "boss_2", "boss_4"]
    for index, name in enumerate(ids):
        row, col = divmod(index, 4)
        cell = atlas.crop((columns[col], rows[row], columns[col + 1], rows[row + 1]))
        if name.startswith("boss_"):
            cell = cell.transpose(Image.Transpose.ROTATE_180)
        clean_ship(cell, 270 if name.startswith("boss_") else 128).save(output / f"{name}.png", optimize=True)
    for name, src, size in [("boss_3", "storm_craft", 270), ("ship_12", "artillery_craft", 128)]:
        clean_ship(Image.open(SOURCE / f"{src}.png"), size).save(output / f"{name}.png", optimize=True)

    terrain = Image.open(SOURCE / "terrain_atlas.png")
    side = terrain.width // 2
    for name, x, y in [(0, 0, 0), (1, 1, 0), (2, 0, 1), (4, 1, 1)]:
        cell = terrain.crop((x * side, y * side, (x + 1) * side, (y + 1) * side))
        cell.resize((576, 576), Image.Resampling.LANCZOS).save(output / f"terrain_{name}.png", optimize=True)
    storm = Image.open(SOURCE / "storm_terrain.png").convert("RGB")
    storm.resize((576, 576), Image.Resampling.LANCZOS).save(output / "terrain_3.png", optimize=True)

    y, x = np.mgrid[-1:1:180j, -1:1:320j]
    field = np.zeros_like(x)
    for cx, cy, rx, ry, strength in [(-.5, .05, .3, .27, .82), (-.19, -.16, .39, .40, 1.0),
                                      (.18, .08, .48, .62, 1.0), (.56, -.08, .44, .29, .64),
                                      (-.12, .26, .62, .34, .55)]:
        distance = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
        field = np.maximum(field, np.exp(-2.0 * distance) * strength)
    detail = 1.0 + .08 * np.sin(x * 19 + y * 13) + .10 * np.cos(x * 8 - y * 22)
    fog = Image.new("RGBA", (320, 180), (221, 234, 224))
    fog.putalpha(Image.fromarray(np.clip((field * detail - .032) * 235, 0, 255).astype("uint8")))
    fog.save(output / "mist.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    prepare(parser.parse_args().output)
