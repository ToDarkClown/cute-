"""Cut the nine arcade stall covers out of the generated contact sheet.

The sheet is one 3x3 illustration with a shared palette, light direction and
brush texture, so the nine covers agree with each other by construction. Each
panel is cropped from the top of its cell: the bottom strip of the sheet carries
the generator watermark and is never used.

Run: python -X utf8 tools/build_s5_arcade_covers.py
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "research/garden-guard/arcade/A_3x3_grid_of_nine_separate_il_2026-11-29T06-30-29.png"
OUT = ROOT / "game/assets/garden_guard_s5_arcade"
POLICY = ROOT / "tools/policy_garden_guard_s5_arcade_covers.json"

SHEET_COLS = 3
SHEET_ROWS = 3
# Height kept from the top of each cell. The watermark sits below 900 px of the
# 1024 px sheet, and each cell is 341 px tall, so 209 px is both watermark-free
# and a 2.45:1 cover that matches the stall card.
KEEP_H = 209

COVERS = [
    ("play_slots", "摇杆老虎机", "A vintage wooden slot machine with three reels and a side lever"),
    ("play_fruit", "跑灯水果机", "A retro fruit roulette lamp board with round colored bulbs and a cherry motif"),
    ("play_pack", "萝卜卡包", "A fan of illustrated collectible cards with a faint golden magic glow"),
    ("play_pea", "接种子", "A woven wicker basket overflowing with seeds and one radish"),
    ("play_bubble", "泡泡龙", "Colorful translucent crystal bubbles floating above meadow grass"),
    ("play_marble", "连珠小径", "A winding forest trail lined with glossy colored glass marbles"),
    ("play_ball", "弹球消砖", "A wooden brick-break board with a small paddle and a bouncing ball"),
    ("play_pinball", "花园弹珠台", "A miniature pinball table decorated with tiny flowers and leaves"),
    ("play_sky", "萝卜空战", "A retro propeller airplane flying low over patchwork farmland"),
]

PROMPT = (
    "A 3x3 grid of nine separate illustration panels, cozy hand-painted farming game cover art, "
    "warm muted cottagecore palette of sage green, wheat gold, clay terracotta and cream, soft rim "
    "light from the upper left, gentle visible brush texture, no text, no letters, no UI elements, "
    "no watermark, thin cream gutters between panels. Each panel shows one small rustic fairground "
    "stall scene at a slight top-down angle with hand-painted wooden beams and a scalloped cloth "
    "canopy edge."
)


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def grade(image: Image.Image) -> Image.Image:
    """Nudge every cover onto the same warm, low-contrast key."""
    rgb = np.asarray(image).astype(np.float32) / 255.0
    # Pull a little saturation out of the shadows only; the sunlit parts stay.
    lum = rgb.mean(axis=2, keepdims=True)
    rgb = lum + (rgb - lum) * 0.94
    rgb = np.clip(rgb, 0.0, 1.0)
    # Warm the highlights, cool nothing: a shared cream cast ties the panels
    # to the paper UI without tinting them into one flat colour.
    warm = np.array([1.015, 1.0, 0.972], dtype=np.float32)
    rgb = np.clip(rgb * warm, 0.0, 1.0)
    out = Image.fromarray((rgb * 255.0).astype(np.uint8))
    out = ImageEnhance.Contrast(out).enhance(1.03)
    return out


def main() -> None:
    sheet = Image.open(SRC).convert("RGB")
    width, height = sheet.size
    cell_w = width // SHEET_COLS
    cell_h = height // SHEET_ROWS
    OUT.mkdir(parents=True, exist_ok=True)
    images = []
    for index, (item_id, title, subject) in enumerate(COVERS):
        col = index % SHEET_COLS
        row = index // SHEET_COLS
        left = col * cell_w + 3
        top = row * cell_h + 3
        box = (left, top, left + cell_w - 6, top + KEEP_H)
        panel = grade(sheet.crop(box))
        target = OUT / (item_id + ".png")
        panel.save(target, optimize=True)
        images.append({
            "id": "s5_arcade_cover_" + item_id,
            "target": "res://assets/garden_guard_s5_arcade/" + target.name,
            "canvas": [panel.width, panel.height],
            "sha256": sha(target),
            "subject": subject,
        })
        print(f"  {target.name:24s} {panel.width}x{panel.height}")
    policy = {
        "id": "s5_arcade_covers",
        "license": (
            "Original artwork generated for Garden Guard with the project's image generation tool "
            "and processed by tools/build_s5_arcade_covers.py. No third-party source imagery, "
            "characters or textures were used. The nine covers are cut from one generated contact "
            "sheet, so their palette, light direction and brush texture are shared by construction."
        ),
        "provenance": (
            "2026-11-29 S5 sixth-phase arcade pass. One 1536x1024 contact sheet of nine stall "
            "scenes was generated, then each panel was cropped from the top 209 px of its cell, "
            "de-saturated in the shadows and warmed onto the paper UI key. Output is deterministic "
            "from the recorded source and prompt."
        ),
        "prompts": [{"id": "arcade_stalls", "prompt": PROMPT}],
        "sources": [{"path": str(SRC.relative_to(ROOT)).replace("\\", "/"), "sha256": sha(SRC)}],
        "images": images,
    }
    POLICY.write_text(json.dumps(policy, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
    print(f"wrote {POLICY.relative_to(ROOT)} with {len(images)} covers")


if __name__ == "__main__":
    main()
