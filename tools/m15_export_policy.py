"""Positive, exact source preset for the normal game. No Godot, build, export or real profile.
The policy is derived once from the approved M14-C member list, never a directory walk
or a dependency on an old package on the developer's drive. The deployed media seal
is regenerated from ACTUAL current Godot imports (including raw payloads)."""
import argparse
import json
from pathlib import Path, PurePosixPath
import re

from m14_deployment_stamp import media_bytes
from m14_pck_inventory import forbidden
from m14_resources import GAME, ROOT, h
import m16_player_delta as m16
import m16r_player_delta as m16r

LIST = ROOT / "tools/policy_m15_player_inputs.txt"
PRESET = GAME / "export_presets.cfg"
SCENE = "scenes/garden_guard/campaign.tscn"
STAMP = "scripts/garden_guard/player_media_stamp.gd"
MEDIA = "data/campaign/player_media.bin"
RAW = {".json", ".bin", ".txt", ".md"}
RESOURCE = {".png",".svg",".wav",".mp3",".otf",".tres",".gd",".gdshader",".tscn",".gdextension"}
M19R_WEBP = {"assets/garden_guard/m19r_album/"+x+".webp" for x in ("open_album","botanical_seal","closed_album")}
from m21_player_delta import HONOR as M21_HONOR_WEBP
AUX = {".import",".uid",".dll"}
# Must never be an installed asset or a developer's real profile.
BLOCK = {"scenes/garden_guard/app.tscn","scenes/garden_guard/m14_candidate.tscn"}
RE_REQUIRED = {"data/opentracks_terms.txt", "scripts/garden_guard/audio_terms.gd",
               "scripts/garden_guard/campaign.gd", SCENE, MEDIA, STAMP}

def split(files):
    if len(files) != len({name.casefold() for name in files}) or files != sorted(files):
        raise ValueError("Unsorted or duplicate runtime allowlist")
    resource, raw = [], []
    for name in files:
        path = PurePosixPath(name)
        if (path.is_absolute() or path.as_posix() != name or not path.parts or
                ".." in path.parts or forbidden(name) or name in BLOCK or
                re.search(r'[,;:*?"<>|\\\x00-\x1f]', name) or "[" in name or "]" in name or name.startswith(".")):
            raise ValueError("Unsafe player input: " + name)
        if path.suffix in RAW:
            raw.append(name)
        elif path.suffix in RESOURCE or (path.suffix==".webp" and (name in M19R_WEBP or name==M21_HONOR_WEBP)):
            resource.append("res://" + name)
        elif path.suffix not in AUX:
            raise ValueError("Unclassified player input: " + name)
    if not RE_REQUIRED.issubset(files):
        raise ValueError("Missing normal player entry, terms or actual seal")
    return resource,raw

def source_rows():
    name_list = LIST.read_text("utf8").splitlines()
    return name_list, *split(name_list)

def media_seal():
    raw, media, items, _ = media_bytes(GAME)
    m16.verify_media(media,items)
    stamp = ('extends RefCounted\n## Positive current Windows importer-output seal. Generated offline.\n'
             f'const SIZE := {len(raw)}\nconst SHA := "{h(raw)}"\n').encode()
    return raw, stamp, len(media), len(items)

def source_preset(old, resource, raw):
    # Godot enumerates the listed resources (NOT every resource under res://).
    # Non-imported files are individually named because FileAccess expects them raw.
    files = "export_files=PackedStringArray(" + ", ".join(json.dumps(x,ensure_ascii=False) for x in resource) + ")"
    text = re.sub(r'(?m)^export_files=.*\n?', '', old)
    text, n = re.subn(r'(?m)^export_filter=.*$', lambda _: 'export_filter="resources"\n'+files,text)
    if n!=1: raise ValueError("Unexpected preset count")
    text,n=re.subn(r'(?m)^include_filter=.*$', lambda _: 'include_filter="'+",".join(raw)+'"',text)
    if n!=1: raise ValueError("Unexpected include filter count")
    text,n=re.subn(r'(?m)^exclude_filter=.*$',lambda _: 'exclude_filter="tests/*,scripts/garden_guard/m13/*,data/m13/*,scenes/garden_guard/app.tscn,scenes/garden_guard/m14_candidate.tscn,assets/garden_guard/s5_fruit_kit/result_blank.png"',text)
    if n!=1: raise ValueError("Unexpected exclude filter count")
    text = re.sub(r'(?m)^custom_template/(debug|release)="[^"]*"$',r'custom_template/\1=""',text)
    text = re.sub(r'(?m)^export_path="[^"]*"$','export_path="../builds/formal/GardenGuard.exe"',text)
    return text

def update(path, expected, write):
    if path.is_file() and path.read_bytes()==expected:
        return
    if not write:
        raise ValueError("Out of date: "+str(path))
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_bytes(expected)

def verify(write=False):
    files=m16.current_names()
    resource,raw=split(files)
    manifest,stamp,logical,packed=media_seal()
    update(GAME/MEDIA,manifest,write);update(GAME/STAMP,stamp,write)
    for name in files:
        if not (GAME/name).is_file():raise ValueError("Missing player input: "+name)
    # No production literal may accidentally pull a reviewed-out scene or a
    # new script outside the allowlist through ordinary Godot dependency export.
    allowed=set(files)
    for name in files:
        if PurePosixPath(name).suffix not in {".gd",".gdshader",".tscn",".tres"}:
            continue
        code=(GAME/name).read_text("utf8")
        for path in re.findall(r"[\"']res://([^\"']+?\.(?:gd|gdshader|tscn|tres))[\"']",code):
            if path in allowed:
                continue
            raise ValueError(f"Unregistered literal code dependency {name} -> {path}")
    from m20_player_delta import strict_literals
    formal_edges=strict_literals(GAME,files)
    old=PRESET.read_bytes()
    expected=source_preset(old.decode("utf-8-sig").replace("\r\n","\n"),resource,raw).encode()
    update(PRESET,expected,write)
    return dict(files=len(files),resources=len(resource),raw=len(raw),literal_resource_edges=formal_edges,imported_logical=logical,
                actual_media_targets=packed,media_sha256=h(manifest),preset_sha256=h(expected),
                policy_sha256=h(LIST.read_bytes()),m16_policy_sha256=h((ROOT/m16.POLICY).read_bytes()) if m16.active() else None,m16r_policy_sha256=h((ROOT/m16r.POLICY).read_bytes()) if m16r.active() else None)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write",action="store_true",help="regenerate only the explicit project preset and actual import seal")
    print(json.dumps(verify(parser.parse_args().write),indent=2))
