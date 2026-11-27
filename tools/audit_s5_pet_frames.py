"""Audit original and desktop S5 atlases, playback categories and geometry."""
import argparse
from functools import lru_cache
from hashlib import sha256
import json
from pathlib import Path
import re

from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "game"
ACTORS = ("bigmouth", "healer", "fog", "bell", "longneck", "deepseek", "claude", "mushroom")
LAYOUT = r'\{"frames":\s*\[(.*?)\],\s*"loop":\s*(true|false),\s*"name":\s*&"([^"]+)",\s*"speed":\s*([0-9.]+)\}'
ATLAS = (
    r'\[sub_resource type="AtlasTexture" id="([^"]+)"\]\s*'
    r'atlas = ExtResource\("([^"]+)"\)\s*'
    r'region = Rect2\((\d+), (\d+), (\d+), (\d+)\)'
)


@lru_cache(maxsize=24)
def image(path):
    with Image.open(ROOT / path.removeprefix("res://")) as sheet:
        return sheet.convert("RGBA")


def inspect_clip(frames, atlases, sources, hd_path, threshold):
    checked = []
    seen = {}
    for index, (duration, frame_id) in enumerate(frames):
        if hd_path:
            path = hd_path
            left, top, width, height = index * 512, 0, 512, 512
        else:
            resource, left, top, width, height = atlases[frame_id]
            path = sources[resource]
        sheet = image(path)
        right, bottom = left + width, top + height
        result = {"index": index, "source": path, "sheet_px": sheet.size,
                  "region_px": [left, top, width, height], "duration_weight": float(duration)}
        if right > sheet.width or bottom > sheet.height:
            result["status"] = "outside_sheet"
        else:
            frame = sheet.crop((left, top, right, bottom))
            alpha = frame.getchannel("A")
            bounds = alpha.point(lambda value: 255 if value >= threshold else 0).getbbox()
            result["bounds_px"] = bounds
            if bounds:
                result["foot_on_128_grid"] = round(bounds[3] * 128 / height, 2)
                result["center_x_on_128_grid"] = round((bounds[0] + bounds[2]) * 64 / width, 2)
            else:
                result["status"] = "empty"
            digest = sha256(frame.tobytes()).hexdigest()
            if digest in seen:
                result["same_pixels_as"] = seen[digest]
            else:
                seen[digest] = index
        checked.append(result)
    return checked


def desktop_use(actor, key):
    if key == "idle":
        if actor == "claude":
            return "InvalidAnimation", "Still 1, blink 2. Context props in 0 and 3."
        if actor == "deepseek":
            return "InvalidAnimation", "Still 1. Basketball in 0, 2 and 3."
        return "InvalidAnimation", "Still 0 only, with 2 as a blink except on fog."
    if key == "walk":
        if actor == "deepseek":
            return "ContextAnimation", "Basketball on every frame. Desk walk disabled."
        if actor == "fog":
            return "ContinuousAnimation", "Footed gait unused on desktop. Float rig owns movement."
        return "ContinuousAnimation", "Only enabled recurrent body cycle on desktop."
    if key == "sleep_loop":
        return "StaticPose", "Frame 0 held."
    if key == "play" and actor in {"claude", "deepseek"}:
        return "ContextAnimation", "Props and silhouettes differ between poses. Desktop play uses a separate toy."
    if key == "eat" and actor in {"claude", "deepseek"}:
        return ("ContextAnimation", "Food drawn in frame 0. Single pass without an added food sprite.") if actor == "claude" else (
            "InvalidAnimation", "Basketball in frame 3. Desktop uses a separate food sprite.")
    if key in {"held", "land", "drowsy", "celebrate", "play"}:
        return "ReactionAnimation", "No desktop playback. Pose cuts, baked movement or repeated emotes."
    if key == "pet_loop":
        return "ReactionAnimation", "First two frames only, held at frame 1. DeepSeek frame 2 contains a basketball."
    if key == "wake" and actor == "deepseek":
        return "ReactionAnimation", "First three frames only. Last frame contains a basketball."
    return "ReactionAnimation", "Explicit interaction, ordered single pass."


def inspect_actor(art, expected, actor, threshold, resource=None, effective=True):
    resource = resource or art["life"][actor]
    contents = (ROOT / resource.removeprefix("res://")).read_text(encoding="utf8")
    sources = {key: path for path, key in re.findall(
        r'\[ext_resource type="Texture2D" path="([^"]+)" id="([^"]+)"\]', contents
    )}
    atlases = {key: (source, *map(int, rect)) for key, source, *rect in re.findall(ATLAS, contents)}
    clips = {}
    for frames, loop, key, fps in re.findall(LAYOUT, contents, re.S):
        sequence = re.findall(r'"duration":\s*([0-9.]+),\s*"texture":\s*SubResource\("([^"]+)"\)', frames)
        hd_path = art.get("life_hd", {}).get(actor, {}).get(key) if effective else None
        checked = inspect_clip(sequence, atlases, sources, hd_path, threshold)
        feet = [frame["foot_on_128_grid"] for frame in checked if "foot_on_128_grid" in frame]
        category, use = desktop_use(actor, key)
        clips[key] = {
            "category": category, "desktop_use": use,
            "fps": float(fps), "loop": loop == "true", "frames": checked,
            "missing_frames": max(0, expected.get(key, 0) - len(sequence)),
            "foot_span_on_128_grid": round(max(feet) - min(feet), 2) if feet else None,
        }
    return {"resource": resource, "clips": clips, "missing_clips": sorted(set(expected) - clips.keys())}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--alpha", type=int, default=48, choices=range(1, 256), metavar="[1-255]")
    args = parser.parse_args()
    art = json.loads((ROOT / "data/art_library.json").read_text(encoding="utf8"))
    rules = json.loads((ROOT / "data/s5_rules.json").read_text(encoding="utf8"))
    expected = {entry["name"]: entry["frames"] for entry in rules["life_clips"]}
    actors = {actor: inspect_actor(art, expected, actor, args.alpha) for actor in ACTORS}
    source = {actor: inspect_actor(art, expected, actor, args.alpha, effective=False)
              for actor in art.get("life_hd", {})}
    outfits = {}
    for name in ("s5_cosmetic_art", "s5_shop_disguises"):
        config = json.loads((ROOT / f"data/{name}.json").read_text(encoding="utf8"))
        for key, path in config.get("frames", {}).items():
            actor, _, context = key.split("/")
            if context == "life":
                outfits[key] = inspect_actor(art, expected, actor, args.alpha, path, effective=False)
    print(json.dumps({"alpha": args.alpha, "actors": actors, "underlying_sd": source, "outfits": outfits}, indent=2))


if __name__ == "__main__":
    main()
