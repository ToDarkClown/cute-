"""Unified hue-harmonized cel-shaded polish (1.A style) + hand-drawn Scarecrow figurine assembler
for all 11 Garden Guard B-tier active skill PNG sheets.

Usage:
    python tools/build_skill_contact_atlas.py <raw-dir> <out-dir> [--inspect <inspect-dir>]
"""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image, ImageFilter, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
TILE = 256

# (name, cols, rows, cool_ink, warm_ink, blur_r, outline_cap, outer_base, outer_body)
SHEET_SPECS = [
    ("cart_charge_b", 4, 4, (96.0, 42.0, 22.0),  (96.0, 42.0, 22.0),  1.12, 0.80, 0.44, 0.52),
    ("cart_impact_b", 4, 4, (92.0, 38.0, 20.0),  (92.0, 38.0, 20.0),  1.12, 0.80, 0.44, 0.52),
    ("soup_heal_b",   5, 4, (30.0, 74.0, 52.0),  (108.0, 62.0, 24.0), 1.12, 0.80, 0.44, 0.52),
    ("rake_gale_b",   5, 4, (36.0, 76.0, 54.0),  (92.0, 48.0, 28.0),  1.15, 0.78, 0.42, 0.54),
    ("straw_drop_b",  6, 3, (96.0, 56.0, 28.0),  (96.0, 56.0, 28.0),  1.12, 0.80, 0.44, 0.52),
    ("straw_hit_b",   7, 2, (94.0, 44.0, 20.0),  (94.0, 44.0, 20.0),  1.12, 0.80, 0.44, 0.52),
    ("drum_aura_b",   5, 4, (94.0, 30.0, 26.0),  (104.0, 46.0, 20.0), 1.12, 0.80, 0.44, 0.52),
    ("drum_volley_b", 4, 4, (104.0, 46.0, 20.0), (94.0, 30.0, 26.0),  1.12, 0.80, 0.44, 0.52),
    ("quiet_snap_b",  6, 3, (46.0, 28.0, 74.0),  (58.0, 34.0, 88.0),  1.12, 0.80, 0.44, 0.52),
    ("repair_mend_b", 6, 3, (32.0, 78.0, 48.0),  (102.0, 58.0, 24.0), 1.12, 0.80, 0.44, 0.52),
]


def box_sum3(mask: np.ndarray) -> np.ndarray:
    p = np.pad(mask.astype(np.int32), 1, mode="constant")
    return (
        p[:-2, :-2] + p[:-2, 1:-1] + p[:-2, 2:]
        + p[1:-1, :-2] + p[1:-1, 1:-1] + p[1:-1, 2:]
        + p[2:, :-2] + p[2:, 1:-1] + p[2:, 2:]
    )


def polish_cell(
    cell: Image.Image,
    cool_ink: tuple[float, float, float],
    warm_ink: tuple[float, float, float],
    blur_r: float = 1.12,
    outline_cap: float = 0.80,
    outer_base: float = 0.44,
    outer_body: float = 0.52,
) -> Image.Image:
    arr = np.array(cell, dtype=np.uint8)
    alpha = arr[:, :, 3]
    peak_a = int(alpha.max())
    if peak_a < 14:
        return Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))

    frame_opacity = min(1.0, peak_a / 245.0)
    norm_a = np.clip(alpha.astype(np.float32) / max(1.0, float(peak_a)), 0.0, 1.0)

    solid = norm_a >= 0.22
    keep = solid & (box_sum3(solid) >= 3)
    rgb = arr[:, :, :3].copy()
    clean_norm = np.where(keep, norm_a, 0.0)
    cleaned_u8 = np.clip(clean_norm * 255.0, 0, 255).astype(np.uint8)

    filled_rgb = rgb.copy()
    filled_mask = clean_norm >= 0.22
    for _ in range(3):
        empty = ~filled_mask
        if not np.any(empty):
            break
        acc = np.zeros((TILE, TILE, 3), dtype=np.float32)
        cnt = np.zeros((TILE, TILE), dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sh_m = np.roll(np.roll(filled_mask, dy, axis=0), dx, axis=1)
            sh_c = np.roll(np.roll(filled_rgb, dy, axis=0), dx, axis=1)
            acc += sh_c * sh_m[:, :, None]
            cnt += sh_m.astype(np.float32)
        upd = empty & (cnt > 0)
        filled_rgb[upd] = np.clip(acc[upd] / cnt[upd, None], 0, 255).astype(np.uint8)
        filled_mask |= upd

    a_img = Image.fromarray(cleaned_u8, mode="L")
    smooth_a = np.array(a_img.filter(ImageFilter.GaussianBlur(radius=blur_r)), dtype=np.float32) / 255.0
    cel_alpha = np.clip((smooth_a - 0.25) / 0.34, 0.0, 1.0)

    med_rgb = np.array(Image.fromarray(filled_rgb, mode="RGB").filter(ImageFilter.MedianFilter(3)), dtype=np.float32)
    base_rgb = filled_rgb.astype(np.float32) * 0.62 + med_rgb * 0.38

    r_ch = base_rgb[:, :, 0]
    g_ch = base_rgb[:, :, 1]
    warmth = np.clip((r_ch - g_ch * 0.86) / 65.0, 0.0, 1.0)
    c_ink = np.array(cool_ink, dtype=np.float32)[None, None, :]
    w_ink = np.array(warm_ink, dtype=np.float32)[None, None, :]
    local_ink = c_ink * (1.0 - warmth[:, :, None]) + w_ink * warmth[:, :, None]

    dilated_u8 = np.array(a_img.filter(ImageFilter.MaxFilter(3)), dtype=np.uint8)
    outer_blur = np.array(
        Image.fromarray(dilated_u8, mode="L").filter(ImageFilter.GaussianBlur(radius=0.95)),
        dtype=np.float32,
    ) / 255.0
    outer_alpha = np.clip((outer_blur - 0.26) / 0.32, 0.0, 1.0)

    inner_core = np.clip((smooth_a - 0.50) / 0.22, 0.0, 1.0)
    solid_body = np.clip((smooth_a - 0.34) / 0.30, 0.0, 1.0)
    outline_mix = np.clip(outer_alpha * (1.0 - inner_core) * (0.28 + 0.58 * solid_body) * frame_opacity, 0.0, outline_cap)

    out_rgb = base_rgb * (1.0 - outline_mix[:, :, None]) + local_ink * outline_mix[:, :, None]

    luma = (0.299 * out_rgb[:, :, 0] + 0.587 * out_rgb[:, :, 1] + 0.114 * out_rgb[:, :, 2]) / 255.0
    glow_boost = np.clip((luma - 0.72) / 0.28, 0.0, 1.0) * 14.0
    out_rgb = np.clip(out_rgb + glow_boost[:, :, None], 0.0, 255.0)

    final_a = np.maximum(outer_alpha * (outer_base + outer_body * solid_body), cel_alpha * 0.96) * frame_opacity
    final_a[:2, :] = 0
    final_a[-2:, :] = 0
    final_a[:, :2] = 0
    final_a[:, -2:] = 0

    out = np.zeros((TILE, TILE, 4), dtype=np.uint8)
    out[:, :, :3] = np.clip(out_rgb, 0, 255).astype(np.uint8)
    out[:, :, 3] = np.clip(final_a * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def draw_cute_scarecrow() -> Image.Image:
    """4x supersampled (512->128) storybook cel-shaded mini slingshot scarecrow matching Garden Guard's cozy art."""
    S = 512
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    INK = (82, 48, 30, 255)
    WOOD_MID = (168, 114, 70, 255)
    WOOD_SHADE = (132, 84, 48, 255)
    WOOD_HI = (206, 152, 102, 255)
    STRAW_MAIN = (242, 200, 102, 255)
    STRAW_SHADE = (212, 156, 62, 255)
    STRAW_HI = (255, 236, 166, 255)
    CLOTH = (248, 232, 198, 255)
    CLOTH_SHADE = (224, 198, 156, 255)
    SCARF = (218, 86, 66, 255)
    SCARF_SHADE = (176, 56, 44, 255)
    TUNIC = (122, 168, 102, 255)
    TUNIC_SHADE = (88, 132, 74, 255)

    d.rounded_rectangle([232, 338, 280, 466], radius=14, fill=WOOD_MID, outline=INK, width=10)
    d.rectangle([258, 344, 274, 458], fill=WOOD_SHADE)
    d.rectangle([238, 346, 248, 456], fill=WOOD_HI)

    d.rounded_rectangle([126, 268, 386, 308], radius=16, fill=WOOD_MID, outline=INK, width=10)
    for dy, dx in ((-14, -22), (0, -28), (14, -20)):
        d.polygon([(132, 288 + dy // 2), (96 + dx // 2, 284 + dy), (126, 296 + dy // 2)], fill=STRAW_MAIN, outline=INK)

    body_pts = [(190, 262), (322, 262), (338, 368), (174, 368)]
    d.polygon(body_pts, fill=TUNIC, outline=INK)
    d.polygon([(264, 266), (318, 266), (332, 364), (274, 364)], fill=TUNIC_SHADE)
    d.line(body_pts + [body_pts[0]], fill=INK, width=10, joint="curve")
    d.rounded_rectangle([176, 336, 336, 360], radius=10, fill=STRAW_SHADE, outline=INK, width=8)
    d.rounded_rectangle([200, 296, 232, 326], radius=6, fill=CLOTH_SHADE, outline=INK, width=6)

    d.polygon([(204, 254), (308, 254), (256, 308)], fill=SCARF)
    d.polygon([(256, 254), (308, 254), (256, 308)], fill=SCARF_SHADE)
    d.line([(204, 254), (308, 254), (256, 308), (204, 254)], fill=INK, width=9, joint="curve")
    d.polygon([(284, 268), (334, 294), (314, 324), (268, 290)], fill=SCARF)
    d.line([(284, 268), (334, 294), (314, 324), (268, 290)], fill=INK, width=8, joint="curve")

    d.ellipse([174, 134, 338, 268], fill=CLOTH, outline=INK, width=10)
    d.arc([182, 142, 330, 260], start=15, end=125, fill=CLOTH_SHADE, width=16)
    d.ellipse([212, 194, 234, 218], fill=INK)
    d.ellipse([278, 194, 300, 218], fill=INK)
    d.ellipse([216, 198, 224, 206], fill=(255, 252, 240, 255))
    d.ellipse([282, 198, 290, 206], fill=(255, 252, 240, 255))
    d.line([(208, 188), (236, 194)], fill=INK, width=7)
    d.line([(304, 188), (276, 194)], fill=INK, width=7)
    d.ellipse([194, 216, 218, 232], fill=(244, 168, 146, 190))
    d.ellipse([294, 216, 318, 232], fill=(244, 168, 146, 190))
    d.arc([238, 212, 274, 238], start=18, end=162, fill=INK, width=6)

    d.ellipse([108, 114, 404, 178], fill=STRAW_MAIN, outline=INK, width=10)
    d.arc([120, 124, 392, 170], start=10, end=170, fill=STRAW_SHADE, width=14)
    crown_pts = [(164, 136), (192, 62), (320, 62), (348, 136)]
    d.polygon(crown_pts, fill=STRAW_MAIN)
    d.polygon([(268, 66), (318, 66), (344, 134), (282, 134)], fill=STRAW_SHADE)
    d.polygon([(194, 68), (238, 68), (218, 132), (174, 132)], fill=STRAW_HI)
    d.line(crown_pts + [crown_pts[0]], fill=INK, width=10, joint="curve")
    d.rounded_rectangle([168, 116, 344, 140], radius=10, fill=SCARF, outline=INK, width=8)
    d.polygon([(318, 118), (366, 72), (382, 92), (336, 126)], fill=(124, 198, 92, 255))
    d.line([(318, 118), (366, 72), (382, 92), (336, 126), (318, 118)], fill=INK, width=7, joint="curve")

    sling_pts = [((382, 294), (382, 232)), ((382, 236), (350, 186)), ((382, 236), (416, 186))]
    for p0, p1 in sling_pts:
        d.line([p0, p1], fill=INK, width=28)
    for p0, p1 in sling_pts:
        d.line([p0, p1], fill=WOOD_HI, width=14)
    d.line([(354, 192), (384, 212), (412, 192)], fill=(214, 92, 68, 255), width=9)
    d.ellipse([368, 198, 400, 228], fill=(255, 224, 114, 255), outline=INK, width=7)
    d.ellipse([375, 204, 385, 214], fill=(255, 252, 232, 255))

    return img.resize((128, 128), Image.Resampling.LANCZOS)


def make_inspection(sheet: Image.Image, title: str, cols: int, rows: int) -> Image.Image:
    w, h = sheet.size
    bg = Image.new("RGBA", (w, h), (190, 212, 174, 255))
    draw = ImageDraw.Draw(bg)
    for r in range(rows):
        y0 = r * TILE
        draw.rectangle([0, y0 + TILE // 2 - 34, w, y0 + TILE // 2 + 34], fill=(214, 198, 174, 255))
        draw.line([0, y0, w, y0], fill=(150, 168, 138, 255), width=1)
    for c in range(cols):
        draw.line([c * TILE, 0, c * TILE, h], fill=(150, 168, 138, 255), width=1)
    bg.alpha_composite(sheet)
    draw = ImageDraw.Draw(bg)
    for idx in range(cols * rows):
        draw.text(((idx % cols) * TILE + 8, (idx // cols) * TILE + 6), f"{title} #{idx:02d}", fill=(52, 42, 34, 255))
    return bg.convert("RGB")


def main() -> None:
    parser = argparse.ArgumentParser(description="Polish all 10 B-tier active skill sheets + render Scarecrow figurine.")
    parser.add_argument("raw_dir", type=Path, help="Directory containing *_raw.png from tools/bake_active_skill_fx.mjs")
    parser.add_argument("out_dir", type=Path, nargs="?", default=ROOT / "game/assets/garden_guard/active_skill_fx")
    parser.add_argument("--inspect", type=Path, default=None, help="Optional directory to write meadow-preview inspection sheets")
    args = parser.parse_args()

    args.out_dir.mkdir(parents=True, exist_ok=True)
    if args.inspect:
        args.inspect.mkdir(parents=True, exist_ok=True)

    for name, cols, rows, c_ink, w_ink, blur_r, cap, o_base, o_body in SHEET_SPECS:
        raw = Image.open(args.raw_dir / f"{name}_raw.png").convert("RGBA")
        assert raw.size == (cols * TILE, rows * TILE), f"{name}: unexpected size {raw.size}"
        polished = Image.new("RGBA", raw.size, (0, 0, 0, 0))
        for idx in range(cols * rows):
            x0, y0 = (idx % cols) * TILE, (idx // cols) * TILE
            polished.paste(polish_cell(raw.crop((x0, y0, x0 + TILE, y0 + TILE)), c_ink, w_ink, blur_r, cap, o_base, o_body), (x0, y0))
        out_path = args.out_dir / f"{name}.png"
        polished.save(out_path, optimize=True)
        if args.inspect:
            make_inspection(polished, name.upper(), cols, rows).save(args.inspect / f"inspect_{name}.jpg", quality=92)
        print(f"Polished {out_path.name} ({out_path.stat().st_size} B)")

    scarecrow = draw_cute_scarecrow()
    sc_out = args.out_dir / "straw_scarecrow_b.png"
    scarecrow.save(sc_out, optimize=True)
    if args.inspect:
        sc_bg = Image.new("RGBA", (256, 256), (190, 212, 174, 255))
        sc_bg.alpha_composite(scarecrow.resize((256, 256), Image.Resampling.LANCZOS))
        sc_bg.convert("RGB").save(args.inspect / "inspect_straw_scarecrow_b.jpg", quality=93)
    print(f"Rendered {sc_out.name} ({sc_out.stat().st_size} B)")


if __name__ == "__main__":
    main()
