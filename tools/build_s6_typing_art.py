"""Build the S6 typing artwork for the fog and the basketball chicken.

The first pass cropped limbs out of the companion sprite sheets with polygon
masks. That left cut edges, colour breaks and thin parts that had to be stretched
to reach the keyboard. This builder replaces it:

* the fog body is original vector geometry (clean alpha, one outline weight,
  crisp at every companion scale);
* the chicken keeps its approved body untouched - the typing rig now hides the
  wing root behind the body instead of cutting the wing out of it.
"""
import argparse
import io
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "game/assets/garden_guard_s5"
OUTPUT = ROOT / "game/assets/garden_guard_s6_typing"

FOG_FILL_TOP = "#fde6d6"
FOG_FILL_BOTTOM = "#f6cfba"
FOG_SHADE = "#e8b49b"
FOG_LINE = "#553029"
FOG_EYE = "#4a2a24"
FOG_BLUSH = "#efa88e"

# Cloud silhouette, clockwise from the top lump. The bottom lumps sit below the
# desk edge on purpose: the desk clips them, exactly like a pet sitting at it.
FOG_LUMPS = [
    (117, 84, 26), (148, 82, 25), (175, 99, 21), (185, 121, 18),
    (166, 138, 18), (136, 143, 18), (106, 138, 18), (89, 117, 18), (99, 98, 21),
]
FOG_CANVAS = (160, 120)
FOG_ORIGIN = (56, 44)
FOG_EYES = [(115.5, 104.5, 10.0), (151.5, 104.5, 10.0)]


def cell(path, index):
    with Image.open(SOURCE / path) as sheet:
        size = sheet.height
        return sheet.crop((size * index, 0, size * (index + 1), size)).convert("RGBA")


def isolate(image, polygon, unit=1):
    result = image.copy()
    mask = Image.new("L", image.size)
    ImageDraw.Draw(mask).polygon([(x * unit, y * unit) for x, y in polygon], fill=255)
    result.putalpha(ImageChops.multiply(image.getchannel("A"), mask))
    return result


def circle_intersection(a, b):
    ax, ay, ar = a
    bx, by, br = b
    dx, dy = bx - ax, by - ay
    distance = math.hypot(dx, dy)
    if distance == 0 or distance > ar + br:
        return None
    along = (ar * ar - br * br + distance * distance) / (2 * distance)
    height = math.sqrt(max(0.0, ar * ar - along * along))
    mx, my = ax + dx * along / distance, ay + dy * along / distance
    return ((mx - dy * height / distance, my + dx * height / distance),
            (mx + dy * height / distance, my - dx * height / distance))


def centroid(lumps):
    total = sum(r * r for _, _, r in lumps)
    return (sum(x * r * r for x, _, r in lumps) / total,
            sum(y * r * r for _, y, r in lumps) / total)


def cloud_outline(lumps, samples=6):
    """Union outline of a clockwise ring of overlapping circles."""
    middle = centroid(lumps)
    valleys = []
    for i, circle in enumerate(lumps):
        pair = circle_intersection(circle, lumps[(i + 1) % len(lumps)])
        valleys.append(None if pair is None else max(pair, key=lambda p: math.dist(p, middle)))
    points = []
    for i, (cx, cy, radius) in enumerate(lumps):
        start, end = valleys[i - 1], valleys[i]
        if start is None or end is None:
            continue
        a0 = math.atan2(start[1] - cy, start[0] - cx)
        a1 = math.atan2(end[1] - cy, end[0] - cx)
        best = None
        for sweep in (1, -1):
            delta = (a1 - a0) % (2 * math.pi) if sweep > 0 else -((a0 - a1) % (2 * math.pi))
            probe = a0 + delta * .5
            score = math.dist((cx + radius * math.cos(probe), cy + radius * math.sin(probe)), middle)
            if best is None or score > best[0]:
                best = (score, delta)
        delta = best[1]
        steps = max(3, int(abs(delta) / (math.pi / 2) * samples))
        for step in range(steps):
            angle = a0 + delta * step / steps
            points.append((cx + radius * math.cos(angle), cy + radius * math.sin(angle)))
    return points


def path_of(points, ox, oy):
    head = f"M{points[0][0] - ox:.2f} {points[0][1] - oy:.2f}"
    body = "".join(f"L{x - ox:.2f} {y - oy:.2f}" for x, y in points[1:])
    return head + body + "Z"


def eye_path(cx, cy, half, ox, oy, lift=2.6, drop=4.6):
    """Closed, content eye: a shallow trough with the ends flicking up."""
    return (f"M{cx - half - ox:.2f} {cy - lift - oy:.2f}"
            f"C{cx - half * .55 - ox:.2f} {cy + drop - oy:.2f} {cx + half * .55 - ox:.2f} {cy + drop - oy:.2f} "
            f"{cx + half - ox:.2f} {cy - lift - oy:.2f}")


def squashed(lumps, factor=0.84, base=162.0, drop=6.0):
    """A sleeping cloud settles: flatter and lower than the awake one."""
    return [(x, base + (y - base) * factor + drop, r) for x, y, r in lumps]


def fog_svg(sleep=False, mouth=False, sparks=False):
    width, height = FOG_CANVAS
    ox, oy = FOG_ORIGIN
    lumps = squashed(FOG_LUMPS) if sleep else FOG_LUMPS
    eyes = [(cx, cy + 8, half) for cx, cy, half in FOG_EYES] if sleep else FOG_EYES
    body = path_of(cloud_outline(lumps), ox, oy)
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
             f'viewBox="0 0 {width} {height}">']
    parts.append('<defs>'
                 '<linearGradient id="fill" x1="0" y1="0" x2="0.2" y2="1">'
                 f'<stop offset="0" stop-color="{FOG_FILL_TOP}"/>'
                 f'<stop offset="1" stop-color="{FOG_FILL_BOTTOM}"/></linearGradient>'
                 '<radialGradient id="belly" cx="0.5" cy="0.5" r="0.5">'
                 f'<stop offset="0" stop-color="{FOG_SHADE}" stop-opacity="0.5"/>'
                 f'<stop offset="1" stop-color="{FOG_SHADE}" stop-opacity="0"/></radialGradient>'
                 '<radialGradient id="glow" cx="0.5" cy="0.5" r="0.5">'
                 '<stop offset="0" stop-color="#ffffff" stop-opacity="0.6"/>'
                 '<stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient>'
                 '<radialGradient id="blush" cx="0.5" cy="0.5" r="0.5">'
                 f'<stop offset="0" stop-color="{FOG_BLUSH}" stop-opacity="0.6"/>'
                 f'<stop offset="1" stop-color="{FOG_BLUSH}" stop-opacity="0"/></radialGradient>'
                 f'<clipPath id="clip"><path d="{body}"/></clipPath>'
                 '</defs>')
    parts.append(f'<path d="{body}" fill="url(#fill)"/>')
    parts.append('<g clip-path="url(#clip)">'
                 f'<ellipse cx="{130 - ox}" cy="{146 - oy}" rx="64" ry="24" fill="url(#belly)"/>'
                 f'<ellipse cx="{104 - ox}" cy="{72 - oy}" rx="36" ry="24" fill="url(#glow)"/>'
                 '</g>')
    parts.append(f'<path d="{body}" fill="none" stroke="{FOG_LINE}" stroke-width="2.5" '
                 'stroke-linejoin="round" stroke-linecap="round"/>')
    if sleep:
        for cx, cy, half in eyes:
            parts.append(f'<path d="{eye_path(cx, cy + 5, half * .8, ox, oy, 1.2, 3.4)}" fill="none" '
                         f'stroke="{FOG_EYE}" stroke-width="2.4" stroke-linecap="round"/>')
        for cx in (104, 162):
            parts.append(f'<ellipse cx="{cx - ox}" cy="{138 - oy}" rx="9" ry="5" fill="url(#blush)"/>')
    else:
        for cx, cy, half in FOG_EYES:
            parts.append(f'<ellipse cx="{cx - ox}" cy="{cy + 16 - oy}" rx="10" ry="5.6" fill="url(#blush)"/>')
            path = (f'M{cx - half - ox:.2f} {cy - 3.6 - oy:.2f}'
                    f'Q{cx - ox:.2f} {cy + 3.8 - oy:.2f} {cx + half - ox:.2f} {cy - 3.6 - oy:.2f}') \
                if mouth else eye_path(cx, cy, half, ox, oy)
            parts.append(f'<path d="{path}" fill="none" stroke="{FOG_EYE}" stroke-width="2.5" '
                         'stroke-linecap="round"/>')
    if sparks:
        for dx, dy, angle in [(0, -14, -1.05), (11, -3, -0.35)]:
            x0, y0 = 198 + dx - ox, 76 + dy - oy
            parts.append(f'<line x1="{x0:.2f}" y1="{y0:.2f}" x2="{x0 + 7.5 * math.cos(angle):.2f}" '
                         f'y2="{y0 + 7.5 * math.sin(angle):.2f}" stroke="{FOG_LINE}" stroke-width="2.2" '
                         'stroke-linecap="round"/>')
    parts.append('</svg>\n')
    return "".join(parts)


def chicken_assets():
    idle = cell("life_hd/deepseek/idle.png", 1)
    yield "chicken_body", idle
    yield "chicken_sleep", cell("life_hd/deepseek/sleep_loop.png", 0)
    # Preserve the approved no-ball torso. Transfer just the two walking feet
    # from the original walk, registered at the bottom of the overalls.
    walk = Image.new("RGBA", (512 * 6, 512))
    torso = idle.crop((0, 0, 512, 412))
    for index in range(6):
        source = cell("life_hd/deepseek/walk.png", index)
        lifted = index in (0, 3)
        feet = isolate(source, [(38, 104), (48, 100), (77, 100), (96, 98 if lifted else 103),
            (97, 116), (35, 118)], 4)
        pose = Image.new("RGBA", (512, 512))
        pose.alpha_composite(feet, (-15, 0))
        pose.alpha_composite(torso, (0, -2 if lifted else 0))
        walk.alpha_composite(pose, (512 * index, 0))
    yield "chicken_walk", walk


def write_png(target, image):
    buffer = io.BytesIO()
    image.save(buffer, format="PNG", optimize=True)
    target.write_bytes(buffer.getvalue())


def preview(path):
    scale = 4
    ox, oy = FOG_ORIGIN
    image = Image.new("RGBA", (FOG_CANVAS[0] * scale, FOG_CANVAS[1] * scale), (255, 255, 255, 255))
    draw = ImageDraw.Draw(image)
    draw.polygon([((x - ox) * scale, (y - oy) * scale) for x, y in cloud_outline(FOG_LUMPS)],
                 fill=FOG_FILL_BOTTOM, outline=FOG_LINE)
    image.save(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview", action="store_true", help="Write an outline preview to tmp/.")
    args = parser.parse_args()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for name, svg in [("fog_body", fog_svg()), ("fog_smile", fog_svg(mouth=True, sparks=True)),
                      ("fog_sleep", fog_svg(sleep=True))]:
        path = OUTPUT / f"{name}.svg"
        path.write_text(svg, "utf8")
        print(f"{name}: {FOG_CANVAS[0]}x{FOG_CANVAS[1]} svg")
    for name, image in chicken_assets():
        write_png(OUTPUT / f"{name}.png", image)
        print(f"{name}: {image.width}x{image.height}")
    if args.preview:
        scratch = ROOT / "tmp/typing-rework"
        scratch.mkdir(parents=True, exist_ok=True)
        preview(scratch / "fog_preview.png")


if __name__ == "__main__":
    main()
