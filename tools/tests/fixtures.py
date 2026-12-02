"""Isolated test workspaces, never a game implementation or source-art editor."""
import json
from pathlib import Path
import shutil
import tempfile
import time

PROJECT = Path(__file__).resolve().parents[2]
SCRATCH = PROJECT / "tmp/checker-tests"


def prune_scratch(max_age_hours=6, keep_recent=5):
    """删除陈旧的隔离沙箱，避免测试副本在工程 tmp 无限堆积。

    只动超过 max_age_hours 的目录，且始终保留最近 keep_recent 个；
    正在运行的测试目录 mtime 是新的，不会被误删。删除失败一律忽略。
    """
    if not SCRATCH.exists():
        return
    cutoff = time.time() - max_age_hours * 3600
    try:
        entries = sorted(
            (p for p in SCRATCH.iterdir() if p.is_dir()),
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        )
    except OSError:
        return
    for stale in entries[keep_recent:]:
        try:
            if stale.stat().st_mtime < cutoff:
                shutil.rmtree(stale, ignore_errors=True)
        except OSError:
            continue


def workspace_fixture():
    SCRATCH.mkdir(parents=True, exist_ok=True)
    prune_scratch()
    temporary = tempfile.TemporaryDirectory(prefix="fixture-", dir=SCRATCH)
    root = Path(temporary.name)
    assert root.resolve().is_relative_to(SCRATCH.resolve())
    for folder in ("research/brown-bunny/assets", "research/brown-bunny/source"):
        shutil.copytree(PROJECT / folder, root / folder)
    paths = [
        "research/brown-bunny/review/inventory.json",
        "research/brown-bunny/legacy-baseline/asset_catalog.json",
        "research/brown-bunny/legacy-baseline/asset_usage.md",
        "tools/asset_policy.json", "tools/check_godot_assets.gd",
    ]
    for relative in paths:
        destination = root / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(PROJECT / relative, destination)
    return temporary, root


def read_catalog(root):
    return json.loads((root / "research/brown-bunny/legacy-baseline/asset_catalog.json").read_text(encoding="utf8"))


def write_catalog(root, catalog):
    (root / "research/brown-bunny/legacy-baseline/asset_catalog.json").write_text(json.dumps(catalog, ensure_ascii=False), encoding="utf8")


def create_game_fixture(root):
    """A tiny import project with all 46 textures and 7 clips, no gameplay."""
    catalog = read_catalog(root)
    policy = json.loads((root / "tools/asset_policy.json").read_text(encoding="utf8"))
    aliases = {e["runtime_alias"]: e for e in catalog["files"] if e["status"] == "use"}
    game = root / "game"
    game.mkdir()
    (game / "project.godot").write_text('config_version=5\n[application]\nconfig/name="Asset checker fixture"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding="utf8")
    for e in aliases.values():
        destination = game / e["godot_target"][6:]
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(root / "research/brown-bunny/assets/BunnyPopulationSprites" / e["source_path"], destination)
    grouped = {}
    for animation in policy["animations"]:
        grouped.setdefault(animation["resource"], []).append(animation["catalog_clip"])
    for resource, clips in grouped.items():
        paths = list(dict.fromkeys(aliases[a]["godot_target"] for c in clips for a in c["source_aliases_in_order"]))
        extids = {p: str(i + 1) for i, p in enumerate(paths)}
        external = [f'[ext_resource type="Texture2D" path={json.dumps(p)} id="{extids[p]}"]' for p in paths]
        subresources, animations = [], []
        for c in clips:
            textures = []
            for alias in c["source_aliases_in_order"]:
                e = aliases[alias]
                grid = e["frame_grid"]
                if grid:
                    for i in range(grid["columns"]):
                        subid = f'Atlas_{len(subresources)}'
                        subresources.append(f'[sub_resource type="AtlasTexture" id="{subid}"]\natlas = ExtResource("{extids[e["godot_target"]]}")\nregion = Rect2({i * grid["cell_width"]}, 0, {grid["cell_width"]}, {grid["cell_height"]})\n')
                        textures.append(f'SubResource("{subid}")')
                else:
                    textures.append(f'ExtResource("{extids[e["godot_target"]]}")')
            frames = ", ".join('{"duration": 1.0, "texture": ' + t + '}' for t in textures)
            animations.append('{"frames": [' + frames + '], "loop": ' + str(c["loop"]).lower() + ', "name": &' + json.dumps(c["name"]) + ', "speed": ' + str(float(c["fps_initial"])) + '}')
        text = '[gd_resource type="SpriteFrames" load_steps=' + str(1 + len(external) + len(subresources)) + ' format=3]\n\n' + '\n'.join(external) + '\n\n' + '\n'.join(subresources) + '\n[resource]\nanimations = [' + ',\n'.join(animations) + ']\n'
        destination = game / resource[6:]
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(text, encoding="utf8")
    return game
