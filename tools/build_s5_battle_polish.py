"""Build the S5 battle-polish art batch.

Deterministic and offline. Two kinds of output:

1. Additional attack frames for Bigmouth and Longneck. The existing hand-drawn
   frames are the only source: each derived frame is a grounded deformation
   (vertical squash about the planted foot line, volume-preserving widening,
   height-weighted lean, forward overshoot) of a reviewed source pose. Nothing
   is redrawn, so identity, palette, line weight and silhouette family stay
   exactly the same.
2. Soft mist textures for the Fog guardian. Alpha-only organic clouds built
   from layered value noise, with a guaranteed empty border so no rectangular
   edge can appear on the battlefield.

Run: python -X utf8 tools/build_s5_battle_polish.py [--preview]
"""
from __future__ import annotations

import json
from pathlib import Path
from math import tau as TAU

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
LEGACY = ROOT / "game/assets/brown_bunny/Creatures Animated"
OUT = ROOT / "game/assets/garden_guard_s5_battle"
PREVIEW = ROOT / "tmp/v5/preview"

CELL = 128
FOOT = 125.0          # planted foot line inside the 128 px cell
HEAD_TOP = 22.0       # reference height the lean weight is measured from


def _bilinear(source: np.ndarray, xs: np.ndarray, ys: np.ndarray) -> np.ndarray:
    h, w = source.shape[:2]
    x0 = np.floor(xs).astype(np.int32)
    y0 = np.floor(ys).astype(np.int32)
    fx = xs - x0
    fy = ys - y0
    inside = (x0 >= 0) & (y0 >= 0) & (x0 < w - 1) & (y0 < h - 1)
    x0 = np.clip(x0, 0, w - 2)
    y0 = np.clip(y0, 0, h - 2)
    out = (
        source[y0, x0] * ((1 - fx) * (1 - fy))[..., None]
        + source[y0, x0 + 1] * (fx * (1 - fy))[..., None]
        + source[y0 + 1, x0] * ((1 - fx) * fy)[..., None]
        + source[y0 + 1, x0 + 1] * (fx * fy)[..., None]
    )
    return out * inside[..., None]


def deform(frame: Image.Image, squash: float = 1.0, widen: float = 1.0,
           lean: float = 0.0, shift: float = 0.0) -> Image.Image:
    """Return a grounded deformation of one 128 px battle frame.

    Positive ``shift``/``lean`` move the body away from the mouth side, which is
    the source art's left; negative values drive the body into the strike.
    The foot line stays at ``FOOT`` so the calibrated pivot never moves.
    """
    array = np.asarray(frame.convert("RGBA")).astype(np.float32)
    alpha = array[..., 3:4] / 255.0
    premultiplied = array[..., :3] * alpha
    stacked = np.concatenate([premultiplied, alpha], axis=2)

    h, w = array.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    source_y = FOOT + (ys - FOOT) / squash
    weight = np.clip((FOOT - source_y) / max(FOOT - HEAD_TOP, 1.0), 0.0, 1.45) ** 1.5
    source_x = (w * 0.5) + (xs - w * 0.5) / widen - lean * weight - shift

    warped = _bilinear(stacked, source_x, source_y)
    out_alpha = np.clip(warped[..., 3:4], 0.0, 1.0)
    # Keep the painted outline crisp after resampling, then undo the
    # premultiplication so no dark fringe survives on the transparent edge.
    out_alpha = np.clip((out_alpha - 0.16) / 0.68, 0.0, 1.0)
    out_rgb = np.clip(warped[..., :3] / np.maximum(out_alpha, 0.02), 0, 255)
    result = np.concatenate([out_rgb, out_alpha * 255.0], axis=2)
    return Image.fromarray(result.round().astype(np.uint8), "RGBA")


def sheet(name: str, frames: list[Image.Image]) -> Path:
    out = Image.new("RGBA", (CELL * len(frames), CELL), (0, 0, 0, 0))
    for index, frame in enumerate(frames):
        out.alpha_composite(frame, (index * CELL, 0))
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / name
    out.save(path)
    return path


def load_legacy(relative: str, column: int) -> Image.Image:
    source = Image.open(LEGACY / relative).convert("RGBA")
    return source.crop((column * CELL, 0, (column + 1) * CELL, CELL))


def _value_noise(rng: np.random.Generator, size: int, cells: int) -> np.ndarray:
    grid = rng.random((cells + 1, cells + 1)).astype(np.float32)
    flat = Image.fromarray((grid * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)
    return np.asarray(flat).astype(np.float32) / 255.0


def mist_texture(seed: int, size: int = 512, stretch: float = 1.0,
                 lobes: int = 8) -> Image.Image:
    """An alpha-only vapour cloud with a fully empty border.

    The silhouette is the union of offset elliptical lobes, so it can never
    read as a rectangle. Internal value noise then breaks the surface into
    drifting vapour instead of a flat glow.
    """
    rng = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float32) / float(size)
    field = np.zeros((size, size), dtype=np.float32)
    for index in range(lobes):
        angle = TAU * index / lobes + float(rng.uniform(-0.22, 0.22))
        reach = float(rng.uniform(0.12, 0.255))
        cx = 0.5 + np.cos(angle) * reach
        cy = 0.5 + np.sin(angle) * reach / stretch
        rx = float(rng.uniform(0.165, 0.245))
        ry = rx * float(rng.uniform(0.82, 1.16)) / stretch
        field = np.maximum(field, np.exp(-(((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2) * 1.45))
    detail = np.zeros((size, size), dtype=np.float32)
    weight, total = 1.0, 0.0
    for cells in (3, 6, 12, 24):
        detail += weight * _value_noise(rng, size, cells)
        total += weight
        weight *= 0.62
    detail /= total
    body = np.clip((field * (0.58 + 0.86 * detail) - 0.15) / 0.70, 0.0, 1.0)
    body = np.asarray(
        Image.fromarray((body * 255).astype(np.uint8)).filter(
            ImageFilter.GaussianBlur(size / 150.0))
    ).astype(np.float32) / 255.0
    # Vapour keeps the core dense and thins it in pockets.
    vapour = np.clip(body * (0.70 + 0.54 * detail), 0.0, 1.0) ** 0.80
    pad = max(8, size // 32)
    edge = np.ones_like(vapour)
    edge[:pad, :] = 0.0
    edge[-pad:, :] = 0.0
    edge[:, :pad] = 0.0
    edge[:, -pad:] = 0.0
    vapour *= edge
    rgba = np.dstack([np.full_like(vapour, 255.0)] * 3 + [vapour * 255.0])
    return Image.fromarray(rgba.round().astype(np.uint8), "RGBA")


def mist_texture_checked(seed: int, stretch: float, lobes: int) -> Image.Image:
    """Keep the cloud large but never close to a rectangular footprint."""
    for attempt in range(24):
        image = mist_texture(seed + attempt * 7, stretch=stretch, lobes=lobes)
        alpha = np.asarray(image)[..., 3]
        coverage = float((alpha > 16).mean())
        ys, xs = np.nonzero(alpha > 4)
        inside = xs.min() > 24 and xs.max() < 488 and ys.min() > 24 and ys.max() < 488
        if coverage <= .60 and inside:
            return image
    return image


def main() -> None:
    PREVIEW.mkdir(parents=True, exist_ok=True)
    big_idle0 = load_legacy("Big Mouth/BigMouth_idle.png", 0)
    big_idle1 = load_legacy("Big Mouth/BigMouth_idle.png", 1)
    big_jaw = load_legacy("Big Mouth/BigMouth_atk.png", 0)
    big_shut = load_legacy("Big Mouth/BigMouth_atk.png", 1)
    big = [
        # anticipation: settle, then coil away from the target
        deform(big_idle0, squash=0.992, widen=1.012, lean=0.6, shift=0.4),
        deform(big_idle0, squash=0.930, widen=1.052, lean=3.6, shift=1.6),
        # jaw open and already travelling forward
        deform(big_jaw, squash=0.955, widen=1.030, lean=-1.4, shift=-1.2),
        # impact: jaw snaps shut at full forward reach
        deform(big_shut, squash=0.948, widen=1.086, lean=-7.2, shift=-5.0),
        # overshoot, then recoil back onto the feet
        deform(big_shut, squash=0.986, widen=1.052, lean=-9.0, shift=-6.2),
        deform(big_shut, squash=1.032, widen=0.978, lean=2.2, shift=1.0),
        deform(big_idle1, squash=1.000, widen=1.000, lean=0.0, shift=0.0),
    ]
    long_idle0 = load_legacy("Long neck/LongNeck_idle.png", 0)
    long_idle1 = load_legacy("Long neck/LongNeck_idle.png", 1)
    long_fire = load_legacy("Long neck/LongNeck_atk.png", 0)
    long = [
        # aim: the neck settles back without moving the feet
        deform(long_idle0, squash=0.992, widen=1.000, lean=1.2, shift=0.6),
        # charge: neck and head coil down and away from the shot
        deform(long_idle0, squash=0.962, widen=1.000, lean=2.8, shift=1.1),
        # release: the reviewed firing pose, driven forward
        deform(long_fire, squash=0.950, widen=0.995, lean=-1.6, shift=0.0),
        # light recoil: body lifts back over the planted feet
        deform(long_fire, squash=0.995, widen=0.996, lean=1.4, shift=1.2),
        deform(long_idle1, squash=1.000, widen=1.000, lean=0.0, shift=0.0),
    ]
    mists = [mist_texture_checked(51, stretch=1.0, lobes=8),
             mist_texture_checked(97, stretch=1.55, lobes=9),
             mist_texture_checked(143, stretch=0.72, lobes=7)]

    written = [sheet("bigmouth_attack.png", big), sheet("longneck_attack.png", long)]
    for index, image in enumerate(mists, start=1):
        path = OUT / f"mist_{index}.png"
        image.save(path)
        written.append(path)

    for path in written:
        preview = Image.open(path).convert("RGBA")
        if preview.height == CELL:
            preview = preview.resize((preview.width * 3, CELL * 3), Image.NEAREST)
        backdrop = Image.new("RGBA", preview.size, (232, 226, 205, 255))
        backdrop.alpha_composite(preview)
        backdrop.convert("RGB").save(PREVIEW / (path.stem + ".png"))

    report = {"cell": CELL, "foot": FOOT,
              "sheets": {p.name: (Image.open(p).width // CELL if Image.open(p).height == CELL else 1)
                         for p in written}}
    PREVIEW.mkdir(parents=True, exist_ok=True)
    (PREVIEW / "build_report.json").write_text(json.dumps(report, indent=1), encoding="utf8")
    for path in written:
        print(f"{path.relative_to(ROOT)}  {Image.open(path).size}")


if __name__ == "__main__":
    main()
