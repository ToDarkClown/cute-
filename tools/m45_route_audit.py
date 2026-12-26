"""Export the exact finite circuit search and an SVG geometry-only audit, not gameplay evidence."""
import collections
import html
import json
from pathlib import Path
from m45_contract import BRIEFS,ROOT,brief_for,stream
from m45_routes import generate

def draw(routes):
    width,height=880,((len(routes)+3)//4)*134
    bits=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}"><rect width="100%" height="100%" fill="#eee9d8"/>']
    for n,r in enumerate(routes):
        ox=(n%4)*220+12;oy=(n//4)*134+30
        c=lambda p:(ox+p[0]*13,oy+p[1]*12)
        def at(k):return c((k%15,k//15))
        bits.append(f'<text x="{ox}" y="{oy-11}" fill="#513f2e" font-family="sans-serif" font-size="10">{html.escape(r["id"])} · {html.escape(r["family"])}</text>')
        for i,l in enumerate(r["paths"]):
            coords=" ".join("%g,%g"%c(p) for p in l);color=["#a3774c","#d09d64","#726d91"][i]
            bits.append(f'<polyline points="{coords}" fill="none" stroke="{color}" stroke-width="4" stroke-linejoin="round"/>')
        for m in r["mouths"]:
            x,y=at(m["cell"]);bits.append(f'<circle cx="{x}" cy="{y}" r="3.2" fill="#99522d"/>')
        for j in r["junctions"]:
            x,y=at(j["cell"]);bits.append(f'<circle cx="{x}" cy="{y}" r="2" fill="#fff4b8"/>')
        x,y=at(r["home_cell"]);bits.append(f'<rect x="{x-3.6}" y="{y-3.6}" width="7.2" height="7.2" fill="#408143"/>')
        if r.get("outpost"):
            point=r["outpost"]["point"];x,y=c(((point[0]-60)/56,(point[1]-88)/56))
            bits.append(f'<path d="M{x} {y-4}l4 7h-8z" fill="#db592e"/>')
    return "".join(bits)+"</svg>"

def run():
    dest=ROOT/"tmp/checks/m45-road-geometry";dest.mkdir(parents=True,exist_ok=True)
    summary={}
    for q in BRIEFS:
        b=brief_for(q);s=stream(b["seed"],q,"route");rec=generate(b,s)
        p=rec["routes"]
        summary[q]={"brief_seed":b["seed"],"route_seed":s,"attempts":rec["attempts"],"distinct":len(p),
                    "failed":len(rec["rejections"]),"attempt_limit":rec["attempt_limit"],"repeatable_source":rec["source_audit"]["source_sha256"],
                    "mouth_count":dict(collections.Counter(len(r["mouths"]) for r in p)),
                    "source_families":sorted({r["family"] for r in p}),"facings":dict(collections.Counter(r["home_facing"] for r in p)),
                    "max_min_lane_steps":[min(min(r["lengths"]) for r in p),max(max(r["lengths"]) for r in p)],
                    "rejected_as":dict(collections.Counter(e["code"] for e in rec["rejections"]))}
        (dest/f"{q}-search.json").write_text(json.dumps(rec,ensure_ascii=False,separators=(",",":")),encoding="utf-8")
        (dest/f"{q}-geometry.svg").write_text(draw(p),encoding="utf-8")
    (dest/"summary.json").write_text(json.dumps(summary,ensure_ascii=False,indent=2),encoding="utf-8")
    print(json.dumps(summary,ensure_ascii=False,indent=2))
if __name__=="__main__":run()

