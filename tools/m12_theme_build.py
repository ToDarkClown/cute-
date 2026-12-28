"""Build/check the M12 visual-only campaign catalogue. Never writes gameplay input."""
from __future__ import annotations
import argparse, csv, hashlib, json
from collections import Counter
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
T=ROOT/"game/tests"; D=ROOT/"design/garden-guard/campaign-theme-review"
def read(p): return json.loads(p.read_text(encoding="utf-8-sig"))
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def baskets(cells):
    a,b=cells; dx=b%15-a%15; dy=b//15-a//15
    return (["左筐","右筐"] if dx>0 else ["右筐","左筐"]) if dx!=0 and abs(dx)>=abs(dy) else (["上筐","下筐"] if dy>0 else ["下筐","上筐"])
def label(w,mouths,area):
    seen=Counter(x["enemy"] for x in w["spawns"]); lanes={x["lane"] for x in w["spawns"]}
    inlets={m["cell"] for m in mouths if set(m["lanes"]) & lanes}
    old=w["name"]; alt="田间来客"
    if {"shell_thrower","chestnut_slinger"}<=set(seen):alt="果壳与火栗"
    elif "shell_thrower" in seen:alt="果壳远投"
    elif "chestnut_slinger" in seen:alt="火栗来袭"
    elif "burrow_mole" in seen:alt="掘地绕后"
    elif "wind_hare" in seen:alt="疾行来客"
    elif len(inlets)>1:alt="分路来客"
    wrong=old in ["多口轮攻","两翼接力"] and len(inlets)<2
    requirements={"掘地绕后":{"burrow_mole"},"火栗错峰":{"chestnut_slinger"},"果壳远投":{"shell_thrower"},"远火穿插":{"shell_thrower","chestnut_slinger"},"重甲慢推":{"armadillo","shell_slime"},"重壳掩护":{"armadillo","shell_slime"},"高速突破":{"wind_hare","roller"},"支援混编":{"wind_hare","herb_snail","clover_medic","brass_beetle"},"援队接阵":{"wind_hare","clover_medic","herb_snail","brass_beetle"}}
    wrong |= old in requirements and not (requirements[old] & set(seen))
    wrong |= old=="春垄连阵" and area!="spring"
    return alt if wrong else old
def build():
    source=D/"300关主题与命名.csv"; frozen=T/"m67_frozen"; waves=T/"m11_waves"
    reg=read(frozen/"index.json"); wr=read(waves/"index.json")["levels"]
    hand=read(T/"campaign_codex/m11_index.json")
    assert hand["wave_index_sha256"]==sha(waves/"index.json")
    rows=list(csv.DictReader(source.open(encoding="utf-8-sig"))); gids=[f"G{i:03}" for i in range(1,301)]
    assert [r["关号"] for r in rows]==gids and len({r["建议名称"] for r in rows})==300
    levels={}; counts=Counter()
    for gid,r in zip(gids,rows):
        c=read(frozen/reg["files"][gid]); cid=c["candidate_id"]
        assert c["id"]==gid and cid==r["候选ID"]==reg["briefs"][gid]["candidate_id"]
        mp=waves/(gid+".json"); m9=T/"m9_waves"/(gid+".json"); mw=read(mp)
        assert mw["id"]==gid and sha(mp)==wr[gid]["sha256"] and sha(m9)==mw["source_sha256"]
        sp=read(m9)["special"]; seq=mw["wave"]["waves"]; kind=c["goal"]["kind"]
        assert [dict(Counter(x["enemy"] for x in w["spawns"])) for w in seq]==hand["levels"][gid]["waves"]
        assert len(seq)==int(r["波数"]); names=[label(w,c["route"]["mouths"],c["brief"]["region"]) for w in seq]
        raw=[w["name"] for w in seq]; counts["corrected_wave_labels"]+=sum(a!=b for a,b in zip(raw,names))
        counts["single_inlet_multilane_titles_replaced"]+=sum(orig in ["多口轮攻","两翼接力"] and new!=orig for orig,new in zip(raw,names))
        counts["direct_slots"]+=sum(len(w["spawns"]) for w in seq);counts["waves"]+=len(seq)
        counts["edits"]+=len(mw["edits"]);counts["retained"]+=r["建议名称"]==r["现名称"]
        intro=r["一句话介绍"]; special={}
        if kind=="dual":
            homes=sp["home_cells"]; special={"home_cells":homes,"baskets":baskets(homes)}
            counts["horizontal_duals"]+=set(special["baskets"])=={"左筐","右筐"}
        elif kind=="escort":
            drives=[x["wave"] for x in sp["wave_plan"] if x["mode"]=="drive"]; special={"drive":drives,"stations":len(sp["stations"])}
            assert len(sp["wave_plan"])==len(seq) and len(drives)==4
        elif kind=="boss":
            special={k:sp[k] for k in ["boss_wave","cleanup_wave"]};assert special["boss_wave"]<special["cleanup_wave"]<=len(seq)
        elif kind=="counterraid":
            special["nests"]=[{"id":m["id"],"cell":m["cell"],"enemy":m["enemy"]} for m in sp["markers"] if m["type"]=="counterraid_nest"]
            assert len(special["nests"])==2
        lv={"id":gid,"candidate_id":cid,"name":r["建议名称"],"intro":intro,"motif":r["主题"],"region":r["区域"],"kind":kind,"mouths":len(c["route"]["mouths"]),"wave_names":names,"special":special}
        levels[gid]=lv
    assert counts["retained"]==13 and counts["horizontal_duals"]==24 and counts["waves"]==2652 and counts["edits"]==5382
    q=hand["levels"]["G291"]["waves"][6]
    assert q["shell_thrower"]>0 and q["chestnut_slinger"]>0
    doc={"schema":"m12.theme/1","frozen_index_sha256":sha(frozen/"index.json"),"wave_index_sha256":sha(waves/"index.json"),"approved_copy_sha256":sha(source),"levels":levels}
    return doc,dict(counts),q
def main():
    p=argparse.ArgumentParser();p.add_argument("--write",action="store_true");args=p.parse_args()
    doc,counts,q=build();path=T/"m12_theme_index.json";data=(json.dumps(doc,ensure_ascii=False,separators=(",",":"))+"\n").encode("utf-8")
    if args.write:path.write_bytes(data)
    assert path.read_bytes()==data,"stale projection"
    print(json.dumps({"gids":len(doc["levels"]),"sha256":sha(path),"stats":counts,"G291_W7":q},ensure_ascii=False))
if __name__=="__main__":main()
