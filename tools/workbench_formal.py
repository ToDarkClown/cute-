"""Read-only projection of the current signed player catalog for the workbench."""
import gzip
import hashlib
import json
from pathlib import Path
import re
from play_m14 import isolated, clean

SCENE = "res://tests/campaign_workbench_host.tscn"
LABEL = "新版正式主线"
GOALS = {"warehouse":"守住仓库", "multilane":"多路守仓", "outpost":"前哨守护",
         "counterraid":"反攻拆窝", "sluice":"自动水闸", "dual":"守住双粮筐",
         "escort":"护送运菜车", "boss":"首领围攻", "harvest":"收获订单"}

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def cell(n):
    if type(n) is not int or not 0 <= n < 120:
        raise ValueError("新版地图格号无效")
    return [n % 15, n // 15]

def document(game, meta, gid, candidate):
    path = clean(game / meta["path"].removeprefix("res://"))
    if not path.is_relative_to(game / "data/m14/levels"):
        raise ValueError("非当前关卡资源")
    data = path.read_bytes()
    if len(data) != meta["bytes"] or digest(data) != meta["sha256"]:
        raise ValueError(f"{gid} 资源签名不符")
    raw = gzip.decompress(data)
    if len(raw) != meta["expanded"]:
        raise ValueError(f"{gid} 资源长度不符")
    doc = json.loads(raw)
    if doc["id"] != gid or doc["candidate_id"] != candidate:
        raise ValueError(f"{gid} 资源身份不符")
    return doc, path

def catalog(game):
    game = game.resolve()
    raw = (game / "data/m14/index.json").read_bytes()
    stamp = (game / "scripts/garden_guard/m14/resource_stamp.gd").read_text("utf8")
    if not re.search(r'\bSHA\s*:?=\s*"' + digest(raw) + '"', stamp):
        raise ValueError("当前正式资源目录签名不符")
    index = json.loads(raw)
    if index["schema"] != "garden-guard.player-resources/1" or len(index["maps"]) != 300:
        raise ValueError("新版正式关卡目录不完整")
    levels, paths = {}, {}
    for i in range(1, 301):
        gid = f"G{i:03d}"
        row = index["maps"][gid]
        candidate = row["candidate_id"]
        m, path = document(game, row["map"], gid, candidate)
        packet, _ = document(game, row["packet"], gid, candidate)
        native, goal = packet["native"], m["goal"]
        waves = [{"spawns": spawns} for spawns in native["wave_spawns"]]
        if len(waves) != row["waves"] or sum(len(w["spawns"]) for w in waves) != row["direct_before_choices"]:
            raise ValueError(f"{gid} 有效波表不一致")
        free = native["free_cells"]
        high = native.get("high_cell", -1)
        pads = [cell(n) for n in free]
        # Geometry is for inspection only; actual deployment is decided by the game.
        wet = packet.get("goal",{}).get("special",{}).get("wetland_cells", goal.get("wetland_cells", []))
        wet = [cell(n) if type(n) is int else n for n in wet]
        kind = row["kind"]
        levels[gid] = {"id":gid, "name":row["name"], "goal":kind,
            "chapter":m["brief"]["segment"], "region":m["brief"]["region_title"],
            "content_revision":candidate, "waves":waves, "direct_before_choices":row["direct_before_choices"],
            "enabled_terrain":(["highground"] if high in free else []) + (["wetland"] if wet or kind == "sluice" else []),
            "recipe":{"variants":[{"paths":m["route"]["paths"]}],"pad_cells":pads,
                      "wetland_cells":wet, "highground_pad":free.index(high) if high in free else -1},
            "seals":[cell(n) for n in native.get("seals", [])],
            "treasure_cells":[cell(n) for n in native.get("treasure_cells", [])],
            "special":packet.get("goal",{}).get("special",{}),
            "packet_sha256":row["packet"]["sha256"]}
        paths[gid] = path
    return levels, paths

def environment(run):
    root = clean(run / "profile")
    root.mkdir(exist_ok=False)
    env = isolated(root)
    for key in list(env):
        if key.startswith(("GG_M15_", "M15_")):
            env.pop(key, None)
    return env

def preview_options(options):
    if not re.fullmatch(r"G(?:00[1-9]|0[1-9][0-9]|[12][0-9]{2}|300)", str(options.get("level", ""))):
        raise ValueError("新版正式试玩仅支持 G001–G300")
    if options.get("wave",1) != 1 or options.get("phase","prep") != "prep" or options.get("lineup"):
        raise ValueError("新版入口从第一波真实备战开始；旧直达/固定守位阵容请明确选择历史工具。")
    if options.get("editor") or options.get("unlock","progress") not in ("all","progress","fresh","selected"):
        raise ValueError("新版不使用旧地图编辑器。")
    if options.get("unlock") == "fresh" and options["level"] != "G001":
        raise ValueError("自然新档仅从 G001 开始。")
    if options.get("fruit_special_multiplier",1) != 1:
        raise ValueError("新版保持正式概率；倍率测试仅在历史工具中使用。")
    if options.get("mode","main") not in ("main","garden","pet","typing"):
        raise ValueError("未知场景")
    extent = options.get("extent")
    if extent and (len(extent)!=2 or any(type(v) is not int or v<80 or v>8192 for v in extent)):
        raise ValueError("无效窗口尺寸")
    if extent and options.get("mode","main")=="main" and (extent[0]<1280 or extent[1]<720):
        raise ValueError("主战场尺寸至少为 1280×720。")
    coins=options.get("starting_coins")
    if coins is not None and (type(coins) is not int or not 0<=coins<=1_000_000_000):
        raise ValueError("测试金币超出范围")
    return {**options, "action":"formal_preview", "revision":"signed-player", "wave":1, "phase":"prep"}

def command(godot, game, run, options):
    from m20_source_gate import preflight
    preflight(game)
    from workbench_pages import atomic_json
    atomic_json(run / "options.json", options)
    return [godot, "--path", str(game), "--log-file", str(run / "godot.log"),
            SCENE, "--", "--test-user", str(run / "options.json")]
