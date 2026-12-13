"""S7-5B: deterministic transparent-sprite packaging for bramble_caller / lantern_warden.
Run from the game repo: python -X utf8 tools/build_s75b_autumn_forest.py
Requires the original ImageGen masters in design/garden-guard/s7-5b, ffmpeg, Pillow.
No game logic, import cache, save data or registry writes here.
"""
from hashlib import sha256
from pathlib import Path
import json
import subprocess

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "design/garden-guard/s7-5b"
DEST = ROOT / "game/assets/garden_guard_s7_5b"
PAIR = {"g150": ("bramble_caller", "荆篱召集者", "吹号角召集"),
        "g200": ("lantern_warden", "萤灯伏壳", "张壳露出发光腹部")}


def inspect(path):
    with Image.open(path) as img:
        img.verify()
    with Image.open(path) as img:
        assert img.mode == "RGBA"
        solid = img.getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
        return {"size": img.size, "solid": solid, "extents": img.getbbox(),
                "sha256": sha256(path.read_bytes()).hexdigest()}


def export(code):
    boss, label, active = PAIR[code]
    src = SOURCE / code
    dst = DEST / code
    dst.mkdir(parents=True, exist_ok=True)
    report = {"id": boss, "name": label, "level": code.upper(), "art_source": "host_image",
              "origin": "OpenAI ImageGen 原创；idle 原稿、cast 以同一 idle 为参考生成。无外部素材。",
              "package": "FFmpeg 9.0.1: premultiplied RGBA area downsample and transparent padding",
              "orientation": "left", "canvas": [512,384], "foot": [256,364],
              "display": [112,84], "screen_rect": [-56,-79.625,112,84], "states": []}
    for frame in ("idle", "cast"):
        master = src / (frame + ".master.png")
        output = dst / (frame + ".png")
        orig = inspect(master)
        sw, sh = orig["size"]
        # Use a common magnification for each pair, not a per-pose tight crop.
        scale = 494 / (1500 if code == "g150" else 1508)
        w, h = round(sw * scale), round(sh * scale)
        l = round(256 - w/2)
        t = round(364 - orig["solid"][3] * h/sh)
        assert min(l, t, 512-l-w, 384-t-h) >= 4, (orig, t, h)
        filters = ("format=gbrap16le,premultiply=inplace=1,"
                   f"scale={w}:{h}:flags=area,unpremultiply=inplace=1,"
                   f"format=rgba,pad=512:384:{l}:{t}:color=black@0")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-nostdin", "-y", "-i", str(master),
                        "-vf", filters, "-frames:v", "1", "-update", "1", str(output)], check=True)
        packed = inspect(output)
        x1, y1, x2, y2 = packed["extents"]
        assert packed["size"] == (512,384) and 4 <= x1 < x2 <= 508 and 4 <= y1 < y2 <= 380
        assert abs(packed["solid"][3] - 364) <= 1
        report["states"].append({"pose": frame, "meaning": active if frame == "cast" else "常态",
                                 "original": master.name, "master_qa": orig, "runtime_qa": packed,
                                 "path": "res://" + output.relative_to(ROOT / "game").as_posix()})
        print(code, frame, orig["size"], packed["solid"], packed["sha256"], flush=True)
    (src/"art.json").write_text(json.dumps(report, ensure_ascii=False, indent=2)+"\n", encoding="utf8")
    # 1:1 reference for inspection at actual display scale. Not a runtime asset.
    subprocess.run(["ffmpeg", "-loglevel", "error", "-nostdin", "-y", "-i", str(dst/"idle.png"),
                    "-i", str(dst/"cast.png"), "-filter_complex",
                    "[0:v][1:v]hstack,format=gbrap16le,premultiply=inplace=1,scale=224:84:flags=area,"
                    "unpremultiply=inplace=1,format=rgba", "-frames:v", "1", "-update", "1",
                    str(src/"display.png")], check=True)


if __name__ == "__main__":
    for entry in PAIR:
        export(entry)

