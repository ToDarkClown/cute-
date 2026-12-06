"""Build side-by-side before/after sheets for the S7 bubble V3 evidence folders."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "design" / "garden-guard" / "s7-bubble-v3"
SHOTS = ["01_idle", "02_aim_bounce", "03_press_warn", "05_special_ready", "07_settings",
         "08_small", "09_large", "14_failure_line"]


def font(size: int):
    for name in ("C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/simhei.ttf", "C:/Windows/Fonts/arial.ttf"):
        if Path(name).exists():
            return ImageFont.truetype(name, size)
    return ImageFont.load_default()


def sheet(name: str) -> Path | None:
    before = BASE / "before" / "bubble" / f"{name}.png"
    after = BASE / "after" / "bubble" / f"{name}.png"
    if not before.exists() or not after.exists():
        return None
    left = Image.open(before).convert("RGB")
    right = Image.open(after).convert("RGB")
    height = max(left.height, right.height)
    gap = 24
    title = 44
    width = left.width + right.width + gap * 3
    canvas = Image.new("RGB", (width, height + title + gap), (246, 240, 228))
    draw = ImageDraw.Draw(canvas)
    draw.text((gap, 10), f"修改前  {name}  {left.width}x{left.height}", fill=(74, 56, 38), font=font(20))
    draw.text((left.width + gap * 2, 10), f"修改后  {name}  {right.width}x{right.height}", fill=(74, 56, 38), font=font(20))
    canvas.paste(left, (gap, title))
    canvas.paste(right, (left.width + gap * 2, title))
    out = BASE / f"compare-{name}.png"
    canvas.save(out)
    return out


def main() -> int:
    written = [path for path in (sheet(name) for name in SHOTS) if path is not None]
    for path in written:
        print(path)
    return 0 if written else 1


if __name__ == "__main__":
    sys.exit(main())
