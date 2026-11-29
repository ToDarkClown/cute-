"""Build the original S5 main-map art from generated source sheets.

Deterministic, offline processing only: key the light studio background,
slice sprites, trim and pad them, flatten texture brightness and make the
ground tiles seamless. Approvals are written by a separate step and are
never refreshed by this script.

Run: python tools/build_s5_scene_art.py [--preview]
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "research/garden-guard/scene/selected"
OUT = ROOT / "game/assets/garden_guard_s5_scene"
PREVIEW = ROOT / "tmp/map_art/art_preview"


def load(path: Path) -> Image.Image:
    return Image.open(path).convert("RGB")


def key_background(im: Image.Image) -> Image.Image:
    """Remove the near-white studio background without eating pale highlights.

    The generated sheets sit on a slightly uneven warm white. Pixels that are
    bright and nearly neutral become transparent; a one-pixel decontamination
    pass removes the white fringe from the antialiased silhouette.
    """
    rgb = np.asarray(im).astype(np.float32)
    low = rgb.min(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    bg = (low > 208) & (sat < 26)
    alpha = np.where(bg, 0.0, 1.0).astype(np.float32)
    # Soften only the boundary so the silhouette stays crisp at game scale.
    soft = np.asarray(
        Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
    ).astype(np.float32) / 255.0
    soft = np.clip((soft - 0.22) / 0.56, 0.0, 1.0)
    # Unmix the white background from partially transparent edge pixels.
    a = np.clip(soft, 0.02, 1.0)[..., None]
    clean = np.clip((rgb - (1.0 - a) * 248.0) / a, 0, 255)
    out = np.dstack([clean, soft * 255.0]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def label_components(alpha: np.ndarray, threshold: int = 40) -> list[dict]:
    """Connected components on a 256px mask, mapped back to full resolution."""
    small = Image.fromarray((alpha > threshold).astype(np.uint8) * 255).resize((256, 256), Image.BILINEAR)
    mask = np.asarray(small) > 127
    seen = np.zeros_like(mask, dtype=bool)
    boxes = []
    h, w = mask.shape
    for y in range(h):
        for x in range(w):
            if not mask[y, x] or seen[y, x]:
                continue
            stack = [(x, y)]
            seen[y, x] = True
            x0 = x1 = x
            y0 = y1 = y
            count = 0
            while stack:
                cx, cy = stack.pop()
                count += 1
                x0 = min(x0, cx); x1 = max(x1, cx)
                y0 = min(y0, cy); y1 = max(y1, cy)
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((nx, ny))
            if count < 12:
                continue
            boxes.append({"box": (x0 * 4, y0 * 4, (x1 + 1) * 4, (y1 + 1) * 4), "area": count})
    return boxes


def trim(im: Image.Image, pad_ratio: float = 0.03) -> Image.Image:
    bbox = im.getchannel("A").getbbox()
    if bbox is None:
        raise ValueError("empty sprite")
    sprite = im.crop(bbox)
    pad = max(2, int(max(sprite.size) * pad_ratio))
    canvas = Image.new("RGBA", (sprite.width + pad * 2, sprite.height + pad * 2), (0, 0, 0, 0))
    canvas.alpha_composite(sprite, (pad, pad))
    return canvas


def fit(im: Image.Image, size: int, margin: float = 0.05) -> Image.Image:
    """Scale into a square canvas, bottom-center anchored for ground contact."""
    im = trim(im)
    inner = int(size * (1.0 - margin * 2))
    scale = min(inner / im.width, inner / im.height)
    target = (max(1, round(im.width * scale)), max(1, round(im.height * scale)))
    im = im.resize(target, Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    x = (size - im.width) // 2
    y = size - im.height - int(size * margin)
    canvas.alpha_composite(im, (x, y))
    return canvas


def fit_rect(im: Image.Image, width: int, height: int, margin: float = 0.04) -> Image.Image:
    im = trim(im)
    inner_w = int(width * (1.0 - margin * 2))
    inner_h = int(height * (1.0 - margin * 2))
    scale = min(inner_w / im.width, inner_h / im.height)
    im = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)
    canvas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((width - im.width) // 2, height - im.height - int(height * margin)))
    return canvas


def flatten_lighting(im: Image.Image, strength: float = 1.0) -> Image.Image:
    """Even out large-scale mottling so tiling repeats do not read as blotches."""
    rgb = np.asarray(im).astype(np.float32)
    blurred = np.asarray(
        Image.fromarray(rgb.clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(150))
    ).astype(np.float32)
    mean = rgb.reshape(-1, 3).mean(axis=0)
    flat = rgb - (blurred - mean) * strength
    return Image.fromarray(flat.clip(0, 255).astype(np.uint8))


def make_seamless(im: Image.Image, band: int = 160) -> Image.Image:
    """Blend a half-offset copy into the centre cross so all four edges match."""
    w, h = im.size
    a = np.asarray(im).astype(np.float32)
    b = np.roll(a, (h // 2, w // 2), axis=(0, 1))
    yy, xx = np.mgrid[0:h, 0:w]
    dx = np.abs(xx - w / 2) / band
    dy = np.abs(yy - h / 2) / band
    mx = np.clip(1.0 - dx, 0.0, 1.0)[..., None]
    my = np.clip(1.0 - dy, 0.0, 1.0)[..., None]
    m = np.clip(np.maximum(mx, my), 0, 1)
    m = m * m * (3 - 2 * m)
    out = b * (1.0 - m) + a * m
    return Image.fromarray(out.clip(0, 255).astype(np.uint8))


def grade(im: Image.Image, saturation: float = 1.12, warm: float = 1.02) -> Image.Image:
    arr = np.asarray(im).astype(np.float32)
    mean = arr.reshape(-1, 3).mean(axis=0)
    arr = mean + (arr - mean) * saturation
    arr[..., 0] *= warm
    arr[..., 2] *= 2.0 - warm
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8))


def base_texture(name: str, out_name: str) -> Path:
    """A unique 960x560 board backdrop cut from the generated sheet.

    Drawing one unique backdrop avoids any visible 1:1 tiling on the 960x540
    battlefield; the seamless 512 tiles stay available as soft overlays.
    """
    im = load(SRC / (name + ".png")).crop((0, 0, 960, 560))
    im = flatten_lighting(im, 0.35)
    im = grade(im)
    path = OUT / (out_name + ".png")
    im.save(path)
    return path


def pad_texture(out_name: str, size: int = 200) -> Path:
    """A worn, flattened meadow patch cut from the same materials as the ground."""
    im = load(SRC / "grass_01.png").crop((120, 120, 840, 840)).resize((size, size), Image.LANCZOS)
    worn = load(SRC / "soil.png").crop((200, 200, 760, 760)).resize((size, size), Image.LANCZOS)
    im = Image.blend(im, worn, 0.44)
    lift = np.asarray(im).astype(np.float32) * np.array([1.06, 1.03, 1.00]) + np.array([6.0, 5.0, 6.0])
    lift = lift * np.array([1.02, 1.00, 0.94])
    im = Image.fromarray(lift.clip(0, 255).astype(np.uint8))
    rgb = np.asarray(im).astype(np.float32)
    mean = rgb.reshape(-1, 3).mean(axis=0)
    rgb = mean + (rgb - mean) * 0.88
    yy, xx = np.mgrid[0:size, 0:size]
    radius = np.sqrt(((xx - size / 2) / (size * 0.5)) ** 2 + ((yy - size / 2) / (size * 0.5)) ** 2)
    wobble = 0.05 * np.sin(np.arctan2(yy - size / 2, xx - size / 2) * 7.0) + 0.03 * np.sin(np.arctan2(yy - size / 2, xx - size / 2) * 13.0 + 1.7)
    edge = np.clip((0.9 + wobble - radius) / 0.16, 0.0, 1.0)
    edge = edge * edge * (3 - 2 * edge)
    shade = 1.0 - np.clip((radius - 0.55) / 0.4, 0, 1) * 0.12
    rim = np.exp(-((radius - 0.90) / 0.035) ** 2)
    rgb = rgb * (shade * (1.0 - 0.22 * rim))[..., None] + (rim * 26.0)[..., None]
    out = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), edge * 255]).astype(np.uint8), "RGBA")
    path = OUT / (out_name + ".png")
    out.save(path)
    return path


def organic_alpha(w: int, h: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    low = rng.random((7, 10))
    field = np.asarray(
        Image.fromarray((low * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    ).astype(np.float32) / 255.0
    yy, xx = np.mgrid[0:h, 0:w]
    radius = np.sqrt(((xx - w / 2) / (w * 0.5)) ** 2 + ((yy - h / 2) / (h * 0.5)) ** 2)
    a = np.clip(1.18 - radius * 1.08 + (field - 0.5) * 1.15, 0.0, 1.0)
    return a * a * (3 - 2 * a)


def patch_texture(name: str, out_name: str, seed: int, size=(420, 300)) -> Path:
    im = load(SRC / (name + ".png")).crop((0, 0, 960, 960)).resize(size, Image.LANCZOS)
    rgb = np.asarray(im).astype(np.uint8)
    alpha = (organic_alpha(size[0], size[1], seed) * 255).astype(np.uint8)
    out = Image.fromarray(np.dstack([rgb, alpha]), "RGBA")
    path = OUT / (out_name + ".png")
    out.save(path)
    return path


def ground_texture(name: str, size: int = 512) -> Path:
    im = load(SRC / (name + ".png")).crop((0, 0, 960, 960))
    if name == "dirt":
        # The road keeps its pebble detail: only a light large-scale flatten,
        # then brightness and contrast so it reads as sunlit packed earth.
        arr = np.asarray(flatten_lighting(im, 0.25)).astype(np.float32)
        mean = arr.reshape(-1, 3).mean(axis=0)
        arr = mean + (arr - mean) * 1.55
        arr[..., 0] *= 1.16
        arr[..., 1] *= 1.10
        arr[..., 2] *= 1.04
        arr += np.array([20.0, 32.0, 32.0])
        im = Image.fromarray(arr.clip(0, 255).astype(np.uint8))
        grng = np.random.default_rng(5)
        grain = grng.normal(0.0, 5.5, (im.size[1], im.size[0], 1))
        arr = np.asarray(im).astype(np.float32) + grain
        im = Image.fromarray(arr.clip(0, 255).astype(np.uint8)).filter(
            ImageFilter.UnsharpMask(radius=1.4, percent=55, threshold=2)
        )
        im = make_seamless(im, 80)
    else:
        im = flatten_lighting(im)
        im = make_seamless(im)
    im = im.resize((size, size), Image.LANCZOS)
    path = OUT / (Path(name).stem + ".png")
    im.save(path)
    return path


def slice_sheet(name: str, keys: list[str], target: list[int]) -> dict[str, Image.Image]:
    im = key_background(load(SRC / (name + ".png")))
    alpha = np.asarray(im.getchannel("A"))
    boxes = label_components(alpha)
    boxes.sort(key=lambda b: (round((b["box"][1] + b["box"][3]) / 2 / 300), (b["box"][0] + b["box"][2]) / 2))
    if len(boxes) != len(keys):
        raise RuntimeError(f"{name}: expected {len(keys)} sprites, found {len(boxes)}: {[b['box'] for b in boxes]}")
    out = {}
    for key, size, box in zip(keys, target, boxes):
        x0, y0, x1, y1 = box["box"]
        crop = im.crop((max(0, x0 - 4), max(0, y0 - 4), min(im.width, x1 + 4), min(im.height, y1 + 4)))
        out[key] = fit(crop, size) if isinstance(size, int) else fit_rect(crop, *size)
    return out


def sprite(name: str, keys: list[str], target: list) -> None:
    for key, image in slice_sheet(name, keys, target).items():
        image.save(OUT / (key + ".png"))


def preview(paths: list[Path]) -> None:
    PREVIEW.mkdir(parents=True, exist_ok=True)
    thumbs = []
    for path in paths:
        im = Image.open(path).convert("RGBA")
        im.thumbnail((240, 240))
        thumbs.append((path.name, im.copy()))
    cols = 5
    cell = 260
    rows = (len(thumbs) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (150, 172, 120, 255))
    draw = ImageDraw.Draw(sheet)
    for i, (label, im) in enumerate(thumbs):
        x = (i % cols) * cell + (cell - im.width) // 2
        y = (i // cols) * cell + 12
        sheet.alpha_composite(im, (x, y))
        draw.text(((i % cols) * cell + 6, (i // cols) * cell + 2), label, fill=(40, 40, 32, 255))
    sheet.convert("RGB").save(PREVIEW / "sprites.png")
    # Ground tile check: 2x2 repeat shows any seam.
    tiles = []
    for name in ["grass_01", "grass_02", "grass_03", "soil", "moss", "dirt", "wheat"]:
        im = Image.open(OUT / (name + ".png")).convert("RGB").resize((256, 256))
        tiled = Image.new("RGB", (512, 512))
        for tx in range(2):
            for ty in range(2):
                tiled.paste(im, (tx * 256, ty * 256))
        tiles.append(tiled)
    grid = Image.new("RGB", (512 * 3, 512 * 2))
    for i, tile in enumerate(tiles):
        grid.paste(tile, ((i % 3) * 512, (i // 3) * 512))
    grid.save(PREVIEW / "ground_tiles.png")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    written = []
    for name in ["grass_01", "grass_02", "grass_03", "soil", "moss", "dirt", "wheat"]:
        written.append(ground_texture(name))
    written.append(base_texture("grass_01", "base_meadow"))
    written.append(base_texture("wheat", "base_wheat"))
    written.append(base_texture("moss", "base_wetland"))
    written.append(patch_texture("soil", "patch_soil", 11))
    written.append(patch_texture("moss", "patch_moss", 23))
    written.append(patch_texture("grass_01", "patch_grass", 37))
    written.append(pad_texture("pad_grass"))
    sprite("trees", ["tree_round", "tree_tall", "tree_old", "tree_fruit"], [320, 352, 320, 288])
    sprite("bushes", ["bush_round", "bush_dark", "bush_flower", "grass_tuft", "flower_patch", "fern"], [160] * 6)
    sprite(
        "props",
        ["prop_stones", "prop_boulder", "prop_stump", "prop_branch", "prop_barrel", "prop_crate"],
        [128, 160, 144, 144, 144, 144],
    )
    sprite("wetland", ["wet_mushroom", "wet_reeds", "wet_lily", "wet_stone", "wet_marsh", "wet_log"], [144, 176, 160, 160, 160, 176])
    sprite("farm", ["prop_fence", "prop_haystack", "prop_signpost", "prop_bucket"], [(208, 168), 176, (128, 168), 128])
    granary = fit(trim(key_background(load(SRC / "granary.png"))), 384, margin=0.02)
    granary.save(OUT / "bld_granary.png")
    written.append(OUT / "bld_granary.png")
    written += sorted(OUT.glob("*.png"))
    preview(sorted(set(written)))
    sizes = {p.name: p.stat().st_size for p in sorted(OUT.glob("*.png"))}
    print(json.dumps({"images": len(sizes), "bytes": sum(sizes.values()), "files": sizes}, indent=1, ensure_ascii=False))


if __name__ == "__main__":
    main()
