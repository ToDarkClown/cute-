"""Register the four reviewed pose atlases against the original S5 timelines."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import build_s5_shop_visual_data as visual_data
from prepare_s5_shop_art import GAME, ROOT, digest, read, write


RESEARCH = ROOT / "research/garden-guard/shop_disguises"
ASSETS = "assets/garden_guard_s5_shop_disguises"
ANIMATIONS = "assets/animations/garden_guard/s5_shop_disguises"
PRODUCTS = {
    "deepseek_gamini": ("deepseek", "伪装成大肥鱼的Gamini"),
    "deepseek_gqt": ("deepseek", "伪装成大肥鱼Gqt"),
    "claude_coco": ("claude", "伪装成克劳德的可可"),
    "claude_doubao": ("claude", "伪装成克劳德的豆宝"),
}

# A–I are the main atlas. J–R are the interaction atlas.
TIMELINES = {
    "battle": {
        "idle": "AAJA", "move": "BKCBKC", "attack": "DEEA",
        "hurt": "FJ", "skill": "ADLLEG", "retreat": "CBKJ",
    },
    "life": {
        "idle": "AAJA", "walk": "BKCBKC", "pet_start": "AM",
        "pet_loop": "MMJM", "pet_end": "MA", "eat": "AHHHHJ",
        "play": "BGCGLG", "held": "NN", "land": "OA", "drowsy": "JPPP",
        "sleep_start": "PQ", "sleep_loop": "RRRR", "wake": "RQJA",
        "celebrate": "AGGA",
    },
}
# Small adjustments within repeated key poses, in normalized frame units.
BREATH = {
    "idle": [0, 0.9, 0.4, -0.4], "pet_loop": [0, 1, 0, -1],
    "eat": [0, 1, -1, 2, 0, 0], "held": [-2, 2],
    "drowsy": [0, -1, 1, 0], "sleep_loop": [0, 0.8, 1.3, 0.6],
    "attack": [0, 1, -1, 0], "skill": [0, 0, 1, -1, 0, 0],
    "celebrate": [0, 1, -1, 0],
}


def extract_poses(path):
    with Image.open(path) as image:
        atlas = image.convert("RGBA")
    if atlas.getchannel("A").getextrema()[0] != 0:
        raise ValueError(f"Atlas is opaque: {path}")
    poses = []
    for index in range(9):
        column, row = index % 3, index // 3
        box = (
            round(column * atlas.width / 3), round(row * atlas.height / 3),
            round((column + 1) * atlas.width / 3), round((row + 1) * atlas.height / 3),
        )
        pixels = np.asarray(atlas.crop(box)).copy()
        labels, _ = ndimage.label(pixels[:, :, 3] > 80, structure=np.ones((3, 3)))
        counts = np.bincount(labels.ravel())
        counts[0] = 0
        if counts.max() < 4500:
            raise ValueError(f"Missing figure in {path.name}, cell {index}")
        figure = ndimage.binary_dilation(labels == counts.argmax(), iterations=3)
        pixels[~figure] = 0
        pose = Image.fromarray(pixels)
        poses.append(pose.crop(pose.getbbox()))
    return poses


def position_pose(pose, original, cell, adjustment):
    bounds = original.getchannel("A").point(lambda value: 255 if value > 110 else 0).getbbox()
    unit = cell / 128
    height = min(bounds[3] - bounds[1] + adjustment * unit, cell - 8 * unit)
    width = min(max(bounds[2] - bounds[0], 82 * unit), cell - 12 * unit)
    scale = min(height / pose.height, width / pose.width)
    art = pose.resize((round(pose.width * scale), round(pose.height * scale)), Image.Resampling.LANCZOS)
    center = (bounds[0] + bounds[2]) / 2
    left = max(round(5 * unit), min(round(center - art.width / 2), round(cell - 5 * unit) - art.width))
    top = max(round(3 * unit), bounds[3] - art.height)
    frame = Image.new("RGBA", (cell, cell))
    frame.alpha_composite(art, (left, top))
    return frame, (left, top, left + art.width, top + art.height)


def pose_data(frame, bounds, code):
    left, top, right, bottom = bounds
    width, height = right - left, bottom - top
    unit = frame.width / 128
    asleep = code == "R"
    alpha = np.asarray(frame.getchannel("A"))
    # Read the center of the opaque upper scalp, skipping the thin hair tips.
    row = top + round(height * (0.29 if asleep else 0.22))
    xs = np.flatnonzero(alpha[row, left:right] > 128)
    scalp = left + float(np.median(xs)) if xs.size else (left + right) / 2
    if asleep:
        scalp = left + width * 0.34
    return {
        "head": {
            "position": [round(scalp / unit - 64, 2), round(row / unit - 64, 2)],
            "rotation_deg": -23 if asleep else -12 if code == "Q" else 0,
            "scale": [0.82, 0.82] if asleep else [0.9, 0.9],
        },
        "aura": {"position": [0, 0]},
    }


def cloth_mask(frame, bounds, code, product_id):
    left, top, right, bottom = bounds
    pixels = np.asarray(frame, dtype=np.float32) / 255
    y, x = np.indices(pixels.shape[:2])
    x = (x - left) / (right - left)
    y = (y - top) / (bottom - top)
    rgb = pixels[:, :, :3]
    lightness = rgb @ np.array([0.299, 0.587, 0.114])
    # Only cover dark fabric in the torso/skirt. Exclude skin, orange flower,
    # blonde and brown hair, the outer silhouette, and the crop in eat.
    torso_x = 0.70 if code == "R" else 0.56 if code == "Q" else 0.51
    torso_y = 0.75 if code in "RQ" else 0.69
    width = 0.19 if product_id == "claude_doubao" else 0.30
    shape = 1 - ((x - torso_x) / width) ** 2 - ((y - torso_y) / 0.23) ** 2
    dark = np.clip((0.35 - lightness) * 8, 0, 1)
    warmth = np.clip((0.17 - (rgb[:, :, 0] - rgb[:, :, 2])) * 12, 0, 1)
    weight = np.clip(shape * 5, 0, 1) * dark * warmth * (pixels[:, :, 3] > 0.85)
    return Image.fromarray(np.rint(weight * 255).astype(np.uint8))


def build():
    approval = ROOT / "tools/policy_garden_guard_s5_shop_disguises.json"
    if approval.exists():
        raise SystemExit("Disguise approval already exists. Refusing automatic refresh.")
    base = read(ROOT / "tools/policy_garden_guard_s5.json")
    library = read(GAME / "data/art_library.json")
    config = {"version": 1, "items": [], "visuals": {}, "frames": {}, "poses": {}, "masks": {}}
    images, resources, source_masters = [], [], {}
    visual_data.STAGE = GAME
    previews = ROOT / "tmp/s5_disguise_reviews"
    previews.mkdir(parents=True, exist_ok=True)

    def save_image(image, path, source):
        dest = GAME / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        image.save(dest, optimize=True)
        alias = Path(path).with_suffix("").as_posix().removeprefix(ASSETS + "/").replace("/", "_")
        images.append({
            "id": "disguise_" + alias, "target": "res://" + path, "canvas": list(image.size),
            "sha256": digest(dest), "provenance": source,
            "license": "Project-generated art derived from user-supplied visual references.",
        })
        return images[-1]

    for product_id, (actor, name) in PRODUCTS.items():
        masters = [RESEARCH / product_id / f"{part}.png" for part in ("main", "interactions")]
        for master in masters:
            source_masters[master.relative_to(ROOT).as_posix()] = digest(master)
        sources = [path.relative_to(ROOT).as_posix() for path in masters]
        poses = dict(zip("ABCDEFGHIJKLMNOPQR", extract_poses(masters[0]) + extract_poses(masters[1])))
        config["items"].append({"id": product_id, "name": name, "kind": "skin", "slot": "skin", "price": 60, "targets": [actor]})
        config["visuals"][product_id] = {"portrait_actor": actor, "portrait_context": "life"}
        for context, timelines in TIMELINES.items():
            key = f"{actor}/{product_id}/{context}"
            resource_id = ("life_" if context == "life" else "") + actor
            original = next(row for row in base["actors"] if row["id"] == resource_id)
            cell = 512 if context == "life" else 128
            config["poses"][key] = {}
            if actor == "claude":
                config["masks"][key] = {}
            clips = []
            review = Image.new("RGB", (850, len(original["clips"]) * 128), "#f5edda")
            labels = ImageDraw.Draw(review)
            for row, contract in enumerate(original["clips"]):
                name, count = contract["name"], contract["frames"]
                timeline = timelines[name]
                if len(timeline) != count:
                    raise ValueError(f"Invalid timeline {product_id}/{name}: {timeline}")
                source = library["life_hd"][actor][name] if context == "life" else library["textures"][contract["source_alias"]]
                original_strip = Image.open(GAME / source[6:]).convert("RGBA")
                strip = Image.new("RGBA", (cell * count, cell))
                mask = Image.new("L", strip.size)
                entries = {}
                labels.text((3, row * 128 + 10), name, fill="#493326")
                for index, code in enumerate(timeline):
                    original_frame = original_strip.crop((index * cell, 0, (index + 1) * cell, cell))
                    adjustment = BREATH.get(name, [0] * count)[index]
                    frame, bounds = position_pose(poses[code], original_frame, cell, adjustment)
                    strip.paste(frame, (cell * index, 0))
                    entries[str(index)] = pose_data(frame, bounds, code)
                    if actor == "claude":
                        mask.paste(cloth_mask(frame, bounds, code, product_id), (cell * index, 0))
                    small = frame.resize((118, 118), Image.Resampling.LANCZOS)
                    review.paste(small, (105 + index * 120, row * 128), small)
                config["poses"][key][name] = entries
                art_path = f"{ASSETS}/{product_id}/{context}/{name}.png"
                image = save_image(strip, art_path, {
                    "masters": sources, "timeline": timeline, "registration_source": source,
                })
                clips.append({**contract, "cell": [cell, cell], "source_alias": image["id"], "source": image["target"]})
                if actor == "claude":
                    mask_path = f"{ASSETS}/{product_id}/{context}/{name}_mask.png"
                    save_image(mask, mask_path, {"method": "frame-local dark fabric mask", "strip": image["target"]})
                    config["masks"][key][name] = "res://" + mask_path
            review.save(previews / f"{product_id}_{context}.png")
            resource = f"res://{ANIMATIONS}/{product_id}_{context}.tres"
            visual_data.sprite_resource(resource, clips)
            config["frames"][key] = resource
            resources.append({
                "id": f"{product_id}_{context}", "product": product_id, "actor": actor,
                "context": context, "resource": resource, "clips": clips,
                "sha256": digest(GAME / resource[6:]),
            })
    path = GAME / "data/s5_shop_disguises.json"
    write(path, config)
    write(RESEARCH / "manifest.json", {
        "images": images, "resources": resources, "source_masters": source_masters,
        "catalog_sha256": digest(path),
    })


if __name__ == "__main__":
    build()
