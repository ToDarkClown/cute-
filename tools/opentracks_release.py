"""OpenTracks policy shared by source checks, S5 and M14 release pipelines."""
import fnmatch
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
TERMS = "data/opentracks_terms.txt"
GATE = "scripts/garden_guard/audio_terms.gd"
POLICY = "tools/policy_garden_guard_opentracks.json"


def tracks():
    return json.loads((ROOT / POLICY).read_bytes())["tracks"]


def filters(preset, key):
    return [x.strip().lower() for group in re.findall(r'(?m)^' + key + r'="([^"]*)"', preset)
            for x in group.split(",") if x.strip()]


def main_preset(text):
    """Read the active Windows preset only: later blocks may not satisfy it."""
    match = re.search(r"(?ms)^\[preset\.0\]\s*$(.*?)(?=^\[|\Z)", text)
    return match[1] if match else ""


def selected_paths(preset):
    """Parse exactly the PackedStringArray actually used by Godot 4.x."""
    values = re.findall(r"(?m)^export_files\s*=\s*PackedStringArray\(([^\n]*)\)\s*$", preset)
    if len(values) != 1:
        raise ValueError("exact positive export_files list missing or ambiguous")
    rows = json.loads("[" + values[0] + "]")
    if (any(not isinstance(p, str) or not p.startswith("res://") or len(p) <= 6
            or any(c in p[6:] for c in "*?[]:\\") or any(c in ("", ".", "..") for c in p[6:].split("/"))
            for p in rows) or len(rows) != len({p.casefold() for p in rows})):
        raise ValueError("unsafe, duplicate or ambiguous export_files entry")
    return {p[6:] for p in rows}


def music_preset_errors(text, paths):
    preset = main_preset(text)
    modes = re.findall(r'(?m)^export_filter="([^"]+)"\s*$', preset)
    includes, excludes = filters(preset, "include_filter"), filters(preset, "exclude_filter")
    errors = []
    if TERMS not in includes or len(modes) != 1:
        errors.append("OpenTracks terms or resource export missing")
    if modes == ["resources"]:
        try:
            selected = selected_paths(preset)
            for name in sorted(paths | {GATE}):
                if name not in selected:
                    errors.append("OpenTracks resource not selected: " + name)
            if any(not p or any(c in p for c in "*?[]") for p in includes):
                errors.append("Positive preset must list individual raw files")
            if any(p.lower().endswith((".mp3", ".mp3str", ".import")) for p in includes):
                errors.append("OpenTracks raw music/import cannot be a loose include")
        except (ValueError, TypeError) as exc:
            errors.append("Invalid positive music export list: " + str(exc))
    elif modes != ["all_resources"]:
        errors.append("OpenTracks terms or resource export missing")
    for path in paths | {TERMS, GATE} | {p + ".import" for p in paths}:
        if any(fnmatch.fnmatchcase(path.lower(), pat) for pat in excludes):
            errors.append("OpenTracks export exclusion: " + path)
    return errors


def problems(manifest, required=False):
    errors = []
    policy = manifest.get("opentracks", {})
    if (policy.get("policy") != POLICY or policy.get("terms") != TERMS
            or policy.get("distribution") != "imported_bgm_with_terms"):
        errors.append("OpenTracks distribution policy mismatch")
    entries = {c["id"]: c for c in manifest["components"] if c["id"].startswith("opentracks-")}
    rows = tracks()
    paths = {t["file"].removeprefix("res://") for t in rows}
    if (not rows or len(rows) != len(paths) or len(rows) != len(entries)
            or set(entries) != {t["id"] for t in rows}):
        errors.append("OpenTracks registry mismatch")
    if (policy.get("license_text") not in [c["license_file"] for c in entries.values()]
            or not (ROOT / policy["license_text"]).is_file()
            or "音源利用ライセンス" not in (ROOT / policy["license_text"]).read_text("utf8")):
        errors.append("OpenTracks common license missing")
    preset = (GAME / "export_presets.cfg").read_text("utf8")
    errors.extend(music_preset_errors(preset, paths))
    terms = (GAME / TERMS).read_text("utf8") if (GAME / TERMS).is_file() else ""
    if (not all(x in terms for x in ("请遵守", "不得提取", "游戏以外", "经核实", "Do not extract"))
            or not (GAME / GATE).is_file()):
        errors.append("OpenTracks agreement missing")
    for host in ("scripts/garden_guard/app.gd", "scripts/garden_guard/m14/player.gd"):
        if GATE not in (GAME / host).read_text("utf8"):
            errors.append("Missing audio terms entry: " + host)
    for file in (GAME / "assets/audio/music").glob("*.mp3"):
        if file.relative_to(GAME).as_posix() not in paths:
            errors.append("Unregistered music: " + file.name)
    for t in rows:
        path = t["file"].removeprefix("res://")
        c = entries.get(t["id"], {})
        if (c.get("source") != t["source"] or c.get("optional_godot_imports") != ["game/" + path]
                or c.get("status") != "cleared" or "排除" in c.get("scope", "")):
            errors.append("OpenTracks license mismatch: " + path)
        file = GAME / path
        if not file.is_file():
            if required:
                errors.append("Missing licensed music: " + path)
        elif hashlib.sha256(file.read_bytes()).hexdigest() != t["sha256"]:
            errors.append("Music identity mismatch: " + path)
    return errors


def require_inputs():
    from license_registry import load_manifest
    errors = problems(load_manifest(), required=True)
    if errors:
        raise ValueError("\n".join(errors))


def audit_music(names, read, rows):
    """Godot 4.7.2 standard MP3 importer preserves the original stream in RSRC."""
    errors = []
    targets = set()
    for track in rows:
        path = track["file"].removeprefix("res://")
        side = path + ".import"
        if side not in names:
            errors.append("Missing music mapping: " + side)
            continue
        refs = re.findall(r'(?m)^path\s*=\s*"res://([^"]+)"', read(side).decode("utf8"))
        if (len(refs) != 1 or refs[0] not in names or refs[0] in targets
                or not refs[0].startswith(".godot/imported/" + Path(path).name + "-")
                or not refs[0].endswith(".mp3str")):
            errors.append("Invalid music target: " + path)
            continue
        targets.add(refs[0])
        stream = read(refs[0])
        source = (GAME / path).read_bytes()
        if (not stream.startswith(b"RSRC") or not source or source not in stream
                or hashlib.sha256(source).hexdigest() != track["sha256"]):
            errors.append("Wrong imported audio: " + path)
    for name in names:
        if name.lower().endswith(".mp3") or (name.lower().endswith(".mp3str") and name not in targets):
            errors.append("Loose or unregistered music: " + name)
    return errors


def check_pack(path, entries=None):
    from m14_pck_inventory import directory, extract
    if entries is None:
        entries = directory(path)
    def read(name):
        return extract(path, entries, name)
    errors = audit_music(entries, read, tracks())
    if TERMS not in entries or read(TERMS) != (GAME / TERMS).read_bytes():
        errors.append("Packed audio terms missing or changed")
    if not any(k in entries for k in (GATE, GATE + ".remap", GATE + "c")):
        errors.append("Packed audio agreement script missing")
    for f in path.parent.rglob("*"):
        if f.is_file() and f.suffix.lower() in (".mp3", ".mp3str"):
            errors.append("Loose soundtrack: " + str(f))
    if errors:
        raise ValueError("\n".join(errors))


def seed_smoke_receipt(profile):
    """Post-consent startup tests only. Require an isolated test profile."""
    profile = profile.resolve()
    if not profile.is_relative_to((ROOT / "tmp").resolve()) or profile.name != "GardenGuardS1":
        raise ValueError("Smoke test profile must be isolated")
    profile.mkdir(exist_ok=True)
    body = (GAME / TERMS).read_bytes().decode("utf8").strip()
    with (profile / "audio_terms.sha256").open("x", encoding="ascii") as receipt:
        receipt.write(hashlib.sha256(body.encode("utf8")).hexdigest())
