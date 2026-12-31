"""生成《素材总登记表》与机器可读索引（只读素材，不改动任何素材文件）。

用法：
    python -X utf8 tools/build_asset_registry.py            # 生成文档
    python -X utf8 tools/build_asset_registry.py --check    # 只校验，有未登记素材时非零退出

判定口径见生成文档「一、口径」章节。
"""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
import re
import struct
import sys
from collections import Counter, defaultdict
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "game" / "assets"
DOC_OUT = ROOT / "design" / "garden-guard" / "素材总登记表.md"
JSON_OUT = ROOT / "design" / "garden-guard" / "asset_registry.json"

SKIP_SUFFIX = {".import", ".uid"}
TEXT_SUFFIX = {".gd", ".tscn", ".tres", ".godot", ".gdshader", ".json", ".cfg"}
# 这些文件只是素材清单本身，不能作为“被引用”的证据
SELF_REFERENTIAL = {
    "game/data/art_library.json",
    "game/data/s8_cute_ui.json",
}
# 生成脚本与临时目录不算“被引用”
SKIP_PREFIX = ("game/tools/", "game/tmp/", "game/.godot/")

KIND = {
    "png": "位图", "jpg": "位图", "jpeg": "位图", "webp": "位图", "bmp": "位图",
    "svg": "矢量图",
    "tres": "动画/资源",
    "wav": "音频", "mp3": "音频", "ogg": "音频",
    "otf": "字体", "ttf": "字体",
    "gdshader": "着色器",
    "json": "数据",
    "txt": "许可/说明", "md": "许可/说明",
    "tscn": "场景",
}
NON_ASSET_KINDS = {"许可/说明", "数据", "场景", "着色器"}
# policy 之外的登记来源（字体、音频等按文档登记，不在 policy 体系内）
EXTRA_SOURCES = {
    "fonts": "`素材调用与登记规范.md` §8（Noto Sans CJK SC / OFL，随包附许可原文）",
    "audio": "`素材调用与登记规范.md` §8、`tools/prepare_audio.py`（原创程序作曲，按音效名登记）",
}

STATUS_USED = "使用中"
STATUS_MAPPED = "使用中·映射表"
STATUS_USED_ALIAS = "使用中·别名"
STATUS_USED_AUDIO = "使用中·音频名"
STATUS_UNUSED = "未使用"
STATUS_NON_ASSET = "非素材"

PATH_RE = re.compile(r"res://assets/[^\"'`,)\n]+")


BUILD_REL = "garden_guard/s5_fruit_kit/result_blank.png"
BUILD_SHA = "f8ad057495f792bdb61315f4b2cd887b055feb075a50fd28e7ed9646dcddc682"
STATUS_BUILD = "\u4ec5\u5236\u4f5c\u8f93\u5165"

def confirmed_build_input(root: Path, rel: str) -> bool:
    """Not a wildcard exemption. Require origin approval, exact content, recipe and exclusion."""
    if rel != BUILD_REL:
        return False
    target = "assets/" + rel
    try:
        if hashlib.sha256((root/"game"/target).read_bytes()).hexdigest() != BUILD_SHA:
            return False
        recipe = ast.parse((root/"tools/build_s7_lobby_art.py").read_text("utf-8-sig"))
        expected_read = ast.dump(ast.parse(f'read(ASSETS / "{rel}")', mode="eval").body)
        funcs = [n for n in recipe.body if isinstance(n, ast.FunctionDef) and n.name == "cabinet"]
        if len(funcs) != 1 or not any(ast.dump(n) == expected_read for n in ast.walk(funcs[0]) if isinstance(n, ast.Call)):
            return False
        if not any(isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == "cabinet" and
                   n.args and isinstance(n.args[0], ast.Constant) and n.args[0].value == "fruit" for n in ast.walk(recipe)):
            return False
        approval = json.loads((root/"tools/policy_garden_guard_s5_cabinet_art.json").read_bytes())
        if approval["approval"]["status"] != "approved" or not any(
            row["file"] == "result_blank.png" and row["sha256"] == BUILD_SHA and row["use"] == "reference"
            for row in approval["kits"]["fruit"]["images"]):
            return False
        lobby = json.loads((root/"tools/policy_garden_guard_s7_lobby.json").read_bytes())
        if not any(row["id"] == "s7_lobby_play_fruit" and
                   any(src["path"] == "game/" + target and src["sha256"] == BUILD_SHA for src in row["sources"])
                   for row in lobby["images"]):
            return False
        preset = (root/"game/export_presets.cfg").read_text("utf-8-sig")
        excluded = re.findall(r'^exclude_filter="([^"]*)"', preset, re.M)
        return bool(excluded) and all(target in line.split(",") for line in excluded) and '"res://' + target + '"' not in preset
    except (OSError, SyntaxError, ValueError, TypeError, KeyError):
        return False

def png_size(path: Path):
    try:
        with path.open("rb") as fh:
            head = fh.read(24)
        if head[:8] != b"\x89PNG\r\n\x1a\n":
            return None
        return struct.unpack(">II", head[16:24])
    except Exception:
        return None


def inventory():
    out = []
    for p in sorted(ASSETS.rglob("*")):
        if not p.is_file() or p.suffix.lower() in SKIP_SUFFIX:
            continue
        rel = p.relative_to(ASSETS).as_posix()
        parent = rel.rsplit("/", 1)[0] if "/" in rel else "(根)"
        group = parent.split("/")[0] if "/" in parent else parent
        ext = p.suffix.lower().lstrip(".")
        item = {
            "rel": rel,
            "res": "res://assets/" + rel,
            "ext": ext,
            "kind": KIND.get(ext, ext or "未知"),
            "size": p.stat().st_size,
            "group": group,
            "parent": parent,
            "w": None, "h": None,
        }
        if ext == "png":
            size = png_size(p)
            if size:
                item["w"], item["h"] = size
        elif ext == "webp":
            from m19r_player_delta import webp_shape
            item["w"], item["h"] = webp_shape(p)[0]
        out.append(item)
    return out


def build_refs():
    refs: dict[str, list] = defaultdict(list)
    for p in sorted((ROOT / "game").rglob("*")):
        if not p.is_file() or p.suffix.lower() not in TEXT_SUFFIX:
            continue
        rel = p.relative_to(ROOT).as_posix()
        if rel.startswith(SKIP_PREFIX) or rel in SELF_REFERENTIAL:
            continue
        try:
            text = p.read_text(encoding="utf-8", errors="ignore")
        except Exception:
            continue
        for lineno, line in enumerate(text.splitlines(), 1):
            for m in PATH_RE.finditer(line):
                raw = m.group(0).rstrip("\\")
                if "," in raw and not Path(raw).suffix:
                    raw = raw.split(",")[0]
                refs[raw].append((rel, lineno, line.strip()[:120]))
    return refs


def alias_map():
    pairs: dict[str, list[str]] = defaultdict(list)
    lib = json.loads((ROOT / "game/data/art_library.json").read_text(encoding="utf-8"))
    cute = json.loads((ROOT / "game/data/s8_cute_ui.json").read_text(encoding="utf-8"))
    for k, v in cute.items():
        tex = v.get("texture") if isinstance(v, dict) else v
        if isinstance(tex, str) and tex.startswith("res://assets/"):
            pairs[tex.rstrip("\\")].append(k)

    def walk(node, prefix=""):
        if isinstance(node, str):
            if node.startswith("res://assets/"):
                pairs[node.rstrip("\\")].append(prefix)
        elif isinstance(node, dict):
            for k, v in node.items():
                walk(v, f"{prefix}.{k}" if prefix else str(k))
        elif isinstance(node, list):
            for i, v in enumerate(node):
                walk(v, f"{prefix}[{i}]")

    walk(lib)
    # Mirror m18_abstract_skins.gd's ID-based PNG loader. Do not count
    # unlisted directories, drafts, or unsupported variants as references.
    catalog = ROOT / "game/data/m18_fun_shop.json"
    if catalog.is_file():
        data = json.loads(catalog.read_text(encoding="utf-8"))
        evolution = ROOT / "tools/policy_garden_guard_m18_evolution.json"
        routes = json.loads(evolution.read_text(encoding="utf-8"))["routes"]
        for item in data["items"]:
            key = item["id"]
            kind = item.get("asset_kind")
            if kind == "actor_skin":
                folder = f"skins/{key}"
                names = ["thumb", "battle"]
                if item["targets"][0] in {"bigmouth", "claude", "healer", "longneck",
                                          "fog", "mushroom", "bell", "deepseek"}:
                    names.append("life")
                    for route in routes.get(item["targets"][0], []):
                        names.extend([f"evo_{route}_1", f"evo_{route}_2"])
            elif kind == "scene_seed":
                folder, names = f"scenes/{key}", ["thumb", "daikon", "leafy", "edamame"]
            elif kind in ("scene_home", "scene_prop"):
                folder, names = f"scenes/{key}", ["thumb", "default"]
                if item["targets"][0] in ("scene_home", "scene_basket", "scene_cart"):
                    names.append("damaged")
            else:
                folder, names = "icons", [key]
            for name in names:
                pairs[f"res://assets/garden_guard_m18_shop/{folder}/{name}.png"].append(key)
    from m21_player_delta import active as m21_active, historical_art as m21_sources
    if m21_active(ROOT):
        derived, _trusted = m21_sources(ROOT)
        for output, original in derived.items():
            original_id = pairs["res://"+original]
            if not original_id:
                raise ValueError("Unregistered M21 dynamic SKU input: "+original)
            pairs["res://"+output].extend(original_id)
    return pairs


def build_code_text():
    parts = []
    for p in sorted((ROOT / "game").rglob("*")):
        if not p.is_file() or p.suffix.lower() not in TEXT_SUFFIX:
            continue
        rel = p.relative_to(ROOT).as_posix()
        if rel in SELF_REFERENTIAL or rel.startswith(SKIP_PREFIX):
            continue
        parts.append(p.read_text(encoding="utf-8", errors="ignore"))
    return "\n".join(parts)


def policy_ledger():
    rows = []
    for p in sorted((ROOT / "tools").glob("policy_*.json")) + [ROOT / "tools/asset_policy.json"]:
        if not p.is_file():
            continue
        text = p.read_text(encoding="utf-8", errors="ignore")
        try:
            data = json.loads(text)
        except Exception:
            data = {}
        top = list(data.keys()) if isinstance(data, dict) else []
        count = text.count('"sha256"') or text.count('"file"')
        prov = ""
        lic = ""
        if isinstance(data, dict):
            prov = str(data.get("provenance") or data.get("approval") or "")[:70]
            lic = str(data.get("license") or data.get("source_license") or "")[:40]
        rows.append({
            "file": p.relative_to(ROOT).as_posix(),
            "count": count,
            "top": top,
            "provenance": prov,
            "license": lic,
            "text": text,
        })
    return rows


def build_doc_index():
    """文件名 -> 提到它的生成脚本 / 文档，用于给「旧台账未逐项登记」的文件找回登记依据。"""
    idx: dict[str, list[str]] = defaultdict(list)
    targets = []
    targets += sorted((ROOT / "tools").glob("*.py"))
    targets += sorted((ROOT / "game/tools").glob("*.gd"))
    targets += sorted((ROOT / "design/garden-guard").glob("*.md"))
    targets += sorted((ROOT / "licenses").glob("*"))
    targets += sorted((ROOT / "docs").glob("*.md"))
    name_re = re.compile(r"[A-Za-z0-9_.\-]+\.(?:png|svg|wav|mp3|otf|tres|json)")
    for p in targets:
        if not p.is_file() or p.suffix.lower() not in {".py", ".md", ".txt", ".gd"}:
            continue
        if p == DOC_OUT:
            continue
        try:
            text = p.read_text(encoding="utf-8", errors="ignore")
        except Exception:
            continue
        label = p.relative_to(ROOT).as_posix()
        for m in name_re.finditer(text):
            idx[m.group(0)].append(label)
    return idx


def fmt_size(n: int) -> str:
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return f"{n:.0f} {unit}" if unit == "B" else f"{n:.1f} {unit}"
        n /= 1024.0
    return f"{n:.1f} GB"


def ref_cell(where, limit=2):
    if not where:
        return "—"
    shown = []
    for src, line in where[:limit]:
        short = src.replace("game/scripts/garden_guard/", "").replace("game/data/", "").replace("game/", "")
        shown.append(f"`{short}:{line}`")
    extra = f" +{len(where) - limit}" if len(where) > limit else ""
    return "、".join(shown) + extra


# These tracks are selected by length and mode in Slotsounds.train_track.
# A path/token search alone misses the formatted name: "train/" + "%s_%02d".
FRUIT_TRAIN_TRACK = re.compile(r"^audio/s5/fruit_machine_v3/train/(?:super_24|train_(?:0[2-9]|1[0-9]|2[0-4]))\.wav$")


UNUSED_HINTS = [
    (re.compile(r"^garden_guard/frontline_scarecrow/(attack|death)\.png$"), "用户指定保留的初版前哨序列帧；不默认加载，不视为待删资源"),
    (re.compile(r"fonts/.*\.txt$"), "字体许可原文"),
    (re.compile(r"^garden_guard/s5_fruit_kit/(?:a|b|p)\d"), "水果机原包符号/面板切片，已被 s5_reel_kit 与程序绘制取代"),
    (re.compile(r"^garden_guard/s5_fruit_kit/"), "水果机原包切片，运行时只用 s5_slot_view.gd 的 14 张外壳件"),
    (re.compile(r"^garden_guard_s5_typing/(body|head|eyes|left_|right_)"), "旧版拼装兔身体部件，已被 slender_* 系列取代"),
    (re.compile(r"^brown_bunny/Farming/bambooPlanter\.png$"), "原包木槽图，已被 field_default.svg 取代"),
    (re.compile(r"camp/meal_root_bun\.svg$"), "旧餐食图，已被 s5_root_bun policy 登记的修正版取代"),
]


def hint_for(rel: str) -> str:
    for rx, text in UNUSED_HINTS:
        if rx.search(rel):
            return text
    return "代码、数据与动画资源均未引用"


def main():
    check_only = "--check" in sys.argv

    if not confirmed_build_input(ROOT, BUILD_REL):
        print("M20 verified build input missing or ineligible: " + BUILD_REL, file=sys.stderr)
        return 1
    files = inventory()
    refs = build_refs()
    aliases = alias_map()
    code_text = build_code_text()
    code_tokens = set(re.findall(r"[A-Za-z_][A-Za-z0-9_]*", code_text))
    policies = policy_ledger()

    for f in files:
        direct = refs.get(f["res"], [])
        al = aliases.get(f["res"], [])
        used_alias = [a for a in al if a.split(".")[-1] in code_tokens]
        if f["kind"] in NON_ASSET_KINDS:
            f["status"] = STATUS_NON_ASSET
        elif f["rel"] == BUILD_REL:
            f["status"] = STATUS_BUILD if not direct and not al else STATUS_UNUSED
        elif direct:
            f["status"] = STATUS_USED
        elif al:
            f["status"] = STATUS_MAPPED
        elif used_alias:
            f["status"] = STATUS_USED_ALIAS
        elif FRUIT_TRAIN_TRACK.fullmatch(f["rel"]) and "train_track" in code_tokens:
            f["status"] = STATUS_USED_AUDIO
        elif f["ext"] == "wav":
            stem = Path(f["rel"]).stem
            # audio_service.gd 会按 "s5_" 前缀拼 s5/ 子目录，两种写法都要认
            keys = {stem, "s5_" + stem, stem[3:] if stem.startswith("s5_") else stem}
            f["status"] = STATUS_USED_AUDIO if keys & code_tokens else STATUS_UNUSED
        else:
            f["status"] = STATUS_UNUSED
        f["refs"] = [[s, ln] for s, ln, _ in direct[:6]]
        f["ref_count"] = len(direct)
        f["aliases"] = al[:4]
        f["consumers"] = sorted({s for s, _ln, _sn in direct})

    asset_files = [f for f in files if f["kind"] not in NON_ASSET_KINDS]
    used = [f for f in asset_files if f["status"].startswith("使用中")]
    unused = [f for f in asset_files if f["status"] == STATUS_UNUSED]
    non_asset = [f for f in files if f["status"] == STATUS_NON_ASSET]
    builds = [f for f in asset_files if f["status"] == STATUS_BUILD]
    total_bytes = sum(f["size"] for f in files)

    # 目录 -> policy
    known_dirs = sorted({f["group"] for f in files})
    dir_policy = defaultdict(list)
    for row in policies:
        stem = Path(row["file"]).stem
        for d in known_dirs:
            if d == "(根)":
                continue
            # 目录名必须带分隔符命中，避免 garden_guard 误吃 garden_guard_s5_*
            in_text = f"{d}/" in row["text"]
            in_stem = stem.endswith(d) or stem.endswith("_" + d)
            if in_text or in_stem:
                dir_policy[d].append(row)


    # 未登记（无任何 policy 覆盖的目录或文件）
    covered_groups = set(dir_policy.keys())

    if check_only:
        print(f"文件 {len(files)}；素材 {len(asset_files)}；使用中 {len(used)}；未使用 {len(unused)}")
        orphans = sorted(set(known_dirs) - covered_groups - set(EXTRA_SOURCES))
        print("未被任何 policy 或文档登记覆盖的目录：", ", ".join(orphans) or "无")
        print(f"Verified art-build-only inputs: {len(builds)}")
        return 0 if not unused and len(builds) == 1 else 1

    by_group = defaultdict(list)
    for f in files:
        by_group[f["group"]].append(f)

    L = []
    add = L.append
    add("# 素材总登记表（统一版）")
    add("")
    add(f"生成日期：{date.today().isoformat()}　生成脚本：`tools/build_asset_registry.py`　机器可读索引：`design/garden-guard/asset_registry.json`")
    add("")
    add("本表是全项目素材的唯一总账。此前素材登记分散在 30 余份 `tools/policy_*.json`、"
        "`game/data/art_library.json`、`game/data/s8_cute_ui.json` 以及各阶段《素材制作与调用手册》中，"
        "彼此口径不同、覆盖面不同，无法回答「某个文件到底有没有在用」。本表以磁盘上的实际文件为基准重建，"
        "逐文件给出素材地址、种类、引用位置与使用状态，并把**未使用素材单独列出**。")
    add("")
    add("> 本表只做登记，不移动、不重命名、不删除任何素材文件；素材内容的增删仍走各阶段流程。")
    add("")
    add("## 一、口径")
    add("")
    add("| 项目 | 定义 |")
    add("| --- | --- |")
    add("| 统计范围 | `game/assets/` 下全部文件，排除 Godot 生成的 `.import` 与 `.uid` |")
    add("| 素材地址 | `res://assets/…` 运行时路径 |")
    add("| 素材种类 | 位图 / 矢量图 / 动画资源 / 音频 / 字体 / 着色器 / 数据 / 许可说明 |")
    add("| 使用中（直接引用） | `game/scripts`、`game/scenes`、`game/data`、`game/tests`、`game/project.godot`、`.tres` 内出现该 `res://` 路径 |")
    add("| 使用中·映射表 | 由 `game/data/art_library.json`、`game/data/s8_cute_ui.json` 或 `game/data/m18_fun_shop.json` 中的 ID 解析，包含按商品槽位拼接的 PNG 路径 |")
    add("| 使用中·音频名 | 按名称拼接路径的 wav，例如公用音效表及 `s5_slot_sounds.gd::train_track` 按档位加载的 24 段派奖音轨 |")
    add("| 未使用 | 三种都不成立：代码、数据、映射表、动画资源均无引用 |")
    add("| 非素材 | 许可原文、纯数据文件等，不计入素材总数与使用率 |")
    add("")
    add("## 二、总体")
    add("")
    add("| 指标 | 数值 |")
    add("| --- | --- |")
    add(f"| 文件总数 | {len(files)} |")
    add(f"| 素材数（不含许可/数据） | {len(asset_files)} |")
    mapped = [f for f in asset_files if f["status"] == STATUS_MAPPED]
    audio_named = [f for f in asset_files if f["status"] == STATUS_USED_AUDIO]
    add(f"| 使用中（合计） | {len(used)}（{len(used)/max(1,len(asset_files))*100:.1f}%） |")
    add(f"| └ 直接引用 | {len(used) - len(mapped) - len(audio_named)} |")
    add(f"| └ 运行时映射表 | {len(mapped)} |")
    add(f"| └ 音频名加载 | {len(audio_named)} |")
    add(f"| 未使用 | {len(unused)}（{len(unused)/max(1,len(asset_files))*100:.1f}%） |")
    add(f"| {STATUS_BUILD} | {len(builds)} |")
    add(f"| 非素材文件 | {len(non_asset)} |")
    add(f"| 磁盘占用 | {fmt_size(total_bytes)} |")
    add("")
    kinds = Counter(f["kind"] for f in files)
    add("| 种类 | 数量 | 使用中 | 未使用 |")
    add("| --- | --- | --- | --- |")
    for k, n in kinds.most_common():
        ku = sum(1 for f in used if f["kind"] == k)
        kn = sum(1 for f in unused if f["kind"] == k)
        add(f"| {k} | {n} | {ku} | {kn} |")
    add("")
    add("## 三、目录总览")
    add("")
    add("「登记来源」列出覆盖该目录的旧登记文件；同一文件可能被多份 policy 重复覆盖，这是旧的分散登记方式，新表不再重复。")
    add("")
    add("| 目录 | 文件数 | 使用中 | 未使用 | 非素材 | 体积 | 登记来源 |")
    add("| --- | --- | --- | --- | --- | --- | --- |")
    for g in sorted(by_group, key=lambda x: (-len(by_group[x]), x)):
        fs = by_group[g]
        ga = [f for f in fs if f["kind"] not in NON_ASSET_KINDS]
        gu = sum(1 for f in ga if f["status"].startswith("使用中"))
        gn = sum(1 for f in ga if f["status"] == STATUS_UNUSED)
        gx = len(fs) - len(ga)
        src = "、".join(f"`{r['file'].replace('tools/','')}`" for r in dir_policy.get(g, [])[:3])
        if len(dir_policy.get(g, [])) > 3:
            src += f" 等 {len(dir_policy[g])} 份"
        if g in EXTRA_SOURCES:
            src = (src + "；" if src else "") + EXTRA_SOURCES[g]
        add(f"| `{g}` | {len(fs)} | {gu} | {gn} | {gx} | {fmt_size(sum(f['size'] for f in fs))} | {src or '**无**'} |")
    add("")
    add("## 四、旧台账未逐项登记的素材")
    add("")
    policy_text = "\n".join(r["text"] for r in policies)
    doc_index = build_doc_index()
    unnamed = [f for f in asset_files if Path(f["rel"]).name not in policy_text]
    add(f"共 {len(unnamed)} 项：它们在磁盘上存在，但在 35 份旧 `policy_*.json` 里找不到自己的文件名。"
        "本轮已全部补进本表；「现登记依据」给出能追溯来源的生成脚本、文档或许可文件，空的表示此前没有任何登记，"
        "只能按所在目录的来源推断。")
    add("")
    by_parent_un = defaultdict(list)
    for f in unnamed:
        by_parent_un[f["parent"]].append(f)
    for parent in sorted(by_parent_un, key=lambda x: (-len(by_parent_un[x]), x)):
        rows = by_parent_un[parent]
        add(f"### `{parent}`（{len(rows)} 项）")
        add("")
        add("| 文件 | 种类 | 状态 | 现登记依据 |")
        add("| --- | --- | --- | --- |")
        for f in sorted(rows, key=lambda x: x["rel"]):
            picks = list(dict.fromkeys(doc_index.get(Path(f["rel"]).name, [])))[:2]
            basis = "、".join(f"`{b.replace('design/garden-guard/', '')}`" for b in picks)
            add(f"| `{Path(f['rel']).name}` | {f['kind']} | {f['status']} | {basis or '—'} |")
        add("")

    add("## 五、未使用素材专项清单")
    add("")
    add(f"共 {len(unused)} 项。这些文件仍在磁盘上，**本轮未做任何改动或删除**；标注仅供后续决定「接线 / 归档 / 清理」。")
    add("")
    by_parent = defaultdict(list)
    for f in unused:
        by_parent[f["parent"]].append(f)
    for parent in sorted(by_parent, key=lambda x: (-len(by_parent[x]), x)):
        rows = by_parent[parent]
        add(f"### `{parent}`（{len(rows)} 项）")
        add("")
        add("| 文件 | 种类 | 大小 | 推断原因 |")
        add("| --- | --- | --- | --- |")
        for f in rows:
            add(f"| `{f['rel'].rsplit('/', 1)[-1]}` | {f['kind']} | {fmt_size(f['size'])} | {hint_for(f['rel'])} |")
        add("")

    add("## 六、逐目录全量明细")
    add("")
    add("「引用」列为引用该文件的第一处位置（脚本:行 或 数据文件:行），`+N` 表示还有 N 处。")
    add("")
    for g in sorted(by_group):
        fs = by_group[g]
        add(f"#### `{g}`（{len(fs)} 个文件）")
        add("")
        rows_policy = dir_policy.get(g, [])
        if rows_policy:
            provs = [r for r in rows_policy if r["provenance"]]
            if provs:
                add(f"来源：{provs[0]['provenance']}（{ ', '.join('`'+r['file'].replace('tools/','')+'`' for r in provs[:2])}）")
                add("")
        add("| 文件 | 种类 | 尺寸 | 引用 | 状态 |")
        add("| --- | --- | --- | --- | --- |")
        for f in sorted(fs, key=lambda x: x["rel"]):
            name = f["rel"][len(g) + 1:] if f["rel"].startswith(g + "/") else f["rel"]
            dim = f"{f['w']}×{f['h']}" if f["w"] else "—"
            add(f"| `{name}` | {f['kind']} | {dim} | {ref_cell(f['refs'])} | {f['status']} |")
        add("")

    add("## 七、旧登记文件对照")
    add("")
    add("这些是分散登记的历史台账，保留原状（本表不合并、不改写它们）；新表与它们的差异以本表为准。")
    add("")
    add("| 登记文件 | 键数（`sha256`/`file` 字段出现次数，非精确条目数） | 覆盖目录 | 来源摘要 | 许可 |")
    add("| --- | --- | --- | --- | --- |")
    for row in policies:
        hit = [d for d in known_dirs if d != "(根)" and d in row["text"]]
        add(f"| `{row['file']}` | {row['count']} | {', '.join(hit) or '—'} | {row['provenance'] or '—'} | {row['license'] or '—'} |")
    add("")
    add("三份运行时映射分别为 `game/data/art_library.json`（资源别名）、"
        "`game/data/s8_cute_ui.json`（小院手账控件）和 `game/data/m18_fun_shop.json`（商城商品）。")
    add("")
    add("## 八、维护")
    add("")
    add("- G028 前哨默认使用 C 款暮色巡守；attack.png / death.png 保留初版、仅在新版未导入时成对回退，不是待删资源。")
    add("- 霜扇蛾及珍珠造型的飞行图集原位替换，复用项目既有原画；源、生成命令与图集规格见 [素材调用与登记规范 §6](素材调用与登记规范.md)。")
    add("- 主线胜败演出：`s7_campaign_cadence.gd` 原创程序合成两组敲击声和短乐（内存生成，无独立资源文件）；参数、来源及样本哈希见 [素材调用与登记规范 §8](素材调用与登记规范.md)。")
    add("- 2026-12-15 移出 84 张跑灯水果机参考切片及 2 条停用语音，见 [归档及哈希](../../research/garden-guard/retired-runtime-20261215/inventory.csv)。保留的 result_blank.png 是大厅封面重制输入，已在导出预设明确排除。")
    add("- 2026-12-17 移出已无运行时调用的 new_friend.wav 与导入旁车，见 [增量归档](../../research/garden-guard/retired-runtime-20261215/inventory-20261217.csv)；水果机火车轨由运行时拼接路径，仍在使用。")
    add("- 稻草运菜车和粮筐的旧图与新哈希见 [独立修订](../../research/garden-guard/scene-shop-straw-revision-20261217/README.md)，两件素材的商品 ID 与装备不变。")
    add("- 新增或替换素材后重跑 `python -X utf8 tools/build_asset_registry.py`，本表与 `asset_registry.json` 一起刷新。")
    add("- `python -X utf8 tools/build_asset_registry.py --check` 在存在未使用素材时返回非零，可用于发行前巡检。")
    add("- 判定为「未使用」只代表当前代码与数据没有引用；若某素材由外部工具链在运行时按目录扫描加载，"
        "请在该目录登记处补充说明，避免误判。")
    add("- 本表不覆盖 `design/cute-ui-design-kit/` 与 `research/` 下的源包（那是设计源与归档，不是运行时素材）；"
        "它们的清点见 `小院手账-素材索引.md`。")
    add("")

    DOC_OUT.write_text("\n".join(L), encoding="utf-8")
    JSON_OUT.write_text(json.dumps({
        "generated": date.today().isoformat(),
        "root": "game/assets",
        "counts": {
            "files": len(files), "assets": len(asset_files),
            "used": len(used), "build_inputs": len(builds), "unused": len(unused), "non_asset": len(non_asset),
        },
        "files": [
            {
                "res": f["res"], "kind": f["kind"], "bytes": f["size"],
                "w": f["w"], "h": f["h"], "status": f["status"],
                "refs": f["refs"], "aliases": f["aliases"],
            } for f in files
        ],
    }, ensure_ascii=False, indent=1), encoding="utf-8")

    print(f"文档：{DOC_OUT.relative_to(ROOT)}")
    print(f"索引：{JSON_OUT.relative_to(ROOT)}")
    print(f"文件 {len(files)} / 素材 {len(asset_files)} / 使用中 {len(used)} / 未使用 {len(unused)} / 非素材 {len(non_asset)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
