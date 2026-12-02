"""Extract S6 typing parts and a no-ball walk from the approved S5 art."""
import argparse
import io
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "game/assets/garden_guard_s5"
OUTPUT = ROOT / "game/assets/garden_guard_s6_typing"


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


def assets():
    fog = "life/fog"
    for name, clip, index in [
        ("fog_body", "idle", 0), ("fog_smile", "idle", 3), ("fog_sleep", "sleep_loop", 0)
    ]:
        yield name, cell(f"{fog}/{clip}.png", index)
    puff = cell(f"{fog}/eat.png", 0)
    yield "fog_puff", isolate(puff, [(27, 90), (38, 83), (50, 85), (55, 96), (46, 111), (24, 114)]).crop((24, 83, 56, 115))

    chicken = "life_hd/deepseek"
    idle = cell(f"{chicken}/idle.png", 1)
    # Keep the original head, overalls, tail and feet. The two wings pivot
    # independently and the desk covers their joins at the bottom of the pose.
    yield "chicken_body", isolate(idle, [(0, 0), (128, 0), (128, 71), (81, 71),
        (74, 94), (128, 94), (128, 128), (0, 128), (0, 96), (43, 96),
        (47, 73), (0, 73)], 4)
    yield "chicken_left", isolate(idle, [(31, 83), (39, 78), (48, 74), (47, 86),
        (43, 97), (29, 97)], 4).crop((116, 296, 196, 388))
    yield "chicken_right", isolate(idle, [(75, 73), (81, 73), (88, 79), (91, 89),
        (86, 94), (80, 94), (74, 88)], 4).crop((292, 292, 368, 380))
    yield "chicken_sleep", cell(f"{chicken}/sleep_loop.png", 0)

    # Preserve the approved no-ball torso. Transfer just the two walking feet
    # from the original walk, registered at the bottom of the overalls.
    walk = Image.new("RGBA", (512 * 6, 512))
    torso = idle.crop((0, 0, 512, 412))
    for index in range(6):
        source = cell(f"{chicken}/walk.png", index)
        lifted = index in (0, 3)
        feet = isolate(source, [(38, 104), (48, 100), (77, 100), (96, 98 if lifted else 103),
            (97, 116), (35, 118)], 4)
        pose = Image.new("RGBA", (512, 512))
        pose.alpha_composite(feet, (-15, 0))
        pose.alpha_composite(torso, (0, -2 if lifted else 0))
        walk.alpha_composite(pose, (512 * index, 0))
    yield "chicken_walk", walk


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Compare decoded pixels to the runtime assets.")
    args = parser.parse_args()
    if not args.check:
        OUTPUT.mkdir(parents=True, exist_ok=True)
    for name, image in assets():
        target = OUTPUT / f"{name}.png"
        if args.check:
            with Image.open(target) as current:
                if current.size != image.size or current.convert("RGBA").tobytes() != image.tobytes():
                    raise SystemExit(f"Pixel mismatch: {target}")
        else:
            if target.exists():
                raise SystemExit(f"Already exists: {target}")
            buffer = io.BytesIO()
            image.save(buffer, format="PNG", optimize=True)
            target.write_bytes(buffer.getvalue())
        print(f"{name}: {image.width}x{image.height}")


if __name__ == "__main__":
    main()
