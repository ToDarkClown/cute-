"""Make a local evidence gallery. Read only completed actual player runs; no generated stand-in art."""
import argparse
import html
import json
import os
from pathlib import Path
from urllib.parse import quote

ROOT=Path(__file__).resolve().parents[1]
CHECKS=ROOT/"tmp"/"checks"
def main():
    p=argparse.ArgumentParser()
    p.add_argument("out",type=Path,help="new folder under tmp/checks")
    args=p.parse_args()
    out=args.out.resolve()
    if CHECKS.resolve() not in out.parents: p.error("output must be beneath tmp/checks")
    out.mkdir(parents=True,exist_ok=True)
    def url(path):return quote(os.path.relpath(path,out).replace(os.sep,"/"),safe="/.")
    def tag(path,caption):
        if not path.is_file():return ""
        h=url(path)
        return f'<figure><a href="{h}"><img loading="lazy" src="{h}"></a><figcaption>{html.escape(caption)}</figcaption></figure>'
    rows={}
    dense={}
    special={}
    for path in sorted(CHECKS.glob("m3-*/m3_play.json"),key=lambda x:x.stat().st_mtime):
        try:r=json.loads(path.read_text(encoding="utf8"))
        except (ValueError,OSError):continue
        s=r["ready"]
        if not (s.get("native") and r.get("complete") and not r.get("failures")):continue
        if s.get("late_pressure"):special["%s-%s-%s-%s"%(s["sample"],s["band"],s["stress"] or "natural",s["late_pressure"].get("measured_roster",0))]=(path,s)
        elif s.get("stress"):dense[s["stress"]]=(path,s)
        elif s.get("ranged_capture") or s["sample"] in ("TN","TS","TW"):special[s["sample"]+"-"+s["mix"]]=(path,s)
        elif s.get("band")=="N" and s.get("mix")=="base" and s.get("free_army"):rows[s["sample"]]=(path,s)
    body=['<h1>守住萝卜田 · M3 第一批实机图册</h1><p>这些是 Godot 隔离窗口的实际帧。点击查看原大小。正常局与富粮压力分开展示。</p>']
    for key in ["S0","S1","S2","S3","S3i"]:
        if key not in rows:body+=[f"<h2>{key} · 尚无本地通过的原生图册</h2>"];continue
        path,s=rows[key];d=path.parent
        total=" / ".join(str(n) for n in s["wave_counts"])
        lanes="、".join(f'{v["label"]} {v["length"]}格' for v in s["lanes"])
        body+=[f"<h2>{key} · {s['source_stage']} · 自然经济 N</h2><p>{html.escape(lanes)}；每波 {total} 只；初始空地 {s['actual_free_cells']} 格。<a href='{url(path)}'>真实操作记录</a></p><section>"]
        for n,note in [("01-scene","无网格全景"),("02-paths","来路与仓门"),("02-occupancy","实际占格"),("02-range","射程预览"),("03-deployment","部署输入"),("08-central-approach","中央仓：抵达前"),("09-central-hit","中央仓：实际扣血")]:body.append(tag(d/(n+".png"),note))
        for f in sorted(d.glob("04-battle-*.png")):body.append(tag(f,"实战连续帧 "+f.stem[-2:]))
        body.append("</section>")
    for k,(path,s) in special.items():
        d=path.parent
        if s.get("late_pressure"):
            body+=[f"<h2>{k} · 后波真实战斗帧（仅 natural 条目未给富粮）</h2><section>"]
            for f in sorted(d.glob("H-*.png"))+sorted(d.glob("pressure-*.png")):body.append(tag(f,f.stem))
        elif s.get("ranged_capture"):
            body+=[f"<h2>{k} · 同一目标的蓄力、飞行、命中</h2><section>"]
            for f in sorted(d.glob("R-*.png")):body.append(tag(f,f.stem))
        else:
            body+=[f"<h2>{k} · 非正式方向用例</h2><section>"]
            for f in [d/"01-scene.png",d/"02-paths.png"]:body.append(tag(f,f.stem))
        body+=["</section>"]
    for k,(path,s) in dense.items():
        d=path.parent
        body+=[f"<h2>富粮技术夹具 · {html.escape(k)}（非自然表现）</h2><p><a href='{url(d/'dense.json')}'>逐脚格命中、帧间隔与消耗明细</a></p><section>"]
        for f in sorted(d.glob("05-army-*.png"))+sorted(d.glob("06-full-*.png"))+sorted(d.glob("07-full-combat-*.png")):body.append(tag(f,f.stem))
        body.append("</section>")
    style="body{background:#faf6e9;color:#40372c;font:16px system-ui;margin:auto;max-width:1360px;padding:18px}section{display:grid;grid-template-columns:repeat(auto-fit,minmax(340px,1fr));gap:10px}figure{background:white;border:1px solid #dfd3b8;margin:0;overflow:hidden;border-radius:8px}img{width:100%;display:block}figcaption{padding:5px}h2{margin-top:28px}a{color:#44684b}"
    (out/"index.html").write_text("<!doctype html><meta charset=utf-8><title>M3 试玩图册</title><style>"+style+"</style>"+"\n".join(body),encoding="utf8")
    (out/"sources.json").write_text(json.dumps({k:str(p.relative_to(ROOT)) for k,(p,_) in {**rows,**dense,**special}.items()},indent=2,ensure_ascii=False),encoding="utf8")
    print(out/"index.html")
if __name__=="__main__":main()
