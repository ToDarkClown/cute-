"""Stage the revised disguise sprites without altering approved runtime assets."""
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

STAGE = ROOT / "tmp/s5_disguise_revision2"
SHEETS = ("main", "interactions", "gait", "social", "rest")
SLEEP_POSES = {"R", "r1", "r2", "r3"}
# A–I and J–R name the two original atlases. Lowercase codes name the
# action-specific redraws, numbered left-to-right and top-to-bottom.
TIMELINES = {
    "battle": {
        "idle": "A s4 s5 J", "move": "g1 g2 g3 g4 g5 g6", "attack": "D E g7 A",
        "hurt": "F J", "skill": "A g8 D L g9 s4", "retreat": "g6 g5 g4 g3",
    },
    "life": {
        "idle": "A s4 s5 J", "walk": "g1 g2 g3 g4 g5 g6", "pet_start": "A M",
        "pet_loop": "M s7 s8 s6", "pet_end": "s6 A", "eat": "A s1 H s2 s3 s4",
        "play": "g3 G r8 g4 L g6", "held": "N r4", "land": "O r9",
        "drowsy": "J s9 P r7", "sleep_start": "P Q", "sleep_loop": "R r1 r2 r3",
        "wake": "r3 Q r5 A", "celebrate": "A G r8 s4",
    },
}
# Display height is keyed to the drawn stance. Horizontal reach and the size
# of the ORIGINAL pose's silhouette do not determine the character scale.
POSE_HEIGHTS = {
    "D": 101, "E": 101, "F": 100, "G": 102, "L": 100, "M": 103,
    "N": 101, "O": 83, "P": 102, "Q": 77, "R": 61,
    "g1": 103, "g2": 101, "g3": 104, "g4": 103, "g5": 101, "g6": 104,
    "g7": 102, "g8": 103, "g9": 101,
    "s6": 104, "s7": 103, "s8": 103, "s9": 103,
    "r1": 61, "r2": 60, "r3": 61, "r4": 100,
    "r5": 89, "r7": 103, "r8": 102, "r9": 94,
}


def extract_poses(path):
    with Image.open(path) as image:
        atlas = image.convert("RGBA")
    if atlas.getchannel("A").getextrema()[0] != 0:
        raise ValueError(f"Atlas is opaque: {path}")
    pixels = np.asarray(atlas)
    opaque = pixels[:, :, 3] > 80
    labels, _ = ndimage.label(opaque, structure=np.ones((3, 3)))
    counts = np.bincount(labels.ravel())
    counts[0] = 0
    figures = np.argsort(counts)[-9:]
    if len(figures) != 9 or counts[figures[0]] < 4500:
        raise ValueError(f"Expected nine connected figures in {path}")
    locations = ndimage.center_of_mass(opaque, labels, figures)
    bounds = ndimage.find_objects(labels)
    poses = {}
    for label, (y, x) in zip(figures, locations, strict=True):
        # Assign by centroid, then isolate the entire component. Equal grid
        # cropping clips hair and feet if a drawn pose crosses a cell boundary.
        slot = int(y * 3 / atlas.height) * 3 + int(x * 3 / atlas.width)
        rows, columns = bounds[label - 1]
        rows = slice(max(rows.start - 3, 0), min(rows.stop + 3, atlas.height))
        columns = slice(max(columns.start - 3, 0), min(columns.stop + 3, atlas.width))
        figure = ndimage.binary_dilation(labels[rows, columns] == label, iterations=3)
        rgba = pixels[rows, columns].copy()
        rgba[~figure] = 0
        pose = Image.fromarray(rgba)
        if slot in poses:
            raise ValueError(f"Multiple figures in {path}, slot {slot}")
        poses[slot] = pose.crop(pose.getbbox())
    return [poses[slot] for slot in range(9)]


def position_pose(pose, original, cell, height):
    bounds = original.getchannel("A").point(lambda value: 255 if value > 110 else 0).getbbox()
    unit = cell / 128
    # Keep the original contact point, allowing differences in posture and in
    # the horizontal silhouette. Only the actual canvas can limit the scale.
    height = min(height * unit, bounds[3] - 3 * unit)
    scale = min(height / pose.height, (cell - 6 * unit) / pose.width)
    art = pose.resize((round(pose.width * scale), round(pose.height * scale)), Image.Resampling.LANCZOS)
    center = (bounds[0] + bounds[2]) / 2
    left = max(round(3 * unit), min(round(center - art.width / 2), round(cell - 3 * unit) - art.width))
    top = max(round(3 * unit), bounds[3] - art.height)
    frame = Image.new("RGBA", (cell, cell))
    frame.alpha_composite(art, (left, top))
    return frame, (left, top, left + art.width, top + art.height)


def pose_data(frame, bounds, code):
    left, top, right, bottom = bounds
    width, height = right - left, bottom - top
    unit = frame.width / 128
    asleep = code in SLEEP_POSES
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
    torso_x = 0.70 if code in SLEEP_POSES else 0.56 if code in {"Q", "r5"} else 0.51
    torso_y = 0.75 if code in SLEEP_POSES or code in {"Q", "r5"} else 0.69
    width = 0.19 if product_id == "claude_doubao" else 0.30
    shape = 1 - ((x - torso_x) / width) ** 2 - ((y - torso_y) / 0.23) ** 2
    dark = np.clip((0.35 - lightness) * 8, 0, 1)
    warmth = np.clip((0.17 - (rgb[:, :, 0] - rgb[:, :, 2])) * 12, 0, 1)
    weight = np.clip(shape * 5, 0, 1) * dark * warmth * (pixels[:, :, 3] > 0.85)
    return Image.fromarray(np.rint(weight * 255).astype(np.uint8))


def build():
    base = read(ROOT / "tools/policy_garden_guard_s5.json")
    library = read(GAME / "data/art_library.json")
    config = {"version": 1, "items": [], "visuals": {}, "frames": {}, "poses": {}, "masks": {}}
    images, resources, source_masters = [], [], {}
    visual_data.STAGE = STAGE / "game"
    previews = STAGE / "review"
    previews.mkdir(parents=True, exist_ok=True)
    landmarks = RESEARCH / "revision2" / "head_landmarks.json"
    reviewed_heads = read(landmarks)
    source_masters[landmarks.relative_to(ROOT).as_posix()] = digest(landmarks)

    def save_image(image, path, source):
        dest = visual_data.STAGE / path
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
        masters = [RESEARCH / product_id / f"{part}.png" for part in SHEETS[:2]]
        masters.extend(RESEARCH / "revision2" / product_id / f"{part}.png" for part in SHEETS[2:])
        for master in masters:
            source_masters[master.relative_to(ROOT).as_posix()] = digest(master)
        sources = [path.relative_to(ROOT).as_posix() for path in masters]
        codes = [*list("ABCDEFGHIJKLMNOPQR"), *(f"{part[0]}{i}" for part in SHEETS[2:] for i in range(1, 10))]
        poses = dict(zip(codes, (pose for master in masters for pose in extract_poses(master)), strict=True))
        head_fractions = reviewed_heads[product_id]
        standing_head = 105 * head_fractions["A"]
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
                sequence = timelines[name]
                if product_id == "claude_coco" and context == "battle" and name == "skill":
                    sequence = "A D g8 E g9 s4"
                timeline = sequence.split()
                if len(timeline) != count or len(set(timeline)) != count:
                    raise ValueError(f"Invalid timeline {product_id}/{name}: {timeline}")
                source = library["life_hd"][actor][name] if context == "life" else library["textures"][contract["source_alias"]]
                with Image.open(GAME / source[6:]) as texture:
                    original_strip = texture.convert("RGBA")
                strip = Image.new("RGBA", (cell * count, cell))
                mask = Image.new("L", strip.size)
                entries = {}
                unique_pixels = set()
                labels.text((3, row * 128 + 10), name, fill="#493326")
                for index, code in enumerate(timeline):
                    original_frame = original_strip.crop((index * cell, 0, (index + 1) * cell, cell))
                    # Reviewed crown-to-chin heights stabilize the head size
                    # when drawing proportions differ across source sheets.
                    stance = POSE_HEIGHTS.get(code, 105)
                    face_end = head_fractions[code]
                    adjustment = standing_head / face_end - stance
                    height = stance if code in SLEEP_POSES else stance + float(np.clip(adjustment, -6, 6)) / 2
                    frame, bounds = position_pose(poses[code], original_frame, cell, height)
                    pixels = frame.tobytes()
                    if pixels in unique_pixels:
                        raise ValueError(f"Repeated output: {key}/{name}/{index + 1}")
                    unique_pixels.add(pixels)
                    strip.paste(frame, (cell * index, 0))
                    entries[str(index)] = pose_data(frame, bounds, code)
                    if actor == "claude":
                        frame_mask = cloth_mask(frame, bounds, code, product_id)
                        if frame_mask.getextrema()[1] < 15:
                            raise ValueError(f"Missing fabric mask: {key}/{name}/{index + 1}")
                        mask.paste(frame_mask, (cell * index, 0))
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
                "sha256": digest(visual_data.STAGE / resource[6:]),
            })
    path = visual_data.STAGE / "data/s5_shop_disguises.json"
    write(path, config)
    write(STAGE / "manifest.json", {
        "images": images, "resources": resources, "source_masters": source_masters,
        "catalog_sha256": digest(path),
    })


if __name__ == "__main__":
    build()
