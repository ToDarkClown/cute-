"""Stage explicitly selected byte-identical V2 assets for M3-C. Does not refresh ANY frozen policy.
Usage-only changes must be reviewed before the companion hashed registration can pass."""
from pathlib import Path
from collections import Counter
import argparse,csv,fnmatch,hashlib,json,shutil
from audit_m3c_art import ROOT,SRC,LEDGER,SHA_INDEX,dump,sha
DST=ROOT/"game/tests/m3c_art"
INDEX=DST/"index.json"
def build():
    evidence=json.loads((LEDGER/"m3c-image-evidence.json").read_text("utf-8-sig"))
    rows=evidence["rows"]
    assert len(rows)==537 and sha(("\n".join(sorted(r["source"]+" "+r["sha256"] for r in rows))+"\n").encode())==SHA_INDEX
    specs=[json.loads((LEDGER/p).read_text("utf-8-sig")) for p in ("usage_treasure.json","usage_spawn_lock.json","usage_battle.json")]
    used=[s for spec in specs for s in spec["used"]]
    reuse={k:v for spec in specs for k,v in spec.get("reuse",{}).items()}
    reserve={k:v for spec in specs for k,v in spec.get("reserve",{}).items()}
    categories=Counter(); records=[]; index={}; images={}
    for r in rows:
        k=r["lookup"]; tier=r["tier"];s=r["category"];src=SRC/r["source"]
        assert sha(src.read_bytes())==r["sha256"], r["source"]
        mu=[p for p in used if fnmatch.fnmatchcase(k,p)]
        mr=[p for p in reuse if fnmatch.fnmatchcase(k,p)]
        ms=[p for p in reserve if fnmatch.fnmatchcase(k,p)]
        if tier=="anim_frame":
            status="重复表示";why="可见像素与已审核图集对应帧一致，只走图集缓存；不复制独立帧。"
        elif mu:
            assert not mr and not ms, (k,mu,mr,ms)
            status="已接入";why="B2隔离表现按状态或事件选择；非每关、每帧同时绘制。"
            data=dict(r["runtime"]);data["uid"]=r["id"]
            index[k]=data;images[k]=r["sha256"]
        elif mr:
            status="复用原有";why=reuse[mr[0]]
        elif ms:
            status="备用";why=reserve[ms[0]]
        elif tier=="1x_crisp":
            status="备用";why="单倍清晰副本；统一取主档，避免重复采样或占用显存。"
        else:
            status="未接入";why={"04_route":"当前路标/真实线路与预告覆盖相同用途；不加第二层方向信号。","05_deployment":"沿用脚格真实射程、属性、撤回与对应成熟交互，不叠加冗余小图标。","07_special_modes":"保留现有场景主体及动态状态文字，减轻多状态同时重叠。","08_evolution_ui":"现有浮动卡和粮食反馈保留，不再叠一枚提示。"}.get(s,"当前M3-C隔离场景没有使用入口，不上线候选。")
        categories[status]+=1
        records.append({"id":r["id"],"source":r["source"],"legacy_asset_id":r["legacy_asset_id"],"biome":r["biome"],"role":r["use"],"status":status,"reason":why,"runtime_key":k if k in index else r.get("sheet_key",""),"sheet_frame":r.get("sheet_index",""),"sha256":r["sha256"],"issue":"；".join(r["issues"])})
    for p in used+list(reserve)+list(reuse):
        assert any(fnmatch.fnmatchcase(r["lookup"],p) for r in rows), f"orphan use rule: {p}"
    result={"version":"gemini-v2-m3c","scope":"isolated-b2","assets":dict(sorted(index.items()))}
    return result, dict(sorted(images.items())),records,dict(categories)
def stage():
    runtime, images,records,counts=build();DST.mkdir(parents=True,exist_ok=True)
    for k,h in images.items():
        dst=DST/(k+".png")
        if dst.exists():
            if sha(dst.read_bytes())!=h: raise ValueError("Existing trial changed, no overwrite: "+str(dst))
            continue
        dst.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(SRC/(k+".png"),dst)
    unexpected={p.relative_to(DST).as_posix()[:-4] for p in DST.rglob("*.png")}-set(images)
    if unexpected:raise ValueError("Previously staged files now outside scope. Inspect separately; no automatic deletion: "+str(sorted(unexpected)))
    INDEX.write_text(dump(runtime),"utf8")
    with (LEDGER/"537项逐项接入清单.csv").open("w",encoding="utf-8-sig",newline="") as f:
        w=csv.DictWriter(f,records[0].keys());w.writeheader();w.writerows(records)
    print(dump({"source_rows":len(records),"runtime_pngs":len(images),"status":counts,"runtime_index_sha256":sha(INDEX.read_bytes()),"images_sha256":sha(("\n".join(k+" "+v for k,v in images.items())+"\n").encode())}))
if __name__=="__main__":
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("--stage",action="store_true");args=a.parse_args()
    if args.stage:stage()
    else:
        runtime,images,records,counts=build();print(dump(counts))
