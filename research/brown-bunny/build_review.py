"""Inspect every shipped image and build an offline catalogue and contact sheets."""
from __future__ import annotations

import base64
import hashlib
import html
import json
import math
import re
from collections import Counter, defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
ASSETS = ROOT / "assets" / "BunnyPopulationSprites"
REVIEW = ROOT / "review"
REVIEW.mkdir(exist_ok=True)
FONT = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 14)
SMALL = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 12)
TITLE = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 22)


def natural_key(value):
    return [int(part) if part.isdigit() else part.lower() for part in re.split(r"(\d+)", str(value))]


def category(path):
    parts = path.parts
    if len(parts) == 1:
        return "01 Characters and props"
    if parts[0] == "Creatures Animated":
        return "07 Animated previews" if "Preview" in str(path) else "06 Creature sprite sheets"
    return {
        "Bg": "02 Background layers",
        "Farming": "03 Farming",
        "Dice": "04 Dice",
        "UI": "05 UI",
        "Bunny Animation": "08 Legacy bunny animations",
        "Tree Animation": "09 Tree growth",
    }[parts[0]]


def checked_rgba(path):
    with Image.open(path) as image:
        image.seek(0)
        return image.convert("RGBA")


def thumbnail(image, width, height):
    image = image.copy()
    image.thumbnail((width, height), Image.Resampling.LANCZOS)
    return image


def checker(draw, box):
    x0, y0, x1, y1 = box
    for y in range(y0, y1, 12):
        for x in range(x0, x1, 12):
            fill = "#eeeae5" if ((x - x0) // 12 + (y - y0) // 12) % 2 else "#faf7f2"
            draw.rectangle((x, y, min(x + 11, x1), min(y + 11, y1)), fill=fill)


files = sorted((p for p in ASSETS.rglob("*") if p.is_file()), key=lambda p: natural_key(p.relative_to(ASSETS)))
inventory = []
groups = defaultdict(list)
decoded_frames = 0
for path in files:
    relative = path.relative_to(ASSETS)
    with Image.open(path) as image:
        frames = image.n_frames if hasattr(image, "n_frames") else 1
        durations = []
        bounding_boxes = []
        for frame_index in range(frames):
            image.seek(frame_index)
            image.load()
            rgba = image.convert("RGBA")
            bounding_boxes.append(rgba.getchannel("A").getbbox())
            durations.append(image.info.get("duration"))
        item = {
            "path": relative.as_posix(),
            "category": category(relative),
            "width": image.width,
            "height": image.height,
            "decoded_frames": frames,
            "duration_ms": durations,
            "alpha_bounds": bounding_boxes,
            "bytes": path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "format": image.format,
            "strip_frames_if_128px": image.width // 128 if image.height == 128 and image.width % 128 == 0 and frames == 1 else None,
        }
        inventory.append(item)
        groups[item["category"]].append(item)
        decoded_frames += frames

hashes = defaultdict(list)
for item in inventory:
    hashes[item["sha256"]].append(item["path"])
duplicates = [paths for paths in hashes.values() if len(paths) > 1]
summary = {
    "image_files": len(inventory),
    "extensions": dict(Counter(Path(item["path"]).suffix for item in inventory)),
    "decoded_image_frames": decoded_frames,
    "animated_image_files": sum(item["decoded_frames"] > 1 for item in inventory),
    "unique_file_hashes": len(hashes),
    "category_counts": {key: len(items) for key, items in sorted(groups.items())},
    "exact_file_duplicates": duplicates,
    "audio_files": 0,
    "font_files": 0,
    "engine_project_files": 0,
}
(REVIEW / "inventory.json").write_text(json.dumps({"summary": summary, "files": inventory}, indent=2), encoding="utf-8")

contacts = []
for group, items in sorted(groups.items()):
    for page_start in range(0, len(items), 20):
        page_items = items[page_start:page_start + 20]
        cols, cell_w, cell_h = 4, 350, 220
        rows = math.ceil(len(page_items) / cols)
        sheet = Image.new("RGB", (cols * cell_w, 60 + rows * cell_h), "#f8f6f2")
        draw = ImageDraw.Draw(sheet)
        draw.text((18, 17), f"{group} / page {page_start // 20 + 1}", fill="#30251f", font=TITLE)
        for index, item in enumerate(page_items):
            x = (index % cols) * cell_w
            y = 60 + (index // cols) * cell_h
            box = (x + 8, y + 5, x + cell_w - 9, y + 167)
            checker(draw, box)
            image = thumbnail(checked_rgba(ASSETS / item["path"]), cell_w - 24, 155)
            sheet.paste(image, (x + (cell_w - image.width) // 2, y + 8 + (155 - image.height) // 2), image)
            label = item["path"]
            lines = [label[i:i + 43] for i in range(0, len(label), 43)]
            for line_index, line in enumerate(lines[-2:]):
                draw.text((x + 9, y + 171 + 15 * line_index), line, fill="#30251f", font=SMALL)
            draw.text((x + 9, y + 204), f'{item["width"]}x{item["height"]} | decoded frames {item["decoded_frames"]}', fill="#61554c", font=SMALL)
        dest = REVIEW / f"contact-{group[:2]}-{page_start // 20 + 1}.jpg"
        sheet.save(dest, quality=93)
        contacts.append(dest.name)

# Flatten every actual APNG/GIF frame, so none of the animated image content is omitted.
for item in inventory:
    if item["decoded_frames"] <= 1:
        continue
    with Image.open(ASSETS / item["path"]) as image:
        count = item["decoded_frames"]
        cols = min(count, 8)
        rows = math.ceil(count / cols)
        cell_w, cell_h = (220 if image.width > 200 else 156), 178
        sheet = Image.new("RGB", (max(720, cols * cell_w), 54 + rows * cell_h), "#faf7f2")
        draw = ImageDraw.Draw(sheet)
        draw.text((12, 12), item["path"], fill="#30251f", font=FONT)
        for index in range(count):
            image.seek(index)
            thumb = thumbnail(image.convert("RGBA"), cell_w - 12, 148)
            x, y = (index % cols) * cell_w, 48 + (index // cols) * cell_h
            sheet.paste(thumb, (x + (cell_w - thumb.width) // 2, y + (148 - thumb.height) // 2), thumb)
            draw.text((x + 10, y + 151), f'frame {index + 1} / {item["duration_ms"][index]} ms', fill="#61554c", font=SMALL)
        safe_name = re.sub(r"[^a-zA-Z0-9-]+", "-", item["path"])
        sheet.save(REVIEW / f"frames-{safe_name}.jpg", quality=92)

parts = []
for group, items in sorted(groups.items()):
    cards = []
    for item in items:
        path = ASSETS / item["path"]
        mime = "image/gif" if path.suffix.lower() == ".gif" else "image/png"
        data_url = f"data:{mime};base64,{base64.b64encode(path.read_bytes()).decode()}"
        name = html.escape(item["path"])
        dimension = f'{item["width"]} × {item["height"]}'
        note = f' · {item["decoded_frames"]} decoded frames' if item["decoded_frames"] > 1 else ""
        cards.append(f'<figure><button type="button" class="preview" aria-label="查看 {name}"><img src="{data_url}" alt="{name}" loading="lazy"></button><figcaption>{name}<small>{dimension}{note}</small></figcaption></figure>')
    parts.append(f'<section id="group-{group[:2]}"><h2>{html.escape(group)} <small>{len(items)} files</small></h2><div class="grid">{"".join(cards)}</div></section>')

nav = " ".join(f'<a href="#group-{group[:2]}">{html.escape(group[3:])}</a>' for group in sorted(groups))
document = f'''<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Brown Bunny — 全素材实物目录</title>
<style>
:root{{color-scheme:light dark;--bg:light-dark(#f9f7f2,#211e1b);--fg:light-dark(#342d26,#eee6dd);--muted:light-dark(#665d55,#bdb0a4);--surface:light-dark(#eee8df,#302a25);--line:light-dark(#d9d0c6,#51463d)}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--bg);color:var(--fg);font:15px/1.6 system-ui,sans-serif}}main{{max-width:1400px;margin:auto;padding:28px}}h1{{font-size:26px;margin:0 0 8px}}h2{{font-size:20px;margin:32px 0 12px}}small{{display:block;color:var(--muted);font-size:12px}}h2 small{{display:inline;margin-left:12px}}p{{margin:8px 0}}a{{color:inherit}}nav{{display:flex;gap:8px 18px;flex-wrap:wrap;margin:20px 0}}nav a{{text-decoration:underline;text-underline-offset:4px}}.grid{{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:24px 16px}}figure{{margin:0;min-width:0}}.preview{{display:flex;align-items:center;justify-content:center;min-height:180px;width:100%;padding:0;border:0;background:var(--surface);cursor:zoom-in}}img{{max-width:100%;max-height:240px;object-fit:contain}}figcaption{{overflow-wrap:anywhere;margin-top:7px;font-size:13px}}.note{{border-top:1px solid var(--line);padding-top:14px}}dialog{{background:var(--bg);color:var(--fg);border:1px solid var(--line);max-width:95vw;max-height:94vh;padding:18px}}dialog img{{max-width:none;max-height:none;display:block;margin:18px 0}}dialog p{{overflow-wrap:anywhere}}dialog button{{padding:7px 18px}}@media(max-width:500px){{main{{padding:18px}}}}
</style></head><body><main>
<h1>Brown Bunny — 全素材实物目录</h1>
<p>{summary["image_files"]} 个图片文件：146 PNG、2 GIF；已逐帧解码 {decoded_frames} 帧。保留重复版本与作者预览。</p>
<p>来源：Haiyoooo · BunnyPopulationSprites 3.zip · 核对日期 2026-11-06。原包中的 __MACOSX 条目不属于游戏素材。</p>
<p>点击图片可查看原始尺寸，按 Esc 关闭。APNG/GIF 为作者原始文件，浏览器可直接播放；静态横条是序列帧图。</p>
<nav>{nav}</nav>{"".join(parts)}
<p class="note">授权页面：<a href="https://haiyoooo.itch.io/art-brown-bunny-sprites">Brown Bunny Sprites by Haiyoooo</a>。作者要求署名；归档中未附独立授权文本。</p>
</main><dialog id="viewer"><button type="button" id="close-viewer">关闭</button><p id="viewer-label"></p><img id="viewer-image" alt=""></dialog>
<script>
const viewer = document.getElementById('viewer');
const largeImage = document.getElementById('viewer-image');
const viewerLabel = document.getElementById('viewer-label');
document.querySelectorAll('.preview').forEach(button => button.addEventListener('click', () => {{
  const original = button.querySelector('img');
  largeImage.src = original.src;
  largeImage.alt = original.alt;
  viewerLabel.textContent = original.alt;
  viewer.showModal();
}}));
document.getElementById('close-viewer').addEventListener('click', () => viewer.close());
</script></body></html>'''
(REVIEW / "all-assets.html").write_text(document, encoding="utf-8")
print(json.dumps(summary, indent=2))
print("CONTACT SHEETS", *contacts, sep="\n")
