"""Stage registered Godot sprites from the original battle support artwork."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from math import ceil, cos, pi, sin
from pathlib import Path
import subprocess
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates


ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "research/garden-guard/battle_support"
ASSETS = "assets/garden_guard_s5_battle_support"
RESOURCES = "assets/animations/garden_guard/s5/battle_support"
SIZE, GROUND, COLUMNS, FPS = 192, 158, 8, 60
LOOKS = {
    "clover_medic": ("clover_medic_maple", 20),
    "wind_hare": ("wind_hare_twilight", 14),
    "brass_beetle": ("brass_beetle_rose", 16),
    "frost_moth": ("frost_moth_pearl", 20),
}
HATS = {
    "shell_thrower_acorn_hat": (.48, [0, 0]),
    "shell_thrower_sun_hat": (.50, [-2, 1]),
    "shell_thrower_court_cap": (.47, [-5, 0]),
    "shell_thrower_night_cap": (.48, [5, -1]),
}
HEADS = {
    "idle": [(43, 19, 8)],
    "move": [(43, 19, 8), (41, 19, 2)],
    "windup": [(36, 18, 0), (49, 21, 9)],
    "attack": [(39, 17, -13), (43, 19, 7)],
    "interrupt": [(41, 18, -11), (42, 19, 5)],
    "hurt": [(41, 18, -11)],
}


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def forge_cells(forge, sheet, output, columns, rows):
    # Pad at most three background pixels so Forge can preserve equal cell sizes.
    with Image.open(sheet) as source:
        width, height = source.size
        if width % columns or height % rows:
            padded = Image.new("RGB", (ceil(width / columns) * columns, ceil(height / rows) * rows),
                               source.convert("RGB").getpixel((0, 0)))
            padded.paste(source)
            sheet = output.with_suffix(".png")
            padded.save(sheet)
    subprocess.run([
        sys.executable, str(forge / "assemble_frames.py"), "--sheet", str(sheet),
        "--cols", str(columns), "--rows", str(rows), "--key", "chroma", "--key-color", "magenta",
        "--output-dir", str(output),
    ], check=True)
    return sorted((output / "frames").glob("*.png"))


def subject(path):
    image = Image.open(path).convert("RGBA")
    bounds = image.getchannel("A").point(lambda alpha: 255 if alpha > 36 else 0).getbbox()
    if bounds is None:
        raise ValueError(f"No sprite in {path}")
    left, top, right, bottom = bounds
    return image.crop((max(0, left - 3), max(0, top - 3), min(image.width, right + 3), min(image.height, bottom + 3)))


def easing(t):
    t = min(1, max(0, t))
    return t * t * (3 - 2 * t)


def gesture(clip, t):
    """Return anticipation, release and rhythmic gait, all continuous at joins."""
    if clip == "support_windup":
        return easing(t), 0, 0
    if clip == "support_cast":
        return 1 - easing(t * 6), easing(t * 6) * (1 - easing((t - .18) / .82)), 0
    if clip == "attack":
        return .45 * sin(pi * min(t * 2.4, 1)), .85 * sin(pi * easing(t)), 0
    if clip in ("support_interrupt", "hurt"):
        return 0, -.65 * sin(pi * t), 0
    return 0, 0, sin(t * 2 * pi)


def frames_for(master, actor, clip, count):
    master.thumbnail((139, 123), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (SIZE, SIZE))
    canvas.paste(master, ((SIZE - master.width) // 2, GROUND - master.height))
    rgba = np.asarray(canvas, dtype=np.float32)
    rgba[:, :, :3] *= rgba[:, :, 3:] / 255
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    height = np.clip((GROUND - y) / 120, 0, 1)
    limb_weight = np.clip((y - 129) / 26, 0, 1) ** 2
    mode = list(LOOKS).index(actor)
    for index in range(count):
        t = index / count if clip in ("idle", "move") else index / (count - 1)
        aim, release, step = gesture(clip, t)
        walking = clip == "move"
        bounce = (1 - cos(t * 4 * pi)) * (3.8 if mode in (1, 3) else 2.2) if walking else step * 1.2
        rise = bounce + (2.0, 1.0, 0.0, 8.0)[mode] * aim + (6.0, 7.0, 2.0, 11.0)[mode] * release
        sx = 1 + (0.06, .07, .06, .09)[mode] * release + .032 * step - .065 * aim
        sy = 1 - .065 * aim + .077 * release - .016 * step
        lean = (8, 11, 5, 6)[mode] * aim - (10, 19, 14, 8)[mode] * release
        source_x = 96 + (x - 96 - lean * height) / sx
        source_y = GROUND + (y - GROUND + rise) / sy
        if walking:
            source_x -= np.sin((x - 96) * .115 + 2 * pi * t) * limb_weight * (5 if mode == 2 else 8)
            source_y += np.maximum(0, np.sin((x - 96) * .105 + 2 * pi * t)) * limb_weight * 4
        if mode == 0:  # the medic raises its leaf cap and satchel in opposite directions
            cap = np.clip((height - .56) * 3.9, 0, 1)
            satchel = np.exp(-((x - 132) ** 2 + (y - 123) ** 2) / 740)
            source_y += cap * (8 * aim + 7 * release) - satchel * 7 * release
            source_x += cap * (step * 3 - release * 6)
        elif mode == 1:  # the hare cocks its ears and leans into a short puff
            ear = np.clip((height - .59) * 4, 0, 1)
            source_x -= ear * (13 * aim + 18 * release + step * 5)
            source_y += ear * (9 * aim - 5 * release)
        elif mode == 2:  # the beetle rings its antennae against the shell
            antenna = np.clip((height - .55) * 4, 0, 1) * np.clip((105 - x) / 27, 0, 1)
            rattle = 8 * sin(t * pi * 8) * release if clip == "support_cast" else 0
            source_x -= antenna * (18 * aim - 8 * release + rattle)
            source_y -= antenna * 8 * aim
        elif mode == 3:  # the moth opens its fan wing, then makes two quick wingbeats
            wing = np.clip((x - 92) / 53, 0, 1) * np.clip((143 - y) / 66, 0, 1)
            flap = sin(2 * pi * t) if clip in ("idle", "move") else sin(4 * pi * t) * release
            source_x -= wing * (15 * aim + 13 * release + 9 * flap)
            source_y += wing * (7 * aim + 18 * release + 9 * flap)
        warped = np.stack([map_coordinates(rgba[:, :, channel], (source_y, source_x),
                                            order=1, mode="constant") for channel in range(4)], axis=-1)
        alpha = warped[:, :, 3:]
        warped[:, :, :3] = np.divide(warped[:, :, :3] * 255, alpha, where=alpha > .5,
                                     out=np.zeros_like(warped[:, :, :3]))
        yield Image.fromarray(np.round(warped).clip(0, 255).astype(np.uint8))


def build_look(stage, path, actor, name, windup):
    counts = {"idle": 72, "move": 42, "attack": 35, "hurt": 15,
              "support_windup": windup * 3 + 1, "support_cast": 30, "support_interrupt": 30}
    master = subject(path)
    rows, metadata, atlases, slices, animations = [], [], [], [], []
    for clip_index, (clip, count) in enumerate(counts.items()):
        alias = f"{name}_{clip}"
        sheet = Image.new("RGBA", (SIZE * COLUMNS, SIZE * ceil(count / COLUMNS)))
        resource_path = f"{ASSETS}/{alias}.png"
        atlas_id = f"sheet_{clip_index}"
        atlases.append(f'[ext_resource type="Texture2D" path="res://{resource_path}" id="{atlas_id}"]')
        frame_entries = []
        # Both moth looks use independent wing plates for movement only.
        flight = actor == "frost_moth" and clip == "move"
        samples = [None] * count if flight else frames_for(master.copy(), actor, clip, count)
        for i, frame in enumerate(samples):
            x, y = i % COLUMNS * SIZE, i // COLUMNS * SIZE
            if not flight:
                sheet.paste(frame, (x, y))
            slice_id = f"{clip}_{i}"
            slices.append(f'[sub_resource type="AtlasTexture" id="{slice_id}"]\n'
                          f'atlas = ExtResource("{atlas_id}")\nregion = Rect2({x}, {y}, {SIZE}, {SIZE})\nfilter_clip = true')
            frame_entries.append(f'{{"duration": 1.0, "texture": SubResource("{slice_id}")}}')
        target = stage / resource_path
        target.parent.mkdir(parents=True, exist_ok=True)
        if flight:
            target.write_bytes((stage / "moth_flight" / target.name).read_bytes())
        else:
            sheet.save(target)
        rows.append({"id": alias, "target": "res://" + resource_path, "canvas": list(sheet.size), "sha256": digest(target)})
        loop = clip in ("idle", "move")
        metadata.append({"name": clip, "source_alias": alias, "frames": count, "fps": FPS,
                         "loop": loop, "cell": [SIZE, SIZE], "columns": COLUMNS})
        animations.append(f'{{"frames": [{", ".join(frame_entries)}], "loop": {str(loop).lower()}, '
                          f'"name": &"{clip}", "speed": {FPS}.0}}')
    resource = f"{RESOURCES}/{name}.tres"
    output = stage / resource
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text('[gd_resource type="SpriteFrames" format=3]\n\n' + "\n".join(atlases)
                      + "\n\n" + "\n\n".join(slices) + "\n\n[resource]\nanimations = ["
                      + ",\n".join(animations) + "]\n", encoding="utf-8")
    return rows, {"id": name, "resource": "res://" + resource, "sha256": digest(output), "clips": metadata}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--forge-scripts", required=True, type=Path)
    args = parser.parse_args()
    stage = args.output.resolve()
    stage.mkdir(parents=True, exist_ok=False)
    monster_sheet, hat_sheet = (SOURCES / name for name in ("monster_masters.png", "thrower_hats_masters.png"))
    monsters = forge_cells(args.forge_scripts, monster_sheet, stage / "forge_monsters", 4, 2)
    hats = forge_cells(args.forge_scripts, hat_sheet, stage / "forge_hats", 2, 2)
    subprocess.run(["node", str(ROOT / "tools/animate_frost_moth.cjs"), str(stage / "moth_flight")], check=True)
    config = json.loads((ROOT / "game/data/s5_battle_support.json").read_text(encoding="utf-8"))
    config.update(frames={}, poses={}, visuals={})
    images, resources = [], []
    jobs = []
    with ThreadPoolExecutor(max_workers=4) as pool:
        for index, (actor, (skin, windup)) in enumerate(LOOKS.items()):
            for row, look in enumerate(("default", skin)):
                name = actor if row == 0 else skin
                future = pool.submit(build_look, stage, monsters[index + row * 4], actor, name, windup)
                jobs.append((f"{actor}/{look}/battle", future))
            config["visuals"][skin] = {"portrait_actor": actor}
        for look, future in jobs:
            rows, resource = future.result()
            images.extend(rows)
            resources.append(resource)
            config["frames"][look] = resource["resource"]
    for (name, (scale, offset)), source in zip(HATS.items(), hats, strict=True):
        hat = subject(source)
        hat.thumbnail((96, 76), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (100, 80))
        canvas.paste(hat, ((100 - hat.width) // 2, (80 - hat.height) // 2))
        relative = f"{ASSETS}/{name}.png"
        texture = "res://" + relative
        canvas.save(stage / relative)
        images.append({"id": name, "target": texture, "canvas": list(canvas.size), "sha256": digest(stage / relative)})
        config["visuals"][name] = {"texture": texture, "fit": {"shell_thrower": {"scale": scale, "offset": offset}}}
    for skin in ("default", "shell_thrower_harvest"):
        config["poses"][f"shell_thrower/{skin}/battle"] = {
            clip: {str(index): {"head": {"position": [round((x - 50) * 1.28, 2), round((y - 50) * 1.28, 2)],
                                       "rotation_deg": rotation}}
                   for index, (x, y, rotation) in enumerate(points)} for clip, points in HEADS.items()
        }
    data = stage / "data/s5_battle_support.json"
    write_json(data, config)
    write_json(stage / "policy_garden_guard_s5_battle_support.json", {
        "provenance": "OpenAI ImageGen original masters; Agent Sprite Forge chroma key and cell registration; project-authored 60 Hz mesh motion.",
        "license": "Project-generated original art.",
        "sources": [{"path": source.relative_to(ROOT).as_posix(), "sha256": digest(source)}
                    for source in (monster_sheet, hat_sheet)],
        "runtime_data": digest(data),
        "images": images, "resources": resources,
    })


if __name__ == "__main__":
    main()
