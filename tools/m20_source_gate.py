"""Read-only formal source preflight and live-receipt validation. No game launch on import."""
from __future__ import annotations
from pathlib import Path
import configparser, gzip, hashlib, json, re
ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/"game"
SCENE="res://scenes/garden_guard/campaign.tscn"
HOST="res://scripts/garden_guard/campaign.gd"
MODEL="res://scripts/garden_guard/m19/honor_model.gd"
ART="res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd"
FIELD="res://scripts/garden_guard/m14/render_view.gd"
SHELL="res://scripts/garden_guard/m14/generated/core/m67_app.gd"
CORGI="res://data/m14/runtime/m12_corgi/"
def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def preflight(game=GAME):
    game=Path(game).resolve()
    conf=configparser.RawConfigParser(strict=True,allow_no_value=True,delimiters=("=",))
    conf.read_string('[__root__]\n'+(game/"project.godot").read_text("utf-8-sig"))
    opt=lambda k:conf.get("application",k).strip().strip('"')
    if opt("run/main_scene")!=SCENE or opt("config/custom_user_dir_name")!="GardenGuard" or opt("config/use_custom_user_dir")!="true":
        raise ValueError("Rejected: incorrect project default or user namespace (legacy / preview is not formal QA)")
    scene=(game/SCENE[6:]).read_text("utf-8-sig")
    registered=re.search(r'(?m)^\[ext_resource type="Script" path="'+re.escape(HOST)+r'" id="([^"]+)"\]$',scene)
    root_node=re.search(r'(?ms)^\[node [^\]\n]+\]\n([^\[]+)',scene)
    if not registered or not root_node or not re.search(r'(?m)^script = ExtResource\("'+re.escape(registered[1])+r'"\)$',root_node[1]):
        raise ValueError("Rejected: current scene root is not bound to the formal player script")
    catalog=game/"data/m14/index.json"
    idx=json.loads(catalog.read_bytes());stamp=(game/"scripts/garden_guard/m14/resource_stamp.gd").read_text("utf-8-sig")
    if idx.get("schema")!="garden-guard.player-resources/1" or len(idx.get("maps",{}))!=300 or not re.search(r'\bSHA\s*:?=\s*"'+sha(catalog)+'"',stamp):
        raise ValueError("Rejected: signed 300-map source catalog mismatch")
    return {"project":str(game),"main":SCENE,"namespace":"GardenGuard","index_sha256":sha(catalog),"configured_only":True}
def verify_live(receipt,game=GAME):
    """Formal default only. Workbench/selected map receipts cannot certify a natural entry."""
    return _verify(receipt,Path(game).resolve(),"formal-default",SCENE,HOST)
def verify_controlled(receipt,expected,game=GAME):
    """Separate API for explicit controlled scopes; never relabel as a player journey."""
    host={"controlled-level":"campaign_level_host","controlled-workbench":"campaign_workbench_host"}.get(expected)
    if not host:raise ValueError("Unknown or natural source requested through controlled checker")
    return _verify(receipt,Path(game).resolve(),expected,"res://tests/"+host+".tscn","res://tests/"+host+".gd")
def _verify(receipt,game,scope,scene,host):
    pre=preflight(game);r=receipt
    if (not isinstance(r,dict) or r.get("schema")!="gg.formal-source/1" or r.get("scope")!=scope or r.get("ok") is not True or r.get("issues")!=[] or
        r.get("scene")!=scene or r.get("default_scene")!=SCENE or r.get("namespace")!="GardenGuard" or
        r.get("player_meta") is not True or r.get("preview") is not False or r.get("requested_preview") is not False or
        Path(r.get("project","")).resolve()!=game):
        raise ValueError("Rejected: not current live non-preview player host")
    paths={r["host"],r["app"],r["model"],r["art"],r["renderer"]}
    if (r["host"],r["app"],r["model"],r["art"],r["renderer"])!=(host,SHELL,MODEL,ART,FIELD) or r.get("script_sha256")!={p:sha(game/p[6:]) for p in paths}:
        raise ValueError("Rejected: script identities or source files changed since assembly")
    # This is the test harness's local file readback, never a player's profile.
    env=r.get("dirs",{})
    if set(env)!={"APPDATA","LOCALAPPDATA","TEMP","TMP"}:raise ValueError("Missing isolated directory witness")
    dirs={k:Path(v).resolve() for k,v in env.items()}
    if any(p.name.lower()!=k.lower() for k,p in dirs.items()) or len({p.parent for p in dirs.values()})!=1 or Path(r["user_dir"]).resolve()!=(dirs["APPDATA"]/"GardenGuard").resolve():
        raise ValueError("Rejected: profile isolation mismatch")
    gid=r["gid"];idx=json.loads((game/"data/m14/index.json").read_bytes())
    if gid not in idx["maps"] or gid!=r["battle_gid"] or not r["free_layout"] or not r["current_art"] or r["pad_count"]<1 or r["index_sha256"]!=pre["index_sha256"] or idx["maps"][gid]["candidate_id"]!=r["candidate_id"]:
        raise ValueError("Rejected: wrong active map, layout or unsigned catalog")
    for k in ("map","packet"):
        m=idx["maps"][gid][k];path=m["path"]
        if r.get(k)!={"path":path,"actual_sha256":m["sha256"],"expected_sha256":m["sha256"]} or sha(game/path[6:])!=m["sha256"]:
            raise ValueError("Rejected: "+k+" identity mismatch")
    packet=json.loads(gzip.decompress((game/idx["maps"][gid]["packet"]["path"][6:]).read_bytes()))
    if r.get("layout_cells")!=sorted(packet["native"]["pad_cells"]):
        raise ValueError("Rejected: layout differs from signed deployment geometry")
    for k,n in [("portrait","f1_idle_source.png"),("atlas","battle_default.png")]:
        if r.get(k)!=CORGI+n or r.get(k+"_sha256")!=sha(game/(CORGI+n)[6:]):raise ValueError("Rejected: old or unknown Corgi "+k)
    return True
