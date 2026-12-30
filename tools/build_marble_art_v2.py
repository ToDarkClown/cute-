"""连珠小径（祖玛）方向 C · 古园青苔石雕 V2.1 精致工艺美术构建管路。

输入 research/garden-guard/marble_v2/ 中的 AI 手绘原画：
  raw_bg_spring.jpg     春苔古石庭院 90° 正俯视原画
  raw_bg_night.jpg      灯会夜园古石庭院 90° 正俯视原画
  raw_totem_bunny.jpg   青苔石雕团子兔炮台（纯 #FF00FF 底）
  raw_portals_sheet.jpg 圆形石座 / 起点青苔石拱 / 终点石兔神龛拱（纯 #FF00FF 底）

输出到 game/assets/garden_guard_s5_marble_v2/：
  bg_spring.png         908x566 (2x FIELD 454x283) 春苔古园石庭
  bg_moss.png           908x566 深林翠苔石庭
  bg_autumn.png         908x566 暖秋落枫石庭
  bg_dusk.png           908x566 灯会夜园石庭
  track_stone_tex.png   256x256 无缝平铺手绘石材肌理（供 s5_marble_track.gdshader 采样）
  totem_bunny.png       256x256 居中对齐的纯俯视石雕团子兔炮台（朝上 -Y）
  totem_pedestal.png    160x160 圆形青苔石雕转盘底座
  portal_start_hood.png 144x144 起点青苔石拱顶罩（开口朝右 +X）
  portal_end_hood.png   144x144 终点石兔神龛顶罩（开口朝左 -X）
  cabinet_v2.png        960x800 (2x 480x400) 典藏工艺青苔石匣 + 雕花古黄铜包角 + 嵌入式翡翠玻璃仪表外框
"""
from __future__ import annotations

import hashlib
import json
import math
import os
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "research", "garden-guard", "marble_v2")
OUT = os.path.join(ROOT, "game", "assets", "garden_guard_s5_marble_v2")
PREVIEW = os.path.join(ROOT, "tmp", "marble_v2_preview.png")
os.makedirs(OUT, exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)

FIELD_2X = (908, 566)
CABINET_2X = (960, 800)


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def key_magenta(im: Image.Image, lo: float = 16.0, hi: float = 64.0) -> Image.Image:
    """把 #FF00FF 背景抠成透明，并做边缘洋红去溢色（despill），防止紫边。"""
    rgb = np.asarray(im.convert("RGB")).astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    mag = np.minimum(r, b) - g
    alpha = np.clip((hi - mag) / max(1.0, hi - lo), 0.0, 1.0)
    need_despill = (alpha < 0.99) | (mag > 8.0)
    r_clean = np.where(need_despill, np.minimum(r, g * 1.08 + 8.0), r)
    b_clean = np.where(need_despill, np.minimum(b, g * 1.06 + 6.0), b)
    fringe = (alpha > 0.02) & (alpha < 0.85)
    r_clean = np.where(fringe, r_clean * (0.82 + 0.18 * alpha), r_clean)
    g_clean = np.where(fringe, g * (0.85 + 0.15 * alpha), g)
    b_clean = np.where(fringe, b_clean * (0.82 + 0.18 * alpha), b_clean)
    out = np.dstack([
        np.clip(r_clean, 0, 255),
        np.clip(g_clean, 0, 255),
        np.clip(b_clean, 0, 255),
        np.clip(alpha * 255.0, 0, 255),
    ]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def keep_largest_component(im: Image.Image, thr: int = 40) -> Image.Image:
    arr = np.asarray(im).copy()
    mask = arr[:, :, 3] > thr
    h, w = mask.shape
    step = 2
    seen = np.zeros((h // step + 1, w // step + 1), dtype=bool)
    best: list[tuple[int, int]] = []
    for sy in range(0, h, step):
        for sx in range(0, w, step):
            gy, gx = sy // step, sx // step
            if not mask[sy, sx] or seen[gy, gx]:
                continue
            q = deque([(sy, sx)])
            seen[gy, gx] = True
            pts: list[tuple[int, int]] = []
            while q:
                y, x = q.popleft()
                pts.append((y, x))
                for dy, dx in ((step, 0), (-step, 0), (0, step), (0, -step)):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w:
                        ngy, ngx = ny // step, nx // step
                        if mask[ny, nx] and not seen[ngy, ngx]:
                            seen[ngy, ngx] = True
                            q.append((ny, nx))
            if len(pts) > len(best):
                best = pts
    keep = np.zeros_like(mask, dtype=bool)
    for y, x in best:
        keep[max(0, y - 2):min(h, y + step + 2), max(0, x - 2):min(w, x + step + 2)] = True
    arr[:, :, 3] = np.where(keep, arr[:, :, 3], 0)
    return Image.fromarray(arr, "RGBA")


def crop_to_aspect(im: Image.Image, target_w: int, target_h: int) -> Image.Image:
    w, h = im.size
    target_ratio = target_w / target_h
    cur_ratio = w / h
    if cur_ratio > target_ratio:
        new_w = int(round(h * target_ratio))
        x0 = (w - new_w) // 2
        im = im.crop((x0, 0, x0 + new_w, h))
    else:
        new_h = int(round(w / target_ratio))
        y0 = (h - new_h) // 2
        im = im.crop((0, y0, w, y0 + new_h))
    return im.resize((target_w, target_h), Image.Resampling.LANCZOS)


def apply_vignette(im: Image.Image, strength: float = 0.28, tint=(12, 18, 14)) -> Image.Image:
    arr = np.asarray(im.convert("RGB")).astype(np.float32)
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / w - 0.5) * 2.0
    ny = (yy / h - 0.5) * 2.0
    dist = np.sqrt(nx * nx * 0.85 + ny * ny * 1.15)
    v = np.clip((dist - 0.58) / 0.72, 0.0, 1.0) ** 1.65 * strength
    tint_arr = np.array(tint, dtype=np.float32)
    arr = arr * (1.0 - v[..., None]) + tint_arr * v[..., None]
    # Recessed stage well cast shadow inside playfield edges (top heavier than bottom)
    top_sh = np.clip(1.0 - yy / 26.0, 0.0, 1.0) ** 1.6 * 0.38
    side_sh = np.clip(1.0 - np.minimum(xx, w - 1 - xx) / 18.0, 0.0, 1.0) ** 1.6 * 0.28
    bot_sh = np.clip(1.0 - (h - 1 - yy) / 14.0, 0.0, 1.0) ** 1.6 * 0.22
    ao = np.maximum(np.maximum(top_sh, side_sh), bot_sh)
    arr = arr * (1.0 - ao[..., None])
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def build_track_stone_tex() -> str:
    """合成 256x256 严格周期无缝的多频雕刻石材矿物肌理（零接缝、零对称图案）。"""
    N = 256
    rng = np.random.default_rng(20261229)
    # Periodic 2D FFT spectral synthesis for isotropic natural stone mineral grain
    fy = np.fft.fftfreq(N)[:, None]
    fx = np.fft.fftfreq(N)[None, :]
    freq = np.sqrt(fx * fx + fy * fy)
    freq[0, 0] = 1.0
    # 1/f^1.15 stone mineral spectrum + fine chisel micro-detail
    amp = 1.0 / (freq ** 1.15)
    amp[0, 0] = 0.0
    phase = rng.uniform(0.0, 2.0 * math.pi, (N, N))
    spec = amp * (np.cos(phase) + 1j * np.sin(phase))
    f1 = np.fft.ifft2(spec).real
    f1 = (f1 - f1.mean()) / max(1e-5, f1.std())

    # Secondary moss/chisel pitting channel
    phase2 = rng.uniform(0.0, 2.0 * math.pi, (N, N))
    amp2 = 1.0 / (freq ** 0.85)
    amp2[0, 0] = 0.0
    f2 = np.fft.ifft2(amp2 * (np.cos(phase2) + 1j * np.sin(phase2))).real
    f2 = (f2 - f2.mean()) / max(1e-5, f2.std())

    # Subtle weathered stone color channels centered around mid-grey 128
    r = np.clip(128.0 + f1 * 26.0 + f2 * 10.0, 24, 232)
    g = np.clip(128.0 + f1 * 24.0 + f2 * 16.0, 24, 232)
    b = np.clip(128.0 + f1 * 25.0 + f2 * 8.0, 24, 232)
    out = np.dstack([r, g, b]).astype(np.uint8)
    out_path = os.path.join(OUT, "track_stone_tex.png")
    Image.fromarray(out, "RGB").save(out_path, optimize=True)
    return sha256_file(out_path)


def build_backdrops() -> dict[str, str]:
    spring_raw = Image.open(os.path.join(RAW, "raw_bg_spring.jpg")).convert("RGB")
    night_raw = Image.open(os.path.join(RAW, "raw_bg_night.jpg")).convert("RGB")

    sp = crop_to_aspect(spring_raw, *FIELD_2X)
    sp_arr = np.asarray(sp).astype(np.float32)
    sp_arr = np.clip(sp_arr * 0.86, 0, 255)
    bg_spring = apply_vignette(Image.fromarray(sp_arr.astype(np.uint8), "RGB"), 0.28, (14, 20, 14))
    bg_spring.save(os.path.join(OUT, "bg_spring.png"), optimize=True)

    moss_arr = np.asarray(sp).astype(np.float32)
    g_excess = np.clip(moss_arr[:, :, 1] - np.maximum(moss_arr[:, :, 0], moss_arr[:, :, 2]) * 0.92, 0.0, 80.0)
    m_r = moss_arr[:, :, 0] * 0.66
    m_g = moss_arr[:, :, 1] * 0.82 + g_excess * 0.55
    m_b = moss_arr[:, :, 2] * 0.84 + 6.0
    moss_rgb = np.clip(np.dstack([m_r, m_g, m_b]), 0, 255).astype(np.uint8)
    bg_moss = apply_vignette(Image.fromarray(moss_rgb, "RGB"), 0.34, (8, 22, 16))
    bg_moss.save(os.path.join(OUT, "bg_moss.png"), optimize=True)

    aut_arr = np.asarray(sp).astype(np.float32)
    leaf_mask = np.clip((aut_arr[:, :, 1] - aut_arr[:, :, 0] * 0.85) / 38.0, 0.0, 1.0)
    a_r = aut_arr[:, :, 0] * 0.96 + leaf_mask * 34.0 + 6.0
    a_g = aut_arr[:, :, 1] * 0.83 + leaf_mask * 8.0
    a_b = aut_arr[:, :, 2] * 0.64 - leaf_mask * 12.0
    aut_rgb = np.clip(np.dstack([a_r, a_g, a_b]), 0, 255).astype(np.uint8)
    bg_autumn = apply_vignette(Image.fromarray(aut_rgb, "RGB"), 0.30, (24, 15, 10))
    bg_autumn.save(os.path.join(OUT, "bg_autumn.png"), optimize=True)

    dk = crop_to_aspect(night_raw, *FIELD_2X)
    dk_arr = np.asarray(dk).astype(np.float32)
    warm = np.clip((dk_arr[:, :, 0] - dk_arr[:, :, 2] - 25.0) / 110.0, 0.0, 1.0)
    dk_arr[:, :, 0] = np.clip(dk_arr[:, :, 0] * 0.94 + warm * 24.0, 0, 255)
    dk_arr[:, :, 1] = np.clip(dk_arr[:, :, 1] * 0.95 + warm * 14.0, 0, 255)
    dk_arr[:, :, 2] = np.clip(dk_arr[:, :, 2] * 0.98, 0, 255)
    bg_dusk = apply_vignette(Image.fromarray(dk_arr.astype(np.uint8), "RGB"), 0.24, (8, 12, 22))
    bg_dusk.save(os.path.join(OUT, "bg_dusk.png"), optimize=True)

    return {
        "bg_spring.png": sha256_file(os.path.join(OUT, "bg_spring.png")),
        "bg_moss.png": sha256_file(os.path.join(OUT, "bg_moss.png")),
        "bg_autumn.png": sha256_file(os.path.join(OUT, "bg_autumn.png")),
        "bg_dusk.png": sha256_file(os.path.join(OUT, "bg_dusk.png")),
    }


def add_soft_shadow(im: Image.Image, offset=(3, 5), blur=5, alpha=0.45) -> Image.Image:
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    a = im.split()[3]
    black = Image.new("RGBA", im.size, (8, 12, 9, int(255 * alpha)))
    sh.paste(black, offset, a)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(sh)
    out.alpha_composite(im)
    return out


def build_sprites() -> tuple[dict[str, str], dict]:
    metrics: dict = {}

    totem_raw = Image.open(os.path.join(RAW, "raw_totem_bunny.jpg"))
    totem_keyed = keep_largest_component(key_magenta(totem_raw, lo=16.0, hi=64.0))
    bbox = totem_keyed.getbbox()
    cropped = totem_keyed.crop(bbox)
    cw, ch = cropped.size

    target_h = 198
    scale = target_h / ch
    nw = int(round(cw * scale))
    nh = int(round(ch * scale))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    rgb_r, a_r = resized.convert("RGB"), resized.split()[3]
    rgb_r = ImageEnhance.Contrast(rgb_r).enhance(1.08)
    resized = Image.merge("RGBA", (*rgb_r.split(), a_r))

    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    ox = (256 - nw) // 2
    oy = int(round((256 - nh) * 0.5))
    canvas.alpha_composite(resized, (ox, oy))

    arr = np.asarray(canvas)
    ys, xs = np.where(arr[:, :, 3] > 128)
    top_y, bot_y = int(ys.min()), int(ys.max())
    span_y = bot_y - top_y
    span_x = int(xs.max()) - int(xs.min())
    pivot_y = top_y + span_y * 0.555
    seat_y = top_y + span_y * 0.088
    socket_y = top_y + span_y * 0.722
    eye_y = top_y + span_y * 0.348
    eye_dx = span_x * 0.148

    shift_y = int(round(128.0 - pivot_y))
    if top_y + shift_y < 10:
        shift_y = 10 - top_y
    centered = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    centered.alpha_composite(canvas, (0, shift_y))
    centered.save(os.path.join(OUT, "totem_bunny.png"), optimize=True)

    metrics["totem_bunny"] = {
        "canvas": 256,
        "pivot": [128, 128],
        "top_margin": int(top_y + shift_y),
        "bot_margin": int(255 - (bot_y + shift_y)),
        "seat_offset_y": round((seat_y + shift_y) - 128.0, 2),
        "socket_offset_y": round((socket_y + shift_y) - 128.0, 2),
        "eye_offset_y": round((eye_y + shift_y) - 128.0, 2),
        "eye_offset_x": round(eye_dx, 2),
    }

    sheet_raw = Image.open(os.path.join(RAW, "raw_portals_sheet.jpg"))
    sw, sh = sheet_raw.size
    slices = [
        ("totem_pedestal.png", (0, 0, int(sw * 0.345), sh), 160, 138, True),
        ("portal_start_hood.png", (int(sw * 0.345), 0, int(sw * 0.655), sh), 144, 124, True),
        ("portal_end_hood.png", (int(sw * 0.655), 0, sw, sh), 144, 126, True),
    ]

    hashes = {"totem_bunny.png": sha256_file(os.path.join(OUT, "totem_bunny.png"))}
    for fname, box, out_sz, fit_sz, with_shadow in slices:
        part = sheet_raw.crop(box)
        keyed = keep_largest_component(key_magenta(part, lo=16.0, hi=64.0))
        pb = keyed.getbbox()
        pc = keyed.crop(pb)
        pw, ph = pc.size
        sc = min(fit_sz / pw, fit_sz / ph)
        rw, rh = int(round(pw * sc)), int(round(ph * sc))
        pr = pc.resize((rw, rh), Image.Resampling.LANCZOS)
        rgb_p, a_p = pr.convert("RGB"), pr.split()[3]
        rgb_p = ImageEnhance.Contrast(rgb_p).enhance(1.08)
        pr = Image.merge("RGBA", (*rgb_p.split(), a_p))
        dst = Image.new("RGBA", (out_sz, out_sz), (0, 0, 0, 0))
        px = (out_sz - rw) // 2
        py = (out_sz - rh) // 2
        dst.alpha_composite(pr, (px, py))
        if with_shadow:
            dst = add_soft_shadow(dst, offset=(2, 4), blur=4, alpha=0.44)
        dst.save(os.path.join(OUT, fname), optimize=True)
        hashes[fname] = sha256_file(os.path.join(OUT, fname))
        metrics[fname] = {"canvas": out_sz, "placed_size": [rw, rh], "placed_at": [px, py]}

    return hashes, metrics


# ---------------------------------------------------------------- Scheme A Obsidian-Jade Stone & Antique-Gold Filigree Cabinet Frame

def _rounded_rect_sdf(w: int, h: int, x0: float, y0: float, x1: float, y1: float, r: float) -> np.ndarray:
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    hx, hy = (x1 - x0) * 0.5 - r, (y1 - y0) * 0.5 - r
    dx, dy = np.abs(xx - cx) - hx, np.abs(yy - cy) - hy
    return np.sqrt(np.maximum(dx, 0.0) ** 2 + np.maximum(dy, 0.0) ** 2) + np.minimum(np.maximum(dx, dy), 0.0) - r


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    denom = edge1 - edge0
    if abs(denom) < 1e-6:
        return (x >= edge0).astype(np.float32)
    t = np.clip((x - edge0) / denom, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _draw_gold_inlay(im: Image.Image, box: tuple[int, int, int, int], r: int,
                     width: int = 2, bright=(234, 210, 148), dark=(132, 104, 50),
                     groove_alpha: int = 140) -> None:
    draw = ImageDraw.Draw(im, "RGBA")
    x0, y0, x1, y1 = box
    draw.rounded_rectangle((x0 - 1, y0 - 1, x1 + 1, y1 + 1), radius=r + 1, outline=(14, 20, 16, groove_alpha), width=width + 2)
    draw.rounded_rectangle((x0, y0, x1, y1), radius=r, outline=(*dark, 240), width=width)
    draw.rounded_rectangle((x0, y0, x1 - 1, y1 - 1), radius=r, outline=(*bright, 238), width=max(1, width - 1))


def _draw_artnouveau_corner(im: Image.Image, cx: int, cy: int, sx: int, sy: int, scale: float = 1.0) -> None:
    """绘制纤细精雕的新艺术古金卷草花丝包角（2x 视网膜精度）。"""
    draw = ImageDraw.Draw(im, "RGBA")
    g_shine = (250, 234, 182, 250)
    g_hi = (232, 206, 138, 248)
    g_mid = (188, 154, 86, 245)
    g_dk = (92, 68, 28, 240)
    ink = (20, 26, 20, 215)

    def pt(dx: float, dy: float) -> tuple[float, float]:
        return (cx + sx * dx * scale, cy + sy * dy * scale)

    outer = [pt(3, 66), pt(3, 20), pt(8, 10), pt(20, 3), pt(74, 3)]
    draw.line(outer, fill=ink, width=7, joint="curve")
    draw.line(outer, fill=g_mid, width=4, joint="curve")
    draw.line([pt(4, 62), pt(4, 19), pt(19, 4), pt(70, 4)], fill=g_hi, width=2, joint="curve")

    inner = [pt(13, 44), pt(13, 22), pt(22, 13), pt(48, 13)]
    draw.line(inner, fill=ink, width=5, joint="curve")
    draw.line(inner, fill=g_mid, width=2, joint="curve")
    draw.line([pt(14, 40), pt(14, 21), pt(21, 14), pt(44, 14)], fill=g_shine, width=1, joint="curve")

    dia = [pt(13, 5), pt(22, 13), pt(13, 22), pt(5, 13)]
    draw.polygon(dia, fill=g_mid, outline=ink)
    draw.polygon([pt(13, 8), pt(19, 13), pt(13, 19), pt(8, 13)], fill=g_shine)

    for bx, by, r in ((34, 13, 3.2), (13, 34, 3.2), (58, 4, 3.4), (4, 54, 3.4)):
        p = pt(bx, by)
        draw.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=g_hi, outline=g_dk, width=1)


def _draw_organic_moss_tufts(im: Image.Image, positions: list[tuple[int, int, float]]) -> None:
    """在四隅石缝轻点几簇自然鲜苔与微小白花（克制呼应庭院，绝不遮挡文字与边框金线）。"""
    overlay = Image.new("RGBA", im.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay, "RGBA")
    rng = np.random.default_rng(7719)
    for cx, cy, rad in positions:
        for _ in range(10):
            ox, oy = rng.uniform(-rad * 0.9, rad * 0.9), rng.uniform(-rad * 0.55, rad * 0.55)
            rr = rng.uniform(rad * 0.28, rad * 0.58)
            draw.ellipse((cx + ox - rr, cy + oy - rr + 2, cx + ox + rr, cy + oy + rr + 2), fill=(22, 36, 18, 155))
        for _ in range(14):
            ox, oy = rng.uniform(-rad * 0.85, rad * 0.85), rng.uniform(-rad * 0.5, rad * 0.5)
            rr = rng.uniform(rad * 0.22, rad * 0.48)
            col = (int(rng.uniform(74, 108)), int(rng.uniform(118, 154)), int(rng.uniform(50, 74)), 235)
            draw.ellipse((cx + ox - rr, cy + oy - rr, cx + ox + rr, cy + oy + rr), fill=col)
        for _ in range(8):
            ox, oy = rng.uniform(-rad * 0.65, rad * 0.55), rng.uniform(-rad * 0.45, rad * 0.2)
            rr = rng.uniform(rad * 0.14, rad * 0.28)
            draw.ellipse((cx + ox - rr, cy + oy - rr, cx + ox + rr, cy + oy + rr), fill=(158, 190, 96, 220))
        if rng.random() > 0.35:
            fx, fy = cx + rng.uniform(-rad * 0.45, rad * 0.45), cy + rng.uniform(-rad * 0.25, rad * 0.25)
            for ang in (0.0, 1.57, 3.14, 4.71):
                px, py = fx + math.cos(ang) * 3.4, fy + math.sin(ang) * 3.4
                draw.ellipse((px - 2.6, py - 2.6, px + 2.6, py + 2.6), fill=(248, 242, 220, 248))
            draw.ellipse((fx - 1.8, fy - 1.8, fx + 1.8, fy + 1.8), fill=(232, 188, 78, 255))
    im.alpha_composite(overlay)


def build_cabinet_v2() -> str:
    """构建 960x800 (2x 480x400) 新方案 A · 玄岩青苔金丝匣：
    手凿玄青岩雕石砌块 + 3D 左上光倒角 + 双道香槟古金细丝 + 新艺术卷草包角 + 四隅微苔白花 + 侧边镶金玉石灯座。
    顶栏与底栏留白通透，不烘焙笨重黑框，由 Godot 绘制无重框浮雕字、六角玉徽、表冠条与凹刻流金槽。
    """
    W, H = CABINET_2X
    FX0, FY0, FX1, FY1 = 26, 112, 934, 678
    OUTER_R = 28
    INNER_R = 14

    outer_sdf = _rounded_rect_sdf(W, H, 0, 0, W - 1, H - 1, OUTER_R)
    inner_sdf = _rounded_rect_sdf(W, H, FX0, FY0, FX1, FY1, INNER_R)

    # 1. Tile seamless mineral stone grain from track_stone_tex.png
    tex = Image.open(os.path.join(OUT, "track_stone_tex.png")).convert("RGB")
    tw, th = tex.size
    tiled = Image.new("RGB", (W, H))
    for ty in range(0, H, th):
        for tx in range(0, W, tw):
            tiled.paste(tex, (tx, ty))
    grain = (np.asarray(tiled).astype(np.float32) - 128.0) / 128.0

    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    cloud = (
        np.sin(xx * 0.011 + yy * 0.007) * 0.45
        + np.sin(xx * 0.023 - yy * 0.019 + 1.3) * 0.35
        + np.cos(xx * 0.006 - yy * 0.013 + 2.4) * 0.30
    )
    stone = np.zeros((H, W, 3), dtype=np.float32)
    stone[:, :, 0] = 126.0 + cloud * 11.0 + grain[:, :, 0] * 26.0
    stone[:, :, 1] = 130.0 + cloud * 11.0 + grain[:, :, 1] * 26.0
    stone[:, :, 2] = 114.0 + cloud * 9.0 + grain[:, :, 2] * 22.0
    sun = np.clip(1.0 - (xx / W * 0.52 + yy / H * 0.70), 0.0, 1.0)
    stone[:, :, 0] += sun * 20.0
    stone[:, :, 1] += sun * 19.0
    stone[:, :, 2] += sun * 13.0
    shade = np.clip((xx / W * 0.35 + yy / H * 0.65) - 0.35, 0.0, 1.0)
    stone *= (1.0 - shade[..., None] * 0.24)
    stone = np.clip(stone, 0, 255)

    # 2. Grade into deep obsidian-moss carved mineral slate (#26312a -> #18211c)
    rgb = np.zeros_like(stone)
    rgb[:, :, 0] = stone[:, :, 0] * 0.30 + 6.0
    rgb[:, :, 1] = stone[:, :, 1] * 0.37 + 10.0
    rgb[:, :, 2] = stone[:, :, 2] * 0.33 + 9.0

    # 3. Hand-chiseled ashlar stone blocks with subtle organic wobble & soft bevel catchlights
    rng = np.random.default_rng(11)
    wob_x = np.sin(yy * 0.095 + 0.4) * 1.4 + np.sin(yy * 0.23 + 1.9) * 0.7
    wob_y = np.sin(xx * 0.085 + 0.8) * 1.2 + np.sin(xx * 0.21 + 2.5) * 0.6
    top_cuts = [0, 140, 296, 480, 664, 820, W]
    for i in range(len(top_cuts) - 1):
        x0, x1 = top_cuts[i], top_cuts[i + 1]
        tint = rng.uniform(-4.5, 4.5)
        m = (yy < FY0) & (xx >= x0 + wob_x) & (xx < x1 + wob_x)
        rgb[m, 0] += tint * 1.05
        rgb[m, 1] += tint * 1.00
        rgb[m, 2] += tint * 0.88
    bot_cuts = [0, 178, 368, 592, 782, W]
    for i in range(len(bot_cuts) - 1):
        x0, x1 = bot_cuts[i], bot_cuts[i + 1]
        tint = rng.uniform(-4.5, 4.5)
        m = (yy > FY1) & (xx >= x0 + wob_x) & (xx < x1 + wob_x)
        rgb[m, 0] += tint * 1.05
        rgb[m, 1] += tint * 1.00
        rgb[m, 2] += tint * 0.88

    groove = np.zeros((H, W), dtype=np.float32)
    catch = np.zeros((H, W), dtype=np.float32)
    for cx in top_cuts[1:-1]:
        d = xx - (cx + wob_x)
        in_band = _smoothstep(FY0 + 2, FY0 - 8, yy) * _smoothstep(6, 16, yy)
        groove = np.maximum(groove, np.exp(-(d ** 2) / 3.8) * in_band)
        catch = np.maximum(catch, np.exp(-((d - 2.6) ** 2) / 3.2) * in_band)
    for cx in bot_cuts[1:-1]:
        d = xx - (cx + wob_x)
        in_band = _smoothstep(FY1 - 2, FY1 + 8, yy) * _smoothstep(H - 6, H - 16, yy)
        groove = np.maximum(groove, np.exp(-(d ** 2) / 3.8) * in_band)
        catch = np.maximum(catch, np.exp(-((d - 2.6) ** 2) / 3.2) * in_band)
    for cy in (205, 330, 470, 595):
        d = yy - (cy + wob_y)
        in_side = np.maximum(_smoothstep(FX0 + 1, FX0 - 4, xx), _smoothstep(FX1 - 1, FX1 + 4, xx))
        groove = np.maximum(groove, np.exp(-(d ** 2) / 3.4) * in_side)
        catch = np.maximum(catch, np.exp(-((d - 2.4) ** 2) / 2.8) * in_side)
    rgb = np.clip(rgb * (1.0 - groove[..., None] * 0.38) + catch[..., None] * 25.5, 0, 255)

    # 4. Crisp 3D directional top-left stone bevel lighting
    h_out = _smoothstep(0.0, -13.0, outer_sdf)
    h_in = _smoothstep(0.0, 11.0, inner_sdf)
    gy, gx = np.gradient(np.minimum(h_out, h_in))
    ndotl = (-gx * 0.65 - gy * 0.76) * 4.56
    lit, dark = np.maximum(ndotl, 0.0), np.maximum(-ndotl, 0.0)
    rgb[:, :, 0] += lit * 44.0 - dark * 48.0
    rgb[:, :, 1] += lit * 45.0 - dark * 46.0
    rgb[:, :, 2] += lit * 36.0 - dark * 40.0
    rgb = np.clip(rgb, 0, 255)

    frame = Image.fromarray(rgb.astype(np.uint8), "RGB").convert("RGBA")
    draw = ImageDraw.Draw(frame, "RGBA")

    # 5. Outer carved silhouette + double museum-grade brushed champagne-gold hairline inlays
    draw.rounded_rectangle((1, 1, W - 2, H - 2), radius=OUTER_R, outline=(10, 15, 12, 255), width=4)
    draw.rounded_rectangle((5, 5, W - 6, H - 6), radius=OUTER_R - 4, outline=(128, 148, 130, 105), width=1)
    _draw_gold_inlay(frame, (11, 11, W - 12, H - 12), r=OUTER_R - 10, width=2, bright=(234, 210, 148), dark=(132, 104, 50))
    _draw_gold_inlay(frame, (FX0 - 4, FY0 - 4, FX1 + 3, FY1 + 3), r=INNER_R + 3, width=2, bright=(232, 206, 142), dark=(126, 98, 46))

    # 6. Discreet corner moss buds & Art-Nouveau botanical gold corner filigree (3 corners; BR left clear for resize grip!)
    _draw_organic_moss_tufts(frame, [(38, 22, 9.0), (W - 38, 22, 8.5), (36, H - 20, 8.5)])
    _draw_artnouveau_corner(frame, 6, 6, 1, 1, 1.0)
    _draw_artnouveau_corner(frame, W - 7, 6, -1, 1, 1.0)
    _draw_artnouveau_corner(frame, 6, H - 7, 1, -1, 1.0)

    # 7. Side-rail vertical inlaid gold filigree & 4 cabochon bezel sockets per side
    # Logical coords: x=6.5 & 473.5, y=127.5, 172.5, 217.5, 262.5 -> @2x y=255, 345, 435, 525
    for sx in (13, W - 13):
        draw.line([(sx, 225), (sx, 555)], fill=(224, 196, 130, 105), width=2)
        for sy in (255, 345, 435, 525):
            draw.ellipse((sx - 8, sy - 8, sx + 8, sy + 8), fill=(18, 24, 19, 230))
            draw.ellipse((sx - 6.8, sy - 6.8, sx + 6.8, sy + 6.8), fill=(224, 196, 130, 248), outline=(78, 56, 24, 245), width=1)
            draw.ellipse((sx - 4.4, sy - 4.4, sx + 4.4, sy + 4.4), fill=(44, 82, 58, 255))
            draw.ellipse((sx - 2.6, sy - 3.0, sx + 0.4, sy - 0.2), fill=(210, 246, 218, 205))

    # 8. Final anti-aliased outer rounded silhouette & clean inner playfield cutout
    f_arr = np.asarray(frame).copy()
    outer_a = _smoothstep(1.2, -1.2, outer_sdf)
    inner_a = _smoothstep(-0.8, 1.2, inner_sdf)
    f_arr[:, :, 3] = np.clip(f_arr[:, :, 3].astype(np.float32) * outer_a * inner_a, 0, 255).astype(np.uint8)
    f_arr[0:6, 0:6, 3] = 0
    f_arr[0:6, W - 6:W, 3] = 0
    f_arr[H - 6:H, 0:6, 3] = 0
    f_arr[H - 6:H, W - 6:W, 3] = 0

    for cx, cy in ((2, 2), (4, 4), (W - 3, 2), (W - 5, 4), (2, H - 3), (W - 3, H - 3)):
        assert f_arr[cy, cx, 3] == 0, f"Corner ({cx},{cy}) must be transparent!"

    out_im = Image.fromarray(f_arr, "RGBA")
    out_path = os.path.join(OUT, "cabinet_v2.png")
    out_im.save(out_path, optimize=True)
    return sha256_file(out_path)


def build_contact_preview(metrics: dict) -> None:
    canvas = Image.new("RGBA", (960, 800), (20, 24, 22, 255))
    bg = Image.open(os.path.join(OUT, "bg_spring.png")).convert("RGBA")
    canvas.alpha_composite(bg, (26, 112))
    ped = Image.open(os.path.join(OUT, "totem_pedestal.png")).resize((132, 132), Image.Resampling.LANCZOS)
    canvas.alpha_composite(ped, (480 - 66, 394 - 66))
    tot = Image.open(os.path.join(OUT, "totem_bunny.png")).resize((156, 156), Image.Resampling.LANCZOS)
    canvas.alpha_composite(tot, (480 - 78, 394 - 78))
    cab = Image.open(os.path.join(OUT, "cabinet_v2.png"))
    canvas.alpha_composite(cab, (0, 0))
    canvas.save(PREVIEW)


def main() -> None:
    hashes: dict[str, str] = {}
    hashes.update(build_backdrops())
    hashes["track_stone_tex.png"] = build_track_stone_tex()
    sprite_hashes, metrics = build_sprites()
    hashes.update(sprite_hashes)
    hashes["cabinet_v2.png"] = build_cabinet_v2()
    build_contact_preview(metrics)

    policy = {
        "policy_version": 1,
        "id": "s5_marble_v2",
        "note": "连珠小径（祖玛）方向 C · 古园青苔石雕与典藏工艺 V2.1 雕花石框美术资产：纯 90° 正俯视手绘古石庭院、无缝石材轨道肌理、青苔石雕团子兔炮台、圆形石座、双层遮挡石拱出入口及雕花古黄铜包角+嵌入式翡翠玻璃仪表机台外框。",
        "generator": "Nano Banana ImageGen 原画（保存于 research/garden-guard/marble_v2/）+ tools/build_marble_art_v2.py 本地抠图、无缝肌理与工艺外框合成",
        "build": "tools/build_marble_art_v2.py",
        "provenance": "四张原画（春苔庭院、灯会夜园、石雕团子兔炮台、底座与双石拱）全部由本项目原创生成后经本地 Python 管路去底、无缝纹理提取与工艺外框合成，未使用第三方游戏素材；统一 90° 俯视角与左上暖光。",
        "images": dict(sorted(hashes.items())),
    }
    policy_path = os.path.join(ROOT, "tools", "policy_garden_guard_s5_marble_v2.json")
    with open(policy_path, "w", encoding="utf-8") as f:
        json.dump(policy, f, ensure_ascii=False, indent=1)
        f.write("\n")

    print("Built marble_v2 assets:", len(hashes))
    print(json.dumps(metrics, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
