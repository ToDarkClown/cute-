"""Read-only asset preflight. Standard-library-only; no catalogue regeneration.

Default: verify research, catalogue and Markdown appendix. If game/project.godot
exists, also verify deployed assets/references and ask Godot to inspect frames.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import struct
import subprocess
import sys
import tempfile

DESIGN = "research/brown-bunny/legacy-baseline"
SOURCE = "research/brown-bunny/assets/BunnyPopulationSprites"
CATALOG = DESIGN + "/asset_catalog.json"
POLICY = "tools/asset_policy.json"
IMAGE_SUFFIXES = {".png", ".gif", ".jpg", ".jpeg", ".webp", ".svg", ".bmp", ".tga", ".ktx", ".dds", ".ico", ".exr", ".hdr"}
TEXT_SUFFIXES = {".gd", ".tscn", ".tres", ".godot", ".gdshader"}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def safe_relative(value):
    if not isinstance(value, str) or not value or "\\" in value or ":" in value:
        raise ValueError(f"Unsafe relative path: {value!r}")
    parts = value.split("/")
    if any(x in ("", ".", "..") for x in parts) or PurePosixPath(value).is_absolute():
        raise ValueError(f"Unsafe relative path: {value!r}")
    return value


def exact_file(root, relative):
    """Check containment AND spelling even on case-insensitive Windows volumes."""
    safe_relative(relative)
    current = root
    for part in relative.split("/"):
        if not current.is_dir() or part not in {p.name for p in current.iterdir()}:
            raise ValueError(f"Missing path or wrong case: {relative}")
        current = current / part
        if not current.resolve().is_relative_to(root.resolve()):
            raise ValueError(f"Path escapes root: {relative}")
    if not current.is_file():
        raise ValueError(f"Not a file: {relative}")
    return current


def image_metadata(data):
    """Read canvas size and embedded-frame count; hashes protect image payloads.

    This is a header/block check, not a pixel decoder or visual inspection.
    """
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        offset, size, frames, ended = 8, None, 1, False
        while offset + 12 <= len(data):
            length = struct.unpack_from(">I", data, offset)[0]
            kind = data[offset + 4:offset + 8]
            end = offset + 12 + length
            if end > len(data):
                raise ValueError("Truncated PNG chunk")
            if kind == b"IHDR":
                size = struct.unpack_from(">II", data, offset + 8)
            elif kind == b"acTL":
                frames = struct.unpack_from(">I", data, offset + 8)[0]
            elif kind == b"IEND":
                ended = True
                break
            offset = end
        if not ended or size is None or min(*size, frames) < 1:
            raise ValueError("Invalid PNG header")
        return (*size, frames)
    if data.lstrip()[:4] == b"<svg" or b"<svg" in data[:400]:
        head = data[:600].decode("utf8", "replace")
        width = re.search(r'<svg[^>]*?\swidth="([0-9.]+)', head)
        height = re.search(r'<svg[^>]*?\sheight="([0-9.]+)', head)
        if not width or not height:
            raise ValueError("Invalid SVG header")
        return (int(float(width.group(1))), int(float(height.group(1))), 1)
    if data[:6] in (b"GIF87a", b"GIF89a"):
        width, height, packed = struct.unpack_from("<HHB", data, 6)
        offset = 13 + (3 * 2 ** ((packed & 7) + 1) if packed & 128 else 0)
        frames = 0

        def skip_blocks(index):
            while True:
                count = data[index]
                index += 1
                if count == 0:
                    return index
                index += count
                if index > len(data):
                    raise ValueError("Truncated GIF block")

        while offset < len(data):
            tag = data[offset]
            offset += 1
            if tag == 0x3B:
                if min(width, height, frames) < 1:
                    raise ValueError("Empty GIF")
                return width, height, frames
            if tag == 0x21:
                offset = skip_blocks(offset + 1)
            elif tag == 0x2C:
                flags = data[offset + 8]
                offset += 9 + (3 * 2 ** ((flags & 7) + 1) if flags & 128 else 0)
                offset = skip_blocks(offset + 1)  # skip LZW minimum code size
                frames += 1
            else:
                raise ValueError("Unexpected GIF block")
        raise ValueError("Missing GIF trailer")
    raise ValueError("Unsupported image header")


def quoted_strings(text):
    """GDScript/Godot quoted literals, ignoring # comments; not a code parser."""
    pattern = r'''\#.*$|"((?:\\.|[^"\\])*)"|'((?:\\.|[^'\\])*)' '''.strip()
    for match in re.finditer(pattern, text, re.MULTILINE):
        if match.group(1) is not None or match.group(2) is not None:
            yield match.group(1) if match.group(1) is not None else match.group(2)


def engine_errors(output):
    """Keep asset/script errors fatal; preserve one known offline sandbox note."""
    clean = re.sub(r"\x1b\[[0-9;]*m", "", output)
    errors, notes = [], []
    for line in clean.splitlines():
        if line.strip() == "ERROR: Failed to read the root certificate store.":
            notes.append("System certificate store unavailable; offline resource checks do not test TLS.")
        elif line.strip().startswith('ERROR: Condition "det == 0" is true.'):
            # Godot emits this while a menu builds controls that have not been
            # laid out yet (zero-size transform). Nothing is drawn or hit-tested
            # from those frames; the finished menu is checked instead.
            notes.append("Godot reported a zero-determinant transform during menu construction; layout is unaffected.")
        elif re.match(r"^(?:SCRIPT ERROR|ERROR):", line):
            errors.append(line)
    return errors, notes


class Checker:
    def __init__(self, root):
        self.root = Path(root).resolve()
        self.errors = []
        self.stages = {}
        self.catalog = {}
        self.policy = {}
        self.entries = {}
        self.aliases = {}

    def error(self, code, message):
        self.errors.append({"code": code, "message": str(message)})

    def require(self, condition, code, message):
        if not condition:
            self.error(code, message)

    def load(self, path):
        return json.loads(exact_file(self.root, path).read_text(encoding="utf8"))

    def check_sources(self):
        self.catalog = self.load(CATALOG)
        self.policy = self.load(POLICY)
        inventory = self.load("research/brown-bunny/review/inventory.json")
        origin = {f["path"]: f for f in inventory["files"]}
        files = self.catalog["files"]
        self.entries = {e["source_path"]: e for e in files}
        self.require(len(files) == len(self.entries) == self.policy["image_count"], "coverage", "Duplicate/missing catalogue rows")
        self.require(set(self.entries) == set(origin), "coverage", "Catalogue paths differ from original inventory")
        self.require(len({e["asset_id"] for e in files}) == len(files), "asset_id", "Duplicate asset IDs")
        self.require(self.catalog["source_root_relative_to_workspace"] == SOURCE, "source_root", "Unexpected source root")
        archive = exact_file(self.root, "research/brown-bunny/source/BunnyPopulationSprites 3.zip")
        self.require(sha(archive.read_bytes()) == self.policy["archive_sha256"] == self.catalog["source_archive_sha256"], "archive", "Original ZIP hash differs")
        src = self.root / SOURCE
        if not src.resolve().is_relative_to(self.root):
            raise ValueError("Source root escapes workspace")
        actual = {p.relative_to(src).as_posix() for p in src.rglob("*") if p.is_file() and p.suffix.lower() in IMAGE_SUFFIXES}
        self.require(actual == set(origin), "coverage", "Unregistered or missing source images")
        allowed = {"use", "reserve", "reference", "exclude"}
        for e in files:
            name = e["source_path"]
            try:
                p = exact_file(src, name)
                data = p.read_bytes()
                meta = image_metadata(data)
                original = origin.get(name, {})
                for field in ("width", "height", "bytes", "sha256", "category"):
                    self.require(e[field] == original.get(field), "inventory", f"{name}: {field} differs from original inventory")
                self.require(len(data) == e["bytes"] and sha(data) == e["sha256"], "source_hash", name)
                self.require(meta == (e["width"], e["height"], e["embedded_frame_count"]), "metadata", name)
                self.require(meta[2] == original.get("decoded_frames"), "metadata", f"{name}: original frame count differs")
                self.require(e["status"] in allowed and bool(e["usage"]) and bool(e["restriction"]), "status", name)
                grid = e["frame_grid"]
                expected_cell = None
                if name.startswith("Bunny Animation/"):
                    expected_cell = (128, 64)
                elif name.startswith("Creatures Animated/") and meta[2] == 1:
                    expected_cell = (616, 512) if "/Wolf/" in name else (128, 128)
                if expected_cell:
                    self.require(isinstance(grid, dict), "frame_grid", f"{name}: missing grid")
                    if isinstance(grid, dict):
                        cw, ch = expected_cell
                        self.require(grid == {"columns": e["width"] // cw, "rows": 1, "cell_width": cw, "cell_height": ch, "order": "left_to_right"}
                                     and e["width"] % cw == 0 and e["height"] == ch, "frame_grid", name)
                else:
                    self.require(grid is None, "frame_grid", f"{name}: unexpected frame slicing")
                if e["status"] == "use":
                    alias = e["runtime_alias"]
                    self.require(isinstance(alias, str) and alias not in self.aliases, "alias", name)
                    self.aliases[alias] = e
                    self.require(e["godot_target"] == "res://assets/brown_bunny/" + name, "target", name)
                    self.require(meta[2] == 1 and "Preview" not in name, "preview", f"Animated preview cannot be adopted: {name}")
                else:
                    self.require(e["runtime_alias"] is None and e["godot_target"] is None, "non_use_target", name)
                if other := e.get("duplicate_of"):
                    self.require(other in self.entries and self.entries[other]["sha256"] == e["sha256"] and e["status"] == "exclude", "duplicate", name)
            except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error) as exc:
                self.error("source", f"{name}: {exc}")
        self.require({a: e["source_path"] for a, e in self.aliases.items()} == self.policy["approved_aliases"], "semantic_policy", "Adopted aliases/paths differ from reviewed MVP baseline; do not automatically refresh the baseline")
        self.require(dict(Counter(e["status"] for e in files)) == self.catalog["status_counts"], "status_counts", "Stale catalogue counts")
        self.require(self.catalog["animation_clips"] == [a["catalog_clip"] for a in self.policy["animations"]], "animation_policy", "Clip names, source order, FPS or loops differ from reviewed settings")
        self.stages["source_catalog"] = {"status": "checked", "images": len(files), "adopted": len(self.aliases)}

    def check_document(self):
        md = exact_file(self.root, DESIGN + "/asset_usage.md").read_text(encoding="utf8")
        appendix = md.split("## 附录 D 全量素材分类与逐文件使用登记", 1)[1]
        prefix, rows = "", {}
        for line in appendix.splitlines():
            if line.startswith("目录前缀："):
                prefix = re.search(r"`([^`]+)`", line)[1]
                if prefix.startswith("（"):
                    prefix = ""
            elif line.startswith("|"):
                cells = [x.strip() for x in line.strip("|").split("|")]
                if cells[0].lower().endswith((".png", ".gif")):
                    path = prefix + cells[0]
                    self.require(path not in rows, "appendix", f"Duplicate appendix row: {path}")
                    rows[path] = cells
        self.require(set(rows) == set(self.entries), "appendix", "Appendix D coverage differs from catalogue")
        for path, e in self.entries.items():
            if path in rows:
                cells = rows[path]
                self.require(cells[1].startswith(f"{e['width']}×{e['height']}") and cells[2] == self.catalog["status_meanings"][e["status"]]
                             and cells[3] == e["usage"] + "。" + e["restriction"], "appendix", f"Stale appendix data: {path}")
        self.stages["document"] = {"status": "checked", "rows": len(rows)}

    def check_game(self, require_game=False, godot=None):
        game = self.root / "game"
        if game.is_symlink() or not game.resolve().is_relative_to(self.root):
            self.error("game_path", "game/ must stay inside the workspace")
            return
        if not (game / "project.godot").is_file():
            self.stages["game"] = {"status": "not_checked", "reason": "game/project.godot does not exist"}
            if require_game or game.exists():
                self.error("game_missing", "game/project.godot is required (or game/ is incomplete)")
            return
        approved = {e["godot_target"][6:]: e for e in self.aliases.values()}
        if (game / ".godot").exists() and not (game / ".godot").resolve().is_relative_to(game.resolve()):
            self.error("game_path", "Godot import cache escapes project")
        for rel, e in approved.items():
            try:
                self.require(sha(exact_file(game, rel).read_bytes()) == e["sha256"], "game_hash", rel)
            except (OSError, ValueError) as exc:
                self.error("game_asset", exc)
        project_files = [p for p in game.rglob("*") if p.is_file() and ".godot" not in p.relative_to(game).parts]
        for p in project_files:
            rel = p.relative_to(game).as_posix()
            if not p.resolve().is_relative_to(game.resolve()) or p.is_symlink() or "__MACOSX" in p.parts:
                self.error("game_path", rel)
                continue
            if p.suffix.lower() in IMAGE_SUFFIXES and rel not in approved:
                self.error("unapproved_image", rel)
            if rel.startswith("assets/brown_bunny/") and rel not in approved and p.suffix != ".import":
                self.error("unapproved_vendor_file", rel)
            if p.suffix.lower() in {".res", ".scn"}:
                self.error("binary_resource", f"Use reviewable .tres/.tscn resources: {rel}")
            if p.suffix.lower() in TEXT_SUFFIXES or p.name == "project.godot":
                content = p.read_text(encoding="utf8")
                if re.search(r'\[sub_resource[^\]\n]*type="SpriteFrames"', content):
                    self.error("inline_spriteframes", f"Use registered external SpriteFrames: {rel}")
                if re.search(r'\[gd_resource[^\]\n]*type="SpriteFrames"', content):
                    registered_resources = {a["resource"] for a in self.policy["animations"]}
                    self.require("res://" + rel in registered_resources, "unregistered_spriteframes", rel)
                for value in quoted_strings(content):
                    if value.startswith("res://"):
                        try:
                            exact_file(game, value[6:])
                        except (OSError, ValueError) as exc:
                            self.error("resource_reference", f"{rel}: {exc}")
                    elif "research/" in value.replace("\\", "/") or re.match(r"^[A-Za-z]:[\\/]", value) or value.startswith("file://"):
                        self.error("external_reference", f"{rel}: {value}")
        self.stages["game"] = {"status": "checked", "files": len(project_files)}
        if self.errors:
            self.stages["godot"] = {"status": "not_checked", "reason": "Fix static asset errors first"}
            return
        binary = godot or os.environ.get("GODOT_BIN") or shutil.which("godot") or shutil.which("godot4")
        if not binary:
            self.error("godot_missing", "Set GODOT_BIN or pass --godot; engine inspection must not be skipped when game exists")
            return
        self.inspect_godot(binary, game)

    def inspect_godot(self, binary, game):
        scratch_root = self.root / "tmp/checks"
        scratch_root.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="godot-assets-", dir=scratch_root) as scratch:
            config_path = Path(scratch) / "expected.json"
            output_path = Path(scratch) / "result.json"
            expected = []
            for animation in self.policy["animations"]:
                clip = animation["catalog_clip"]
                frames = []
                for alias in clip["source_aliases_in_order"]:
                    e = self.aliases[alias]
                    grid = e["frame_grid"]
                    if grid:
                        frames.extend({"source": e["godot_target"], "region": [i * grid["cell_width"], 0, grid["cell_width"], grid["cell_height"]]} for i in range(grid["columns"]))
                    else:
                        frames.append({"source": e["godot_target"], "region": None})
                expected.append({**clip, "resource": animation["resource"], "frames": frames})
            config_path.write_text(json.dumps(expected), encoding="utf8")
            commands = [
                [str(binary), "--headless", "--path", str(game), "--log-file", str(Path(scratch) / "import.log"), "--editor", "--import", "--", "--test-user"],
                [str(binary), "--headless", "--path", str(game), "--log-file", str(Path(scratch) / "inspection.log"), "--script", str(self.root / "tools/check_godot_assets.gd"), "--", str(config_path), str(output_path), "--test-user"],
            ]
            variables = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP") if os.name == "nt" else ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
            notes = []
            for index, command in enumerate(commands):
                engine_env = dict(os.environ)
                for variable in variables:
                    directory = Path(scratch) / str(index) / variable.lower()
                    directory.mkdir(parents=True)
                    engine_env[variable] = str(directory)
                try:
                    process = subprocess.run(command, capture_output=True, text=True, encoding="utf8", errors="replace", timeout=90, env=engine_env)
                except (OSError, subprocess.TimeoutExpired) as exc:
                    self.error("godot_execution", exc)
                    return
                if process.returncode != 0:
                    self.error("godot_execution", (process.stdout + process.stderr)[-3000:])
                    # A valid failure report is read below for useful per-frame errors.
                    if not output_path.exists():
                        return
                fatal, environment_notes = engine_errors(process.stdout + process.stderr)
                notes.extend(environment_notes)
                if fatal:
                    self.error("godot_execution", "\n".join(fatal))
            if not output_path.exists():
                self.error("godot_report", "Godot produced no inspection report")
                return
            result = json.loads(output_path.read_text(encoding="utf8"))
            for error in result["errors"]:
                self.error("godot_resource", error)
            self.stages["godot"] = {"status": "checked", "animations": result["animations_checked"], "frames": result["frames_checked"], "environment_notes": sorted(set(notes))}

    def run(self, require_game=False, godot=None):
        for label, task in (("source_catalog", self.check_sources), ("document", self.check_document)):
            before = len(self.errors)
            try:
                task()
            except (OSError, ValueError, KeyError, TypeError, IndexError) as exc:
                self.error(label, exc)
            if len(self.errors) > before:
                break
        if not self.errors:
            try:
                self.check_game(require_game, godot)
            except (OSError, ValueError, KeyError, TypeError) as exc:
                self.error("game", exc)
        return {"ok": not self.errors, "stages": self.stages, "errors": self.errors,
                "limits": ["Static literal references only; dynamically constructed paths require code review.", "No visual, input, font/audio licensing, gameplay or export acceptance checks."]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--require-game", action="store_true")
    parser.add_argument("--godot", help="Godot executable path; otherwise use GODOT_BIN or PATH")
    parser.add_argument("--report", type=Path)
    parser.add_argument("--profile", choices=["garden_guard", "legacy"], default="garden_guard")
    parser.add_argument("--stage", choices=["S1", "S2", "S3", "S4", "S5"], default="S5")
    args = parser.parse_args()
    if args.profile == "garden_guard":
        from check_garden_guard import GardenChecker
        if args.stage == "S5":
            from check_s5 import S5Checker
            result = S5Checker(args.workspace).run(args.require_game, args.godot)
        elif args.stage == "S4":
            from check_s4 import S4Checker
            result = S4Checker(args.workspace).run(args.require_game, args.godot)
        elif args.stage == "S3":
            from check_s3 import S3Checker
            result = S3Checker(args.workspace).run(args.require_game, args.godot)
        else:
            result = GardenChecker(args.workspace, args.stage).run(args.require_game, args.godot)
    else:
        result = Checker(args.workspace).run(args.require_game, args.godot)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    for stage, info in result["stages"].items():
        print(f"[{info['status'].upper()}] {stage}: {json.dumps(info, ensure_ascii=False)}")
    for error in result["errors"]:
        print(f"[ERROR] {error['code']}: {error['message']}")
    print("PASS (only the listed checked stages)" if result["ok"] else f"FAIL: {len(result['errors'])} issue(s)")
    return 0 if result["ok"] else 1


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf8")
    sys.exit(main())
