"""M15 player-visible data and semantic binding checks. Read only by default; not visual QA."""
import argparse
import csv
import hashlib
import io
import json
import sys
from pathlib import Path

from m13_identity_audit import copy_rows, inventory, verify_copy_sources

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
CORE = GAME / "scripts/garden_guard/m14/generated/core"
RUNTIME = GAME / "data/m14/runtime"
def read(p):
    return p.read_text(encoding="utf-8-sig")
def obj(p):
    return json.loads(read(p))
def res(p):
    assert p.startswith("res://data/m14/runtime/"), p
    return GAME / p[6:]
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def inspect_copy(projected):
    from collections import Counter
    errors=[]
    def check(ok, why):
        if not ok: errors.append(why)
    identity_rows, _=inventory()
    previously_audited=copy_rows()
    bindings=verify_copy_sources()
    levels=obj(RUNTIME / "m12_theme_index.json")["levels"]
    source=obj(GAME / "tests/m12_theme_index.json")["levels"]
    info=obj(GAME / "data/m14/index.json")["maps"]
    assert levels==source and set(info)==set(levels)=={f"G{i:03d}" for i in range(1,301)}
    for gid,row in levels.items():
        check(row["name"]==info[gid]["name"] and len(row["wave_names"])==int(info[gid]["waves"]),gid+" name/wave mapping")
        for displayed in [row["name"],row["motif"],row["intro"],*row["wave_names"]]:
            if any(term in displayed for term in ("大嘴","纸盾","移位","互换","守卫满员","模拟金币","候选","隔离试玩","测试夹具")):
                errors.append(gid+": "+displayed)
    owners=Counter()
    clips=0
    portraits=0
    allforms=set()
    for folder in ("m8_forms","m12_forms","m12_forms_v2"):
        forms=obj(RUNTIME/folder/"manifest.json")["forms"]
        for key,form in forms.items():
            check(key not in allforms,"duplicate evolved form "+key)
            allforms.add(key)
            owners[form["actor"]]+=1
            original=obj(GAME/"tests"/folder/"manifest.json")["forms"][key]
            expected={"idle","attack","death"}
            if folder!="m8_forms":expected.add("hurt")
            if folder=="m12_forms_v2" and form["actor"]=="bigmouth":expected|={"m12_bite","m12_bump","m12_paw","recover"}
            check(set(form["clips"])==set(original["clips"])==expected,key+" entire approved action set")
            for pose,value in form["clips"].items():
                p=res(value["path"])
                check(value["frames"]>0 and p.is_file() and digest(p)==value["sha256"],key+"/"+pose)
                clips+=1
            if form.get("portrait_texture"):
                p=res(form["portrait_texture"])
                original=obj(GAME/"tests"/folder/"manifest.json")["forms"][key]
                check(p.is_file() and digest(p)==original["approved_portrait_sha256"],key+" approved portrait")
                portraits+=1
    check(len(owners)==8 and all(n==4 for n in owners.values()),"eight guardians two routes, two paid stages")
    for name in ("battle_default.png","battle_bigmouth_garden.png","life_default.png","life_bigmouth_garden.png","f1_idle_source.png"):
        check(digest(RUNTIME/"m12_corgi"/name)==digest(GAME/"tests/m12_corgi"/name),"corgi F1/skin "+name)
    exact={
        "m67_guide.gd":["func guide_words(value:String)","guardian_copy(value)","super.guide_words(value)"],
        "m12_theme.gd":[".outpost_rule(reward)","guardian_copy(value)"],
        "m45_outpost_banner.gd":["PlayerWords.outpost_banner(st)","has_method(\"m14_pending\")"],
        "rework_ui.gd":[".outpost_result(","m14_reward_receipt","if m.hunt_active() and not real_wallet"],
        "m2_g134_recommend.gd":["not fire_cat","if fire_cat:","火萝卜能在","guardian_copy(str(row.reason))"],
        "rework_campaign_model.gd":["[\"name\",\"base\",\"up\",\"up2\"]","guardian_copy("],
        "treasure_model.gd":["reach_hint()","definition(\"bigmouth\").name"],
        "campaign_codex/catalog.gd":[".outpost_rule(reward)","m.t10_r2_hunt","空闲守卫"],
    }
    for rel,must in exact.items():
        for label,folder in [("author", GAME/"tests")]+([("generated",CORE)] if projected else []):
            p=folder/rel
            if not p.is_file():
                errors.append(label+"/"+rel+" missing");continue
            code=read(p)
            for token in must:check(token in code,label+"/"+rel+" lacks "+token)
    field=read(GAME/"scripts/garden_guard/s5_field_guide.gd")
    check(field.index("raw_copy = value",field.index("func layout_hint(")) < field.index("value = guide_words(value)") < field.index("for ",field.index("value = guide_words(value)")),"first-lesson text translated before wrapping (unchanged raw cache key)")
    check("guide_words(tip)" in field,"encounter renderer uses player copy")
    return {"scope":"offline display-data equality, resource bytes and code bindings only; not native interaction, human QA or 300 wins",
            "generated_checked":projected,"map_names":len(levels),"wave_titles":sum(len(r["wave_names"]) for r in levels.values()),
            "historical_copy_ids":len(previously_audited)-1,"historical_entry_matrix_rows":len(identity_rows)-1,
            "actors_routes":dict(owners),"evolved_forms":len(allforms),"motion_strips_checked":clips,
            "approved_portraits_checked":portraits,"previous_binding_groups":bindings["bindings"],
            "source_files_checked":list(exact),"errors":errors}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--projected",action="store_true",help="Also require current standalone projected scripts after reproduction")
    p.add_argument("--evidence",type=Path,help="Write an explicit QA receipt instead of stdout alone")
    a=p.parse_args();r=inspect_copy(a.projected)
    text=json.dumps(r,ensure_ascii=False,indent=2)+"\n"
    if a.evidence:
        a.evidence.parent.mkdir(parents=True,exist_ok=True);a.evidence.write_text(text,encoding="utf8")
    print(text,end="")
    return int(bool(r["errors"]))
if __name__=="__main__":sys.exit(main())
