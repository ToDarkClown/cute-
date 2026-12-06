"""离线合成预览：不启动 Godot，直接在 480x400 逻辑画布上检查分层素材的观感。"""
from __future__ import annotations

import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "garden_guard_s5_seed_v2")
WORK = os.path.join(ROOT, "tmp", "seed_art_work")

CANVAS = (480, 400)
RIM = (240.0, 292.0)


def main() -> None:
    meta = json.load(open(os.path.join(WORK, "basket_meta.json"), encoding="utf-8"))
    cloth = json.load(open(os.path.join(WORK, "cloth_meta.json"), encoding="utf-8"))
    bscale = float(meta["display_w"]) / meta["out_size"][0]
    canvas = Image.new("RGB", CANVAS, (120, 150, 90))
    bg = Image.open(os.path.join(OUT, "backdrop.png")).convert("RGB").resize(CANVAS, Image.LANCZOS)
    canvas.paste(bg, (0, 0))

    def blit(im: Image.Image, rect: tuple[float, float, float, float]) -> None:
        x, y, w, h = rect
        size = (max(1, int(round(w))), max(1, int(round(h))))
        canvas.paste(im.convert("RGBA").resize(size, Image.LANCZOS),
                     (int(round(x)), int(round(y))), im.convert("RGBA").resize(size, Image.LANCZOS))

    # 篮子后半
    back = Image.open(os.path.join(OUT, "basket_back.png"))
    bw, bh = back.size
    blit(back, (RIM[0] - meta["rim_center_out"][0] * bscale,
                RIM[1] - meta["rim_center_out"][1] * bscale,
                bw * bscale, bh * bscale))
    # 布
    well = Image.open(os.path.join(OUT, "cloth_well_red.png"))
    ww, wh = cloth["well_size"]
    blit(well, (RIM[0] - ww * bscale / 2, RIM[1] - wh * bscale / 2, ww * bscale, wh * bscale))
    # 篮子前半
    front = Image.open(os.path.join(OUT, "basket_front.png"))
    blit(front, (RIM[0] - meta["rim_center_out"][0] * bscale,
                 RIM[1] - meta["rim_center_out"][1] * bscale,
                 front.size[0] * bscale, front.size[1] * bscale))
    # 前翻边：投影 + 布边，画布与内衬布顶部对齐
    dw, dh = cloth["drape_size"]
    shadow = Image.open(os.path.join(OUT, "cloth_drape_shadow.png"))
    blit(shadow, (RIM[0] - dw * bscale / 2, RIM[1] - wh * bscale / 2, dw * bscale, dh * bscale))
    drape = Image.open(os.path.join(OUT, "cloth_drape_red.png"))
    blit(drape, (RIM[0] - dw * bscale / 2, RIM[1] - wh * bscale / 2, dw * bscale, dh * bscale))
    # 五颗种子按游戏尺寸摆一行
    names = ["red", "green", "gold", "rainbow", "thorn"]
    for i, name in enumerate(names):
        seed = Image.open(os.path.join(OUT, f"seed_{name}.png"))
        s = 28 if name != "gold" else 31
        seed = seed.resize((s, s), Image.LANCZOS)
        canvas.paste(seed, (60 + i * 62, 120), seed)
    canvas.resize((960, 800), Image.LANCZOS).save(os.path.join(WORK, "compose_preview.png"))
    print("ok")


if __name__ == "__main__":
    main()
