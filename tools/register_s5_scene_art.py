"""One-time approval for the S5 main-map scene art.

The script refuses to overwrite an existing approval. Re-running it never
refreshes hashes: a changed image must be reviewed and re-approved by hand.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
OUT = GAME / "assets/garden_guard_s5_scene"
SOURCES = ROOT / "research/garden-guard/scene/selected"
POLICY = ROOT / "tools/policy_garden_guard_s5_scene_art.json"

PROMPTS = [
    {
        "id": "ground_meadow",
        "prompt": "Seamless hand-painted spring meadow grass ground texture, directly top-down, fresh sunlit meadow green with muted olive shadows and warm cream highlights, soft short grass blades in loose clusters, low contrast, no flowers, no stones, no baked shadows, perfectly tileable on all four edges.",
    },
    {
        "id": "ground_soil_moss",
        "prompt": "Seamless hand-painted bare soil and moss ground textures, directly top-down, warm natural ochre earth with tiny pebbles, and soft muted moss green with tiny clumps, low contrast, evenly lit, perfectly tileable.",
    },
    {
        "id": "road_dirt",
        "prompt": "Seamless hand-painted dirt road surface texture, directly top-down, warm light-brown packed earth with slightly darker wheel ruts, scattered tiny pebbles and faint hoof prints, low contrast, no road outline, perfectly tileable.",
    },
    {
        "id": "vegetation",
        "prompt": "Sprite sheets of four storybook countryside trees and six woodland plants, elevated top-down three-quarter orthographic view, clean simplified shapes, soft warm painted shading, thin warm dark-brown outline, transparent background, no ground or cast shadow.",
    },
    {
        "id": "props",
        "prompt": "Sprite sheets of six rural props (field stones, mossy boulder, stump, fallen branch, barrel, crate) and four farm props (fence, haystack, signpost, bucket), cozy storybook cartoon illustration, warm upper-left sunlight, transparent background.",
    },
    {
        "id": "granary",
        "prompt": "A charming fairy-tale countryside radish granary, warm timber walls, handcrafted clay tile roof, radish crate beside the door, elevated top-down three-quarter orthographic view, soft upper-left sunlight, transparent background, no text.",
    },
    {
        "id": "wheat_wetland",
        "prompt": "Seamless golden wheat field ground texture, and a sprite sheet of wetland plants (mushrooms, cattail reeds, lily pad, mossy stone, marsh grass, mossy log), storybook cartoon style matching the other assets.",
    },
]

LICENSE = (
    "Original artwork generated for Garden Guard with the project's image generation tool "
    "and processed by tools/build_s5_scene_art.py. No third-party source imagery, characters "
    "or textures were used; the generated sources are recorded under research/garden-guard/scene."
)
PROVENANCE = (
    "2026-11-28 S5 main-map art pass: 22 generated sheets and textures were cut, keyed, "
    "trimmed, made seamless and graded offline. Pixel output is deterministic from the "
    "recorded sources and prompts; approvals are frozen and never refreshed automatically."
)


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    if POLICY.exists():
        raise SystemExit("Refusing to refresh an existing approval: " + str(POLICY))
    images = []
    for path in sorted(OUT.glob("*.png")):
        with Image.open(path) as im:
            canvas = [im.width, im.height]
        images.append(
            {
                "id": "s5_scene_" + path.stem,
                "target": "res://assets/garden_guard_s5_scene/" + path.name,
                "canvas": canvas,
                "sha256": sha(path),
            }
        )
    sources = [{"path": str(p.relative_to(ROOT)).replace("\\", "/"), "sha256": sha(p)} for p in sorted(SOURCES.glob("*.png"))]
    policy = {
        "id": "s5_scene_art",
        "license": LICENSE,
        "provenance": PROVENANCE,
        "prompts": PROMPTS,
        "sources": sources,
        "images": images,
    }
    POLICY.write_text(json.dumps(policy, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
    print(json.dumps({"images": len(images), "sources": len(sources), "policy": str(POLICY)}, indent=1))


if __name__ == "__main__":
    main()
