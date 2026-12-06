"""接种子第三轮美术：新筐子原画加工 + 种子局部精修。

输入 tmp/seed_art_raw/ 里的原画，输出 game/assets/garden_guard_s5_seed_v2/：
  backdrop.png        1440 宽的田园插画，裁成 6:5
  basket_back.png     篮身后半（后侧篮口 + 内壁），种子画在它上面
  basket_front.png    前侧篮壁 + 前侧篮口，盖住种子
  cloth_well_*.png    篮口内衬布（红 / 绿 / 金），带褶皱与内壁阴影
  cloth_drape_*.png   翻在篮沿外的布边（红 / 绿 / 金）
  cloth_drape_shadow.png  布边落在藤编上的投影
  seed_*.png          五颗种子，统一 96x96 画布

所有分层都从同一张篮子原画切出，透视和光照不会打架。
第三轮更换了篮子原画（更饱满、粗藤条、哑光蜂蜜色），篮口几何按新原画重新量：
原图裁切后 1232x860，篮口内椭圆 (613, 272) rx=428 ry=180。
显示宽度定成 115.14，使视觉开口半宽刚好等于判定半宽 40。
"""
from __future__ import annotations

import json
import os
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "tmp", "seed_art_raw")
RAW_V3 = os.path.join(RAW, "v3")
WORK = os.path.join(ROOT, "tmp", "seed_art_work")
OUT = os.path.join(ROOT, "game", "assets", "garden_guard_s5_seed_v2")
os.makedirs(WORK, exist_ok=True)
os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------- 通用工具


def key_magenta(path: str, soft: float = 34.0) -> Image.Image:
    """把 #FF00FF 底色抠成透明，并压掉边缘的洋红溢色。"""
    im = Image.open(path).convert("RGB")
    a = np.asarray(im).astype(np.int16)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    magenta = np.minimum(r, b) - g
    alpha = np.clip((soft - magenta) / soft, 0.0, 1.0)
    arr = a.copy()
    edge = alpha < 0.995
    arr[:, :, 0] = np.where(edge, np.minimum(arr[:, :, 0], arr[:, :, 1] + 14), arr[:, :, 0])
    arr[:, :, 2] = np.where(edge, np.minimum(arr[:, :, 2], arr[:, :, 1] + 9), arr[:, :, 2])
    out = np.dstack([np.clip(arr, 0, 255), alpha * 255.0]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def trim(im: Image.Image, pad: int = 0) -> Image.Image:
    box = im.getbbox()
    im = im.crop(box)
    if pad:
        canvas = Image.new("RGBA", (im.size[0] + pad * 2, im.size[1] + pad * 2), (0, 0, 0, 0))
        canvas.alpha_composite(im, (pad, pad))
        im = canvas
    return im


def largest_component_alpha(im: Image.Image, threshold: int = 100) -> Image.Image:
    """只保留最大的不透明连通域，去掉水印与零散残留。"""
    a = np.asarray(im).copy()
    mask = a[:, :, 3] > threshold
    h, w = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    best: list[tuple[int, int]] = []
    for sy in range(0, h, 3):
        for sx in range(0, w, 3):
            if not mask[sy, sx] or seen[sy, sx]:
                continue
            q = deque([(sy, sx)])
            seen[sy, sx] = True
            pts: list[tuple[int, int]] = []
            while q:
                y, x = q.popleft()
                pts.append((y, x))
                for dy, dx in ((3, 0), (-3, 0), (0, 3), (0, -3)):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
            if len(pts) > len(best):
                best = pts
    keep = np.zeros_like(mask, dtype=bool)
    for y, x in best:
        keep[y:y + 3, x:x + 3] = True
    a[:, :, 3] = np.where(keep, a[:, :, 3], 0)
    return Image.fromarray(a, "RGBA")


def boost_saturation(im: Image.Image, sat: float, contrast: float) -> Image.Image:
    """提高饱和度与对比，让浅色种子在小尺寸下也读得出颜色。"""
    a = np.asarray(im).astype(np.float32) / 255.0
    rgb, alpha = a[:, :, :3], a[:, :, 3:4]
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    rgb = np.clip(lum[..., None] + (rgb - lum[..., None]) * sat, 0.0, 1.0)
    rgb = np.clip((rgb - 0.5) * contrast + 0.5, 0.0, 1.0)
    return Image.fromarray((np.dstack([rgb, alpha]) * 255).astype(np.uint8), "RGBA")


def fit_canvas(im: Image.Image, size: tuple[int, int], margin: float = 0.06) -> Image.Image:
    """等比放进指定画布，留出统一边距；保证五颗种子的相对体量一致。"""
    w, h = size
    inner = (int(w * (1 - margin * 2)), int(h * (1 - margin * 2)))
    scale = min(inner[0] / im.size[0], inner[1] / im.size[1])
    resized = im.resize((max(1, int(im.size[0] * scale)), max(1, int(im.size[1] * scale))), Image.LANCZOS)
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.alpha_composite(resized, ((w - resized.size[0]) // 2, (h - resized.size[1]) // 2))
    return canvas


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / max(1e-6, (e1 - e0)), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------- 背景

def build_backdrop() -> None:
    src = Image.open(os.path.join(RAW, "A_hand_painted_storybook_game__2026-12-04T04-18-25.png")).convert("RGB")
    # 3:2 原画裁成 6:5：左侧留出大树，右侧保留农舍，右边多余的第二栋房和右下角水印一并切掉。
    crop_h = src.size[1]
    crop_w = int(round(crop_h * 6 / 5))
    x0 = 86
    crop = src.crop((x0, 0, x0 + crop_w, crop_h))
    # 2 倍逻辑分辨率（480x400 -> 960x800），实际窗口 1.5~2.5 倍缩放都还有余量。
    crop = crop.resize((960, 800), Image.LANCZOS)
    crop = grade_backdrop(crop)
    crop.save(os.path.join(OUT, "backdrop.png"))
    crop.save(os.path.join(WORK, "backdrop_preview.png"))


def grade_backdrop(im: Image.Image) -> Image.Image:
    """统一调色：顶部晨雾把树冠推远、底部压暗托住操作区、轻微柔焦让画面退到篮子后面。"""
    w, h = im.size
    arr = np.asarray(im).astype(np.float32) / 255.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    v = yy / float(h)
    haze = np.clip(1.0 - v / 0.52, 0.0, 1.0) ** 1.35
    haze = haze * (0.26 + 0.06 * np.clip(1.0 - np.abs(xx / w - 0.5) * 1.6, 0.0, 1.0))
    haze_col = np.array([1.0, 0.972, 0.902], dtype=np.float32)
    arr = arr * (1.0 - haze[..., None] * 0.55) + haze_col * (haze[..., None] * 0.55)
    # 底部压暗
    bottom = np.clip((v - 0.74) / 0.26, 0.0, 1.0) ** 1.5
    arr = arr * (1.0 - bottom[..., None] * 0.16)
    # 四角轻压
    edge = np.clip(np.minimum.reduce([xx / w, 1.0 - xx / w, yy / h, 1.0 - yy / h]) / 0.10, 0.0, 1.0)
    arr = arr * (0.94 + 0.06 * edge[..., None])
    out = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGB")
    return out.filter(ImageFilter.GaussianBlur(0.9))


# ---------------------------------------------------------------- 篮子

BASKET_SRC = os.path.join(RAW_V3, "basket_plump.png")
# 原图裁切后的篮口内椭圆（脚本按暗腔自动落在这一带，数值为人工复核）。
CX, CY = 613.0, 272.0
RX_IN, RY_IN = 428.0, 180.0
# 显示宽度：内半宽 40 -> 外宽 115.14（内半宽占外宽的 428/1232）。
DISPLAY_W = 40.0 * 1232.0 / 428.0
TEX_W = 360
# 前侧布边压过篮口的宽度（原图像素）。
DRAPE_DEPTH = 86.0


def basket_cut() -> Image.Image:
    src = largest_component_alpha(key_magenta(BASKET_SRC))
    im = trim(src, pad=4)
    return im


def build_basket() -> dict:
    im = basket_cut()
    im.save(os.path.join(WORK, "basket_cut.png"))
    arr = np.asarray(im).astype(np.float32)
    alpha = arr[:, :, 3] / 255.0
    h, w = alpha.shape
    off = 4.0
    cx, cy = CX + off, CY + off
    ys = np.arange(h, dtype=np.float32)[:, None]
    xs = np.arange(w, dtype=np.float32)[None, :]
    dx = (xs - cx) / RX_IN
    curve = cy + RY_IN * np.sqrt(np.clip(1.0 - dx * dx, 0.0, 1.0))
    front = smoothstep(-1.6, 1.6, ys - curve)
    front_a = alpha * front
    back_a = alpha * (1.0 - front)

    back = arr.copy()
    back[:, :, 3] = back_a * 255.0
    front_im_arr = arr.copy()
    front_im_arr[:, :, 3] = front_a * 255.0
    back_im = Image.fromarray(np.clip(back, 0, 255).astype(np.uint8), "RGBA")
    front_im = Image.fromarray(np.clip(front_im_arr, 0, 255).astype(np.uint8), "RGBA")

    scale = TEX_W / float(w)
    size = (TEX_W, int(round(h * scale)))
    back_im = back_im.resize(size, Image.LANCZOS)
    front_im = front_im.resize(size, Image.LANCZOS)
    back_im.save(os.path.join(OUT, "basket_back.png"))
    front_im.save(os.path.join(OUT, "basket_front.png"))

    meta = {
        "scale": scale,
        "size": [w, h],
        "out_size": list(size),
        "rim_center_src": [cx, cy],
        "rim_center_out": [cx * scale, cy * scale],
        "rx_in": RX_IN * scale,
        "ry_in": RY_IN * scale,
        "display_w": DISPLAY_W,
        "open_half_display": RX_IN * scale * DISPLAY_W / TEX_W,
        "bottom_out": (h - 1) * scale,
        "drape_depth": DRAPE_DEPTH * scale,
    }
    with open(os.path.join(WORK, "basket_meta.json"), "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=2)
    return meta


# ---------------------------------------------------------------- 布料

CLOTH_TINTS = {
    "red": ((248, 114, 92), (150, 46, 42), (255, 208, 162)),
    "green": ((130, 190, 112), (60, 110, 62), (214, 240, 168)),
    "gold": ((255, 198, 76), (182, 112, 20), (255, 240, 170)),
}


def cloth_field(im: Image.Image, box: tuple[int, int, int, int]) -> np.ndarray:
    patch = im.crop(box).convert("RGB").resize((512, 512), Image.LANCZOS)
    a = np.asarray(patch).astype(np.float32) / 255.0
    lum = a[:, :, 0] * 0.30 + a[:, :, 1] * 0.59 + a[:, :, 2] * 0.11
    lum = (lum - lum.mean()) / max(1e-4, lum.std())
    return np.clip(0.52 + lum * 0.30, 0.14, 1.0)


def sample_grid(field: np.ndarray, xs: np.ndarray, ys: np.ndarray) -> np.ndarray:
    h, w = field.shape
    return field[np.clip(ys, 0, h - 1).astype(np.int32), np.clip(xs, 0, w - 1).astype(np.int32)]


def drape_geometry(meta: dict, ww: int, hh: int, rx: float, ry: float, center_y: float | None = None):
    """前翻边的几何：返回 (口沿前曲线, 布边下沿, 翻折起点)。"""
    xs = np.arange(ww, dtype=np.float32)[None, :]
    dxn = (xs - (ww - 1) / 2.0) / rx
    center_y = (hh - 1) / 2.0 if center_y is None else center_y
    front_curve = center_y + ry * np.sqrt(np.clip(1.0 - dxn * dxn, 0.0, 1.0))
    depth = meta["drape_depth"]
    # 下沿带 5 段很浅的波浪，像布料压出来的褶
    wave = 2.0 * np.sin(dxn * np.pi * 3.0 + 0.7) + 1.1 * np.sin(dxn * np.pi * 6.0 + 2.2)
    dip = 1.0 - 0.10 * np.clip(-dxn, 0.0, 1.0)
    edge = front_curve + depth * (0.58 + 0.40 * np.sqrt(np.clip(1.0 - dxn * dxn, 0.0, 1.0))) * dip + wave
    front_top = front_curve - depth * 0.42
    return front_curve, edge, front_top


def cloth_shading(meta: dict) -> tuple[np.ndarray, np.ndarray]:
    """返回篮口内衬的 (遮罩, 亮度)，都在输出贴图坐标系。"""
    rx = meta["rx_in"]
    ry = meta["ry_in"]
    pad = 8
    ww = int(round(rx * 2 + pad * 2))
    hh = int(round(ry * 2 + pad * 2))
    yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32)
    nx = (xx - (ww - 1) / 2.0) / rx
    ny = (yy - (hh - 1) / 2.0) / ry
    r2 = nx * nx + ny * ny
    mask = np.clip((1.0 - r2) * ry * 0.9, 0.0, 1.0)

    # 布面高度：中间凹下去（碗形），叠三道从口沿向中心的褶。
    bowl = 0.55 * (1.0 - np.clip(r2, 0.0, 1.0))
    theta = np.arctan2(ny, nx)
    folds = np.zeros_like(bowl)
    for freq, amp, phase in [(3.0, 0.150, 0.6), (5.0, 0.075, 2.1), (7.0, 0.034, 4.4)]:
        folds += amp * np.sin(theta * freq + phase) * np.clip(r2 * 1.4, 0.0, 1.0)
    # 前侧布面向下翻，褶皱更强
    folds += 0.11 * np.exp(-((nx + 0.1) ** 2 * 3.0 + (ny - 0.60) ** 2 * 3.6)) * np.sin(nx * 8.0)
    height = bowl + folds

    gy, gx = np.gradient(height)
    # 换算到归一化坐标的斜率：height 的变化率要乘回椭圆半径
    gx = gx * rx
    gy = gy * ry
    # 左上光：法线 (-gx, -gy, 1)，光向 (-0.62, -0.55)
    light = np.clip(1.0 - gx * 0.62 - gy * 0.55, 0.30, 1.90)
    lum = 0.60 + 0.34 * light
    # 褶脊的一道柔和高光，布面才有起伏
    lum += np.clip(light - 1.15, 0.0, 0.6) * 0.22
    # 褶谷压暗、褶脊提亮：让褶皱有明确的"线"，而不是一团模糊的明暗
    fold_amt = np.clip(folds / 0.16, -1.0, 1.0)
    radial = np.clip(r2 * 1.6, 0.0, 1.0)
    lum *= 1.0 - 0.16 * np.clip(-fold_amt, 0.0, 1.0) * radial
    lum += 0.10 * np.clip(fold_amt, 0.0, 1.0) * radial
    # 四条主褶：游戏尺寸下也要读得出来，所以给明确的褶线和受光面
    for ang in (-2.30, -0.85, 0.55, 2.15):
        d = np.arctan2(np.sin(theta - ang), np.cos(theta - ang))
        valley = np.exp(-((d / 0.15) ** 2)) * radial
        crest = np.exp(-(((d - 0.20) / 0.13) ** 2)) * radial
        lum *= 1.0 - 0.20 * valley
        lum += 0.08 * crest
    # 靠后侧内壁压暗：布从口沿垂下去，远处落在阴影里
    lum *= 1.0 - 0.38 * np.clip(-ny, 0.0, 1.0) ** 1.15
    # 靠前侧口沿也压一点，留出布的厚度
    lum *= 1.0 - 0.12 * np.clip(ny, 0.0, 1.0) ** 2
    # 外侧一圈接触阴影，布才不是"贴在洞口的色块"
    lum *= 1.0 - 0.34 * np.clip((r2 - 0.66) / 0.34, 0.0, 1.0) ** 1.2
    lum = np.clip(lum, 0.08, 1.15)
    return mask, lum


def build_cloth(meta: dict) -> None:
    src = Image.open(os.path.join(RAW, "A_close_up_flat_top_down_view__2026-12-04T04-18-54.png")).convert("RGB")
    field = cloth_field(src, (60, 90, 700, 780))
    rx, ry = meta["rx_in"], meta["ry_in"]
    pad = 8
    ww = int(round(rx * 2 + pad * 2))
    hh = int(round(ry * 2 + pad * 2))
    yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32)
    nx = (xx - (ww - 1) / 2.0) / rx
    ny = (yy - (hh - 1) / 2.0) / ry
    r2 = nx * nx + ny * ny
    mask, lum = cloth_shading(meta)

    # 布料本身的经纬：频率低、对比低，只用来破掉纯色
    weave = 1.0 + 0.034 * np.sin(xx * 1.7 + yy * 0.3) * np.sin(yy * 1.5) + 0.018 * np.sin(yy * 3.1)
    # 真实亚麻布当褶皱底：先降到低分辨率再插值，只保留大褶，不带细碎噪点
    small = Image.fromarray((field * 255).astype(np.uint8), "L").resize((96, 96), Image.LANCZOS)
    small = small.filter(ImageFilter.GaussianBlur(1.4)).resize((ww, hh), Image.BILINEAR)
    linen = np.asarray(small).astype(np.float32) / 255.0
    r2c = np.clip(r2, 0.0, 1.0)
    lum2 = lum * weave * (0.62 + 0.62 * (linen - 0.5)) * (0.75 + 0.25 * r2c)
    # 放射状褶线：布被篮口收拢，褶从口沿往中心汇
    theta = np.arctan2(ny, nx)
    creases = np.zeros_like(lum2)
    for ang in (-2.55, -1.35, -0.35, 0.55, 1.65, 2.55):
        d = np.abs(np.arctan2(np.sin(theta - ang), np.cos(theta - ang)))
        creases += np.exp(-((d / 0.085) ** 2)) * np.clip(r2 * 1.5, 0.0, 1.0)
    lum2 *= 1.0 - 0.18 * np.clip(creases, 0.0, 1.0)

    front_curve, drape_edge, front_top = drape_geometry(meta, ww, hh, rx, ry)
    # 翻边要垂到篮口外面，画布向下加高，篮口中心仍在 (ww/2, hh/2)
    extra = int(round(meta["drape_depth"] + 14.0))
    dh = hh + extra
    dy2, dx2 = np.mgrid[0:dh, 0:ww].astype(np.float32)
    nx2 = (dx2 - (ww - 1) / 2.0) / rx
    ny2 = (dy2 - (hh - 1) / 2.0) / ry
    fc2, de2, ft2 = drape_geometry(meta, ww, dh, rx, ry, center_y=(hh - 1) / 2.0)
    drape = np.clip((de2 - dy2) / 1.6, 0.0, 1.0)
    drape *= np.clip((dy2 - ft2) / 2.0, 0.0, 1.0)
    drape *= np.clip(1.0 - np.abs(nx2) * 1.02, 0.0, 1.0) ** 0.35
    t = np.clip((dy2 - ft2) / np.maximum(1.0, de2 - ft2), 0.0, 1.0)

    for name, (light, dark, glow) in CLOTH_TINTS.items():
        lo = np.array(dark, dtype=np.float32) / 255.0
        hi = np.array(light, dtype=np.float32) / 255.0
        k = np.clip((lum2 - 0.16) / 0.92, 0.0, 1.0)[..., None]
        rgb = lo + (hi - lo) * k
        # 前侧布面的一道柔光：布鼓起来才会被光照到
        sweep = np.exp(-((nx + 0.18) ** 2 * 2.4 + (ny - 0.5) ** 2 * 3.0)) * 0.20
        rgb = np.clip(rgb + sweep[..., None] * np.array(glow, dtype=np.float32) / 255.0, 0.0, 1.0)
        # 暗部收一点冷色，红布才有酒红层次而不是一块纯红
        shadow = np.clip(1.0 - lum2 * 1.35, 0.0, 0.5)[..., None]
        rgb = np.clip(rgb * (1.0 - shadow * 0.30) + np.array([0.06, 0.02, 0.04], dtype=np.float32) * shadow * 0.45, 0.0, 1.0)
        rgba = np.dstack([rgb, mask]).astype(np.float32)
        im = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA")
        im = im.resize((int(ww * 2.0), int(hh * 2.0)), Image.LANCZOS)
        im.save(os.path.join(OUT, f"cloth_well_{name}.png"))

        # 前翻边：单独一层，画在前壁之上。t=0 是翻折处，t=1 是布边下沿。
        drape_lum = (1.00 - 0.26 * t) + 0.09 * np.exp(-((t - 0.13) ** 2) * 46.0) - 0.12 * smoothstep(0.84, 1.0, t)
        dk = np.clip((drape_lum - 0.12) / 0.95, 0.0, 1.0)[..., None]
        d_rgb = lo + (hi - lo) * dk
        # 布边下沿一条更亮的细线，表现布料的厚度
        hem = np.exp(-((t - 0.94) ** 2) * 900.0)[..., None]
        d_rgb = np.clip(d_rgb * (1.0 - hem * 0.10) + hem * np.array(glow, dtype=np.float32) / 255.0 * 0.35, 0.0, 1.0)
        d_rgba = np.dstack([d_rgb, np.clip(drape, 0.0, 1.0)]).astype(np.float32)
        d_im = Image.fromarray((d_rgba * 255).astype(np.uint8), "RGBA")
        d_im = d_im.resize((int(ww * 2.0), int(dh * 2.0)), Image.LANCZOS)
        d_im.save(os.path.join(OUT, f"cloth_drape_{name}.png"))

    # 翻边落在藤编上的投影：一条柔和的暗带，画在翻边下面
    band = np.clip((dy2 - de2) / 1.2, 0.0, 1.0) * np.clip((de2 + 12.0 - dy2) / 12.0, 0.0, 1.0)
    band *= np.clip(1.0 - np.abs(nx2) * 1.02, 0.0, 1.0) ** 0.35
    shadow = band * 0.40
    sh = Image.fromarray((np.dstack([np.zeros_like(shadow)] * 3 + [shadow]) * 255).astype(np.uint8), "RGBA")
    sh = sh.resize((int(ww * 2.0), int(dh * 2.0)), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.2))
    sh.save(os.path.join(OUT, "cloth_drape_shadow.png"))

    with open(os.path.join(WORK, "cloth_meta.json"), "w", encoding="utf-8") as fh:
        json.dump({"well_pad": pad, "well_size": [ww, hh], "drape_size": [ww, dh]}, fh, indent=2)


# ---------------------------------------------------------------- 种子

SEEDS = {
    "red": "A_single_game_item_sprite_on_a_2026-12-04T04-21-16.png",
    "green": "A_single_game_item_sprite_on_a_2026-12-04T04-19-31.png",
    "gold": "A_single_game_item_sprite_on_a_2026-12-04T04-19-50.png",
    "rainbow": "A_single_game_item_sprite_on_a_2026-12-04T04-20-09.png",
    "thorn": "A_single_game_item_sprite_on_a_2026-12-04T04-21-36.png",
}


def polish_rainbow(im: Image.Image) -> Image.Image:
    """珍珠种壳：压深外缘、拉开玫瑰/薄荷/紫的层次，保留虹彩与高光。"""
    a = np.asarray(im).astype(np.float32) / 255.0
    rgb, alpha = a[:, :, :3], a[:, :, 3]
    h, w = alpha.shape
    # 到透明边缘的距离（归一化），用来做外缘压深
    solid = alpha > 0.45
    dist = np.zeros((h, w), dtype=np.float32)
    cur = solid.copy()
    for step in range(1, 9):
        nxt = cur.copy()
        nxt[1:, :] &= cur[:-1, :]
        nxt[:-1, :] &= cur[1:, :]
        nxt[:, 1:] &= cur[:, :-1]
        nxt[:, :-1] &= cur[:, 1:]
        dist[nxt & ~cur] = step
        cur = nxt
    edge = np.clip(1.0 - dist / 6.0, 0.0, 1.0)
    # 外缘压深：一圈清晰的壳缘，内部不动
    rgb = rgb * (1.0 - 0.20 * edge[..., None])

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx - (w - 1) * 0.5) / max(1.0, w * 0.5)
    v = (yy - (h - 1) * 0.5) / max(1.0, h * 0.5)

    # 提亮中间调，避免珍珠底色发灰
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    mid = np.clip((lum - 0.25) / 0.45, 0.0, 1.0)
    rgb = np.clip(rgb + (0.10 * mid)[..., None], 0.0, 1.0)

    # 拉饱和度：只对本来有颜色的地方生效，保住高光的奶白
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    chroma = rgb.max(axis=2) - rgb.min(axis=2)
    gate = np.clip((chroma - 0.04) / 0.16, 0.0, 1.0)
    sat = 1.0 + 0.55 * gate
    rgb = np.clip(lum[..., None] + (rgb - lum[..., None]) * sat[..., None], 0.0, 1.0)

    # 三色区域的色彩身份：左上玫瑰、右侧薄荷、底部丁香紫
    rose = np.clip(1.0 - (u * 0.55 + v * 0.75 + 0.35), 0.0, 1.0) ** 1.2
    mint = np.clip(0.55 + u * 0.75 - v * 0.15, 0.0, 1.0) ** 1.6
    lilac = np.clip(0.65 + v * 0.85 - u * 0.2, 0.0, 1.0) ** 1.5
    tint = (np.array([0.86, 0.40, 0.48], dtype=np.float32) * rose[..., None]
        + np.array([0.36, 0.78, 0.62], dtype=np.float32) * mint[..., None]
        + np.array([0.55, 0.44, 0.86], dtype=np.float32) * lilac[..., None])
    norm = np.maximum(1e-4, rose + mint + lilac)[..., None]
    tint = tint / norm
    rgb = np.clip(rgb * 0.76 + rgb * tint * 0.55, 0.0, 1.0)

    # 左上高光：珍珠的油润感
    hi = np.clip((lum - 0.62) / 0.38, 0.0, 1.0) * np.clip(1.0 - (u + v) * 0.45, 0.0, 1.0)
    rgb = np.clip(rgb + hi[..., None] * 0.18, 0.0, 1.0)
    # 底部再压一点，种子不会像贴纸
    rgb = rgb * (1.0 - 0.10 * np.clip((v - 0.2) / 0.8, 0.0, 1.0)[..., None])
    return Image.fromarray((np.dstack([rgb, alpha]) * 255).astype(np.uint8), "RGBA")


def polish_thorn(im: Image.Image) -> Image.Image:
    """荆棘：暗紫底 + 酒红过渡 + 橙红刺尖，保持剪影。"""
    a = np.asarray(im).astype(np.float32) / 255.0
    rgb, alpha = a[:, :, :3], a[:, :, 3]
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    # 1) 暗部往紫色推：蓝红抬一点、绿压下去
    dark = np.clip((0.42 - lum) / 0.42, 0.0, 1.0)
    rgb[:, :, 0] = np.clip(r + dark * 0.10, 0.0, 1.0)
    rgb[:, :, 2] = np.clip(b + dark * 0.14, 0.0, 1.0)
    rgb[:, :, 1] = np.clip(g - dark * 0.04, 0.0, 1.0)
    # 2) 暖色刺尖：红明显高于绿的区域往橙红推
    warm = np.clip((r - g) * 3.2 - 0.10, 0.0, 1.0) * np.clip((lum - 0.22) / 0.5, 0.0, 1.0)
    rgb[:, :, 0] = np.clip(rgb[:, :, 0] + warm * 0.16, 0.0, 1.0)
    rgb[:, :, 1] = np.clip(rgb[:, :, 1] + warm * 0.05, 0.0, 1.0)
    # 3) 酒红中间调：把纯黑抬起来一点，避免糊成一团
    mid = np.clip((lum - 0.10) / 0.25, 0.0, 1.0) * (1.0 - np.clip((lum - 0.45) / 0.3, 0.0, 1.0))
    rgb = np.clip(rgb * (1.0 - mid[..., None] * 0.10) + np.array([0.20, 0.04, 0.10], dtype=np.float32) * mid[..., None] * 0.35, 0.0, 1.0)
    # 4) 提一点整体饱和度，红色刺尖更明确
    lum2 = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    rgb = np.clip(lum2[..., None] + (rgb - lum2[..., None]) * 1.18, 0.0, 1.0)
    return Image.fromarray((np.dstack([rgb, alpha]) * 255).astype(np.uint8), "RGBA")


def build_seeds() -> None:
    sheet = Image.new("RGBA", (5 * 190, 250), (236, 231, 214, 255))
    d = ImageDraw.Draw(sheet)
    for i, (name, file) in enumerate(SEEDS.items()):
        path = os.path.join(RAW, file)
        if not os.path.exists(path):
            raise FileNotFoundError(path)
        im = trim(key_magenta(path))
        if name == "rainbow":
            im = polish_rainbow(boost_saturation(im, 1.08, 1.02))
        elif name == "thorn":
            im = polish_thorn(im)
        im.save(os.path.join(WORK, f"seed_{name}_raw.png"))
        canvas = fit_canvas(im, (96, 96), margin=0.04)
        canvas.save(os.path.join(OUT, f"seed_{name}.png"))
        big = canvas.resize((170, 170), Image.LANCZOS)
        sheet.alpha_composite(big, (i * 190 + 10, 20))
        small = canvas.resize((26, 26), Image.LANCZOS)
        sheet.alpha_composite(small, (i * 190 + 82, 210))
        d.text((i * 190 + 8, 4), name, fill=(40, 32, 24))
    sheet.save(os.path.join(WORK, "seed_sheet.png"))


# ---------------------------------------------------------------- 特效贴图

def build_fx() -> None:
    """几张小贴图，替掉程序画的多边形粒子。"""
    n = 128
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    cx = cy = (n - 1) / 2.0
    r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (n * 0.5)
    # 柔光点：中心实、边缘散
    dot = np.clip(1.0 - r, 0.0, 1.0) ** 2.2
    dot = np.dstack([np.ones_like(dot)] * 3 + [dot])
    Image.fromarray((np.clip(dot, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "fx_dot.png"))

    # 花瓣 / 叶片：一枚两头尖的梭形，带中脉高光
    w, h = 96, 128
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx - (w - 1) / 2.0) / (w * 0.5)
    v = yy / (h - 1.0)
    width = np.clip(np.sin(np.clip(v, 0, 1) * np.pi), 0.0, 1.0) ** 0.72
    alpha = np.clip((width - np.abs(u)) * 6.0, 0.0, 1.0)
    vein = 0.72 + 0.28 * np.clip(1.0 - np.abs(u) * 5.0, 0.0, 1.0)
    shade = (0.72 + 0.38 * (1.0 - v)) * vein
    rgb = np.dstack([shade * 0.98, shade, shade * 0.92])
    Image.fromarray((np.dstack([np.clip(rgb, 0, 1), alpha]) * 255).astype(np.uint8), "RGBA").save(
        os.path.join(OUT, "fx_petal.png"))

    # 接地投影：柔和椭圆，中心实、边缘散，比径向光斑更像"压在地上"
    w2, h2 = 256, 128
    yy, xx = np.mgrid[0:h2, 0:w2].astype(np.float32)
    nx = (xx - (w2 - 1) / 2.0) / (w2 * 0.5)
    ny = (yy - (h2 - 1) / 2.0) / (h2 * 0.5)
    rr = np.sqrt(nx * nx + ny * ny)
    sh = np.clip(1.0 - rr, 0.0, 1.0) ** 1.6
    sh = np.dstack([np.ones_like(sh)] * 3 + [sh])
    Image.fromarray((np.clip(sh, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "fx_shadow.png"))

    # 大范围暖光：用于丰收模式的中心辉光
    glow = np.clip(1.0 - r, 0.0, 1.0) ** 3.0
    glow = np.dstack([np.ones_like(glow)] * 3 + [glow])
    Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "fx_glow.png"))


if __name__ == "__main__":
    build_backdrop()
    meta = build_basket()
    build_cloth(meta)
    build_seeds()
    build_fx()
    print(json.dumps(meta, indent=2))
