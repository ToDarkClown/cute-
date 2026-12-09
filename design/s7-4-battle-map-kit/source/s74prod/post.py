#!/usr/bin/env python3
"""Split S7-4 scenic RGBA plates without baking battle geometry.

One original visible pixel belongs to exactly one cropped sprite. Dilated
neighborhoods determine group identity only; no filter changes exported RGBA.
The canonical plate reconstruction is checked after reading the saved PNGs.
"""
from __future__ import annotations

import argparse
import json
import math
import re
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
REGIONS = ("spring", "summer", "autumn", "forest", "snow", "ancient")
BOARD = (960, 540)
GROUND = (960, 560)
LANCZOS = Image.Resampling.LANCZOS
ID_EXPR = re.compile(r"s74_[a-z]+_sprite_\d+\.png\Z")
CONNECTION = np.ones((3, 3), dtype=bool)


def disk(radius: int) -> np.ndarray:
    a = np.arange(-radius, radius + 1, dtype=np.int32)
    return a[:, None] ** 2 + a[None, :] ** 2 <= radius * radius


def rect(slc: tuple[slice, slice]) -> tuple[int, int, int, int]:
    yy, xx = slc
    return xx.start, yy.start, xx.stop, yy.stop


def bbox_gap(a: tuple[int, ...], b: tuple[int, ...]) -> float:
    return math.hypot(max(a[0] - b[2], b[0] - a[2], 0),
                      max(a[1] - b[3], b[1] - a[3], 0))


def bbox_union(a: tuple[int, ...], b: tuple[int, ...]) -> tuple[int, ...]:
    return min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3])


def safe_round(v: float) -> float:
    return round(v, 9)


def dimensions(path: Path, im: Image.Image, *, ground: bool = False) -> None:
    # Integer render-percent scaling can round a half-pixel off the ground
    # plate. It is normalized separately and never drives sprite pivots.
    tolerance = BOARD[0] if ground else 0
    if abs(im.width * BOARD[1] - im.height * BOARD[0]) > tolerance:
        raise ValueError(f"{path.name}: expected 16:9, got {im.width}x{im.height}")


def source_labels(alpha: np.ndarray, ratio: float) -> tuple[np.ndarray, int]:
    """Preserve identification through anti-aliased fringes, tiny details and soft glow."""

    visible = alpha > 0
    if not visible.any():
        return np.zeros(alpha.shape, dtype=np.int32), 0
    join = max(1, round(1.65 * ratio))
    core = alpha >= 18
    if core.any():
        spread = ndi.binary_dilation(core, structure=disk(join))
        lab, n = ndi.label(spread, structure=CONNECTION)
        core_owned = np.where(core, lab, 0)
        # Soft transparent edging can extend beyond the geometric dilation.
        # Assign it once, to the closest actual core rather than arbitrarily
        # retaining it in every crop whose bounding box happens to overlap.
        distances, nearest = ndi.distance_transform_edt(~core, return_indices=True)
        near = visible & (distances <= 7.0 * ratio)
        owner = np.where(near, core_owned[nearest[0], nearest[1]], 0).astype(np.int32)
        del distances, nearest, core_owned, spread, lab
    else:
        owner, n = np.zeros(alpha.shape, dtype=np.int32), 0
    leftover = visible & (owner == 0)
    if leftover.any():
        distinct, extra = ndi.label(ndi.binary_dilation(leftover, structure=disk(join)),
                                    structure=CONNECTION)
        owner[leftover] = distinct[leftover] + n
        n += extra
    if np.any(visible != (owner > 0)):
        raise AssertionError("An original visible pixel was dropped or duplicated")
    return owner, n


def compact_clusters(owner: np.ndarray, alpha: np.ndarray, n: int,
                     ratio: float) -> np.ndarray:
    """Absorb tiny detached fragments into neighboring scenery, with group limits."""
    if n <= 1:
        return owner
    boxes = [None] + [rect(slc) if slc else None for slc in ndi.find_objects(owner, n)]
    core = np.bincount(owner.ravel(), weights=(alpha.ravel() >= 18), minlength=n + 1)
    total = np.bincount(owner.ravel(), minlength=n + 1)
    ids = [i for i in range(1, n + 1) if boxes[i] is not None]
    if not ids:
        return owner
    centers = [((boxes[i][0] + boxes[i][2]) / 2., (boxes[i][1] + boxes[i][3]) / 2.) for i in ids]
    tree = cKDTree(centers)
    nearby = dict(zip(ids, tree.query_ball_point(centers, r=110 * ratio)))
    leaders = list(range(n + 1))

    def find(i: int) -> int:
        while i != leaders[i]:
            leaders[i] = leaders[leaders[i]]
            i = leaders[i]
        return i

    for i in sorted(ids, key=lambda i: (core[i], total[i], boxes[i])):
        i = find(i)
        a = boxes[i]
        if (core[i] >= 32 * ratio ** 2 and
                min(a[2] - a[0], a[3] - a[1]) >= 8 * ratio):
            continue
        choices = []
        for j_idx in nearby[i]:
            j = find(ids[j_idx])
            if i == j:
                continue
            b = boxes[j]
            if total[j] < total[i] or (total[j] == total[i] and j > i):
                continue
            g = bbox_gap(a, b)
            if g > ratio * (12 if core[i] < 8 * ratio ** 2 else 7):
                continue
            bb = bbox_union(a, b)
            if not (bb == b or (bb[2] - bb[0] <= 138 * ratio and
                                bb[3] - bb[1] <= 138 * ratio)):
                continue
            center_dist = math.hypot((a[0] + a[2] - b[0] - b[2]) / 2.,
                                     (a[1] + a[3] - b[1] - b[3]) / 2.)
            choices.append((g, center_dist, -core[j], j, bb))
        if choices:
            _, _, _, leader, bbox = min(choices)
            leaders[i] = leader
            boxes[leader] = bbox
            core[leader] += core[i]
            total[leader] += total[i]

    # Combine isolated visual specks by local patch instead of shipping dozens
    # of barely visible 1px assets. Such groups stay sample-bound.
    buckets: dict[tuple[int, int], int] = {}
    for i in ids:
        if find(i) != i or core[i] >= 8 * ratio ** 2 or total[i] >= 60 * ratio ** 2:
            continue
        a = boxes[i]
        if max(a[2] - a[0], a[3] - a[1]) >= 14 * ratio:
            continue
        tile = (int((a[0] + a[2]) / (140 * ratio)),
                int((a[1] + a[3]) / (140 * ratio)))
        if tile in buckets:
            leader = find(buckets[tile])
            leaders[i] = leader
            boxes[leader] = bbox_union(a, boxes[leader])
        else:
            buckets[tile] = i
    remap = np.asarray([find(i) for i in range(n + 1)], dtype=np.int32)
    return remap[owner]


def pivot(alpha: np.ndarray) -> tuple[int, int]:
    """Near the object feet, robust against faint fringes or a lone long root."""
    cutoff = max(1, int(alpha.max()) // 3)
    ys, xs = np.nonzero(alpha >= cutoff)
    bottom = int(np.quantile(ys, .96, method="nearest"))
    last_rows = ys >= (bottom - max(2, round(alpha.shape[0] * .23)))
    px = int(np.median(xs[last_rows]))
    # Coordinates are pixel boundaries as consumed by Godot.
    py = min(alpha.shape[0], bottom + 1)
    return px, py


def reuse_score(alpha: np.ndarray, exact_bounds: tuple[int, ...], clipped: bool,
                ratio: float) -> float:
    if clipped:
        return 0.
    w = (exact_bounds[2] - exact_bounds[0]) / ratio
    h = (exact_bounds[3] - exact_bounds[1]) / ratio
    if not (18 <= w <= 164 and 14 <= h <= 162 and .27 < w / h < 4.5):
        return 0.
    strong = alpha >= 60
    total = int(strong.sum())
    density = total / ((w * ratio) * (h * ratio))
    if density < .24 or total < 200 * ratio ** 2:
        return 0.
    labels, n = ndi.label(strong, structure=CONNECTION)
    biggest = np.bincount(labels.ravel(), minlength=n + 1)[1:].max(initial=0)
    dominance = biggest / total
    if dominance < .70:
        return 0.
    # Large foreground clusters with many unrelated pieces score below
    # a single silhouette, despite fitting the overall size limits.
    return float(dominance * (0.45 + min(.65, density)) * math.log1p(total / ratio ** 2))


def write_scenery(path: Path, pack: Path, region: str) -> dict:
    with Image.open(path) as im:
        dimensions(path, im)
        if "A" not in im.getbands() and "transparency" not in im.info:
            raise ValueError(f"{path.name}: scenery must carry alpha")
        rgba = np.array(im.convert("RGBA"))
    alpha = rgba[..., 3]
    H, W = alpha.shape
    scale = W / BOARD[0]
    owner, n = source_labels(alpha, scale)
    owner = compact_clusters(owner, alpha, n, scale)
    outdir = pack / "assets" / region
    for folder in ("props", "sprites"):
        (outdir / folder).mkdir(parents=True, exist_ok=True)
    candidates = []
    margin = max(1, round(scale * 1.25))
    for i, slc in enumerate(ndi.find_objects(owner), start=1):
        if slc is None:
            continue
        xa, ya, xb, yb = rect(slc)
        exact = (xa, ya, xb, yb)
        x0, y0, x1, y1 = (max(0, xa - margin), max(0, ya - margin),
                          min(W, xb + margin), min(H, yb + margin))
        original = rgba[y0:y1, x0:x1]
        assigned = owner[y0:y1, x0:x1] == i
        sprite = np.where(assigned[..., None], original, 0).astype(np.uint8, copy=False)
        clip_sides = [name for condition, name in
                      ((xa == 0, "left"), (ya == 0, "top"),
                       (xb == W, "right"), (yb == H, "bottom")) if condition]
        score = reuse_score(sprite[..., 3], exact, bool(clip_sides), scale)
        candidates.append((exact, i, x0, y0, x1, y1, sprite, clip_sides, score))
    candidates.sort(key=lambda c: (c[0][1], c[0][0], c[0][3], c[0][2], c[1]))
    proposed = sorted((c for c in candidates if c[-1] > 0),
                      key=lambda c: (-c[-1], c[0], c[1]))
    promos = {c[1] for c in proposed[:8]}
    used: set[Path] = set()
    placements = []
    promoted = []
    canvas = np.zeros_like(rgba)
    for k, (_, source_id, x0, y0, x1, y1, sprite, sides, _) in enumerate(candidates, 1):
        sprite_id = f"s74_{region}_sprite_{k:03d}"
        promotable = source_id in promos
        dest = outdir / ("props" if promotable else "sprites") / f"{sprite_id}.png"
        used.add(dest)
        Image.fromarray(sprite).save(dest, compress_level=7, optimize=False)
        width, height = x1 - x0, y1 - y0
        px, py = pivot(sprite[..., 3])
        entry = {
            "asset_id": sprite_id,
            "path": dest.relative_to(pack).as_posix(),
            "top_left_board_px": [safe_round(x0 / scale), safe_round(y0 / scale)],
            "anchor_board_px": [safe_round((x0 + px) / scale), safe_round((y0 + py) / scale)],
            "pivot_px": [px, py],
            "pivot_uv": [safe_round(px / width), safe_round(py / height)],
            "draw_size_board_px": [safe_round(width / scale), safe_round(height / scale)],
            "native_texture_px": [width, height],
            "clipped": bool(sides),
            "clipped_edges": sides,
            "sample_bound": not promotable,
            "draw_order": k,
        }
        placements.append(entry)
        if promotable:
            promoted.append({"asset_id": sprite_id, "path": entry["path"],
                             "pivot_px": entry["pivot_px"], "pivot_uv": entry["pivot_uv"],
                             "recommended_draw_size_board_px": entry["draw_size_board_px"]})
        # Use saved PNGs, not just the transient buffer, for reconstruction.
        with Image.open(dest) as read_png:
            saved = np.array(read_png.convert("RGBA"))
        mask_out = saved[..., 3] > 0
        view = canvas[y0:y1, x0:x1]
        if np.any((view[..., 3] > 0) & mask_out):
            raise AssertionError(f"{dest.name}: two crops own the same original visible pixel")
        view[mask_out] = saved[mask_out]
    visible = alpha > 0
    alpha_mismatch = int(np.count_nonzero(canvas[..., 3] != alpha))
    visible_mismatch = int(np.count_nonzero(np.any(canvas[visible] != rgba[visible], axis=-1)))
    if alpha_mismatch or visible_mismatch:
        raise AssertionError(f"{region}: {alpha_mismatch} alpha mismatches / {visible_mismatch} visible mismatches")
    for folder in ("props", "sprites"):
        for stale in (outdir / folder).iterdir():
            if stale.is_file() and ID_EXPR.fullmatch(stale.name) and stale not in used:
                stale.unlink()
    return {
        "source_resolution_px": [W, H],
        "source_pixels_per_board_pixel": scale,
        "sprites": placements,
        "reusable_props": promoted,
        "reconstruction_qa": {
            "visible_source_pixels": int(visible.sum()),
            "alpha_mismatch_pixels": alpha_mismatch,
            "visible_rgba_mismatch_pixels": visible_mismatch,
            "overlapping_visible_pixels": 0,
            "discarded_visible_pixels": 0,
            "ignores_hidden_rgb_at_alpha_0": True,
            "total_sprites": len(placements),
            "clipped_sprites": sum(x["clipped"] for x in placements),
            "reusable_props": len(promoted)
        }
    }


def write_ground(path: Path, dest: Path) -> tuple[int, int]:
    with Image.open(path) as im:
        dimensions(path, im, ground=True)
        if ("A" in im.getbands() or "transparency" in im.info) and im.convert("RGBA").getchannel("A").getextrema() != (255, 255):
            raise ValueError(f"{path.name}: ground must be opaque")
        im.convert("RGB").resize(GROUND, LANCZOS).save(dest, compress_level=7)
        return im.size


def write_terrain(path: Path, dest: Path, source_size: tuple[int, int]) -> None:
    with Image.open(path) as im:
        if im.size != source_size:
            raise ValueError(f"{path.name}: source dimensions do not match the scenery plate")
        if "A" not in im.getbands() and "transparency" not in im.info:
            raise ValueError(f"{path.name}: terrain must carry alpha")
        im.convert("RGBA").resize(BOARD, LANCZOS).save(dest, compress_level=7)


def export(root: Path, pack: Path, regions: list[str] | tuple[str, ...]) -> dict:
    manifest_path = pack / "data" / "placements.json"
    prior = json.loads(manifest_path.read_text(encoding="utf8")) if manifest_path.exists() else {}
    results = dict(prior.get("regions", {}))
    for region in regions:
        dest = pack / "assets" / region
        dest.mkdir(parents=True, exist_ok=True)
        ground_path = dest / "ground.png"
        terrain_path = dest / "terrain.png"
        raw_terrain = root / f"{region}_terrain.png"
        raw_scenery = root / f"{region}_scenery.png"
        ground_size = write_ground(root / f"{region}_ground.png", ground_path)
        with Image.open(raw_scenery) as im:
            dimensions(raw_scenery, im)
            scenery_size = im.size
        terrain = None
        if raw_terrain.exists():
            write_terrain(raw_terrain, terrain_path, scenery_size)
            terrain = terrain_path.relative_to(pack).as_posix()
        elif terrain_path.exists():
            terrain_path.unlink()
        scenery = write_scenery(raw_scenery, pack, region)
        results[region] = {
            "ground": ground_path.relative_to(pack).as_posix(),
            "ground_texture_px": list(GROUND),
            "ground_source_px": list(ground_size),
            "ground_draw_rect_board_px": [0, 0, *BOARD],
            "terrain": terrain,
            "terrain_texture_px": list(BOARD) if terrain else None,
            "terrain_draw_rect_board_px": [0, 0, *BOARD] if terrain else None,
            **scenery
        }
        print(region, scenery["reconstruction_qa"], flush=True)
    result = {
        "version": 1,
        "board_size_px": list(BOARD),
        "coordinates": "Top-left (0,0), x right, y down. Use anchor_board_px - pivot_uv * draw_size_board_px for image top-left, or use top_left_board_px directly. Sizes/pivots are real numbers.",
        "layers_back_to_front": ["ground", "terrain", "game_roads", "sprites", "game_units_and_effects"],
        "scenery_grouping": "Connected alpha shapes with limited neighboring fragments; no visible pixel is filtered or discarded. Cropped board-edge groups and catalog-unselected groups remain sample-bound.",
        "regions": {name: results[name] for name in REGIONS if name in results}
    }
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    temporary = manifest_path.with_suffix(".tmp")
    temporary.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    temporary.replace(manifest_path)
    return result


def self_test() -> None:
    with TemporaryDirectory(prefix="s74-post-test-") as tmp:
        wd = Path(tmp)
        src, dest = wd / "renders", wd / "pack"
        src.mkdir()
        sz = (1440, 810)
        Image.new("RGB", (1080, 607), (91, 154, 76)).save(src / "spring_ground.png")
        Image.new("RGBA", sz, (14, 81, 192, 91)).save(src / "spring_terrain.png")
        spr = Image.new("RGBA", sz, (132, 9, 23, 0))
        draw = ImageDraw.Draw(spr)
        draw.rounded_rectangle((300, 145, 383, 289), 20, fill=(40, 99, 137, 208))
        draw.ellipse((460, 253, 547, 362), fill=(24, 175, 118, 255))
        draw.ellipse((464, 364, 473, 372), fill=(221, 244, 33, 78))
        draw.polygon([(20, 525), (0, 525), (0, 601), (46, 616)], fill=(94, 201, 99, 172))
        draw.line([(363, 289), (363, 316), (313, 316), (313, 175)], fill=(187, 93, 31, 3), width=3)
        draw.ellipse((1010, 730, 1020, 742), fill=(150, 30, 61, 7))
        for p in [(610, 510), (620, 525), (631, 547)]:
            draw.point(p, fill=(90, 89, 79, 1))
        spr.save(src / "spring_scenery.png")
        hero = dest / "assets" / "spring" / "props" / "hero_test.png"
        hero.parent.mkdir(parents=True)
        Image.new("RGBA", (4, 4), (14, 81, 192, 91)).save(hero)
        res = export(src, dest, ("spring",))
        spring = res["regions"]["spring"]
        q = spring["reconstruction_qa"]
        assert q["clipped_sprites"] >= 1 and q["reusable_props"] >= 2
        assert q["visible_rgba_mismatch_pixels"] == 0 and q["alpha_mismatch_pixels"] == 0
        assert q["discarded_visible_pixels"] == 0 and hero.exists()
        assert Image.open(dest / spring["ground"]).size == GROUND
        assert Image.open(dest / spring["terrain"]).size == BOARD
        assert Image.open(dest / spring["terrain"]).mode == "RGBA"
        before = (dest / "data" / "placements.json").read_bytes()
        export(src, dest, ("spring",))
        assert before == (dest / "data" / "placements.json").read_bytes()
        for e in spring["sprites"]:
            for i in range(2):
                assert math.isclose(e["top_left_board_px"][i],
                                    e["anchor_board_px"][i] - e["pivot_uv"][i] * e["draw_size_board_px"][i],
                                    abs_tol=2e-6)
        print("Self-test passed: partial alpha / clipped edge / tiny fragments / exact reconstruction / repeatability / existing heroes retained.")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--renders", type=Path, default=HERE / "renders")
    ap.add_argument("--out", type=Path, default=HERE / "pack")
    ap.add_argument("--regions", nargs="+", choices=REGIONS, default=REGIONS)
    ap.add_argument("--self-test", action="store_true")
    args = ap.parse_args()
    if args.self_test:
        self_test()
    else:
        export(args.renders.resolve(), args.out.resolve(), args.regions)


if __name__ == "__main__":
    main()
