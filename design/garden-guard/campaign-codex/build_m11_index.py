"""Build read-only campaign handbook table from registered M11 queues. No source writes."""
from collections import Counter, defaultdict
from pathlib import Path
import argparse, hashlib, json
ROOT=Path(__file__).resolve().parents[3]
T=ROOT/"game/tests"; WAVES=T/"m11_waves"; BOOK=T/"campaign_codex"
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def read(path):return json.loads(path.read_text(encoding="utf-8-sig"))
def build():
    manifest=read(WAVES/"index.json")
    gids=[f"G{i:03d}" for i in range(1,301)]
    if sorted(manifest["levels"])!=gids:raise ValueError("incomplete range")
    current={"schema":"m11.handbook/1","wave_index_sha256":digest(WAVES/"index.json"),"levels":{},"appearances":defaultdict(list)}
    for gid in gids:
        row=manifest["levels"][gid]; path=WAVES/(gid+".json"); data=read(path)
        if not (digest(path)==row["sha256"] and digest(T/"m9_waves"/path.name)==data["source_sha256"]==row["source_sha256"] and data["id"]==gid):raise ValueError(gid+" signature")
        seen=defaultdict(list); waves=[]; branch_waves=[]
        for n,wave in enumerate(data["wave"]["waves"],1):
            counts=Counter(s["enemy"] for s in wave["spawns"])
            waves.append(dict(sorted(counts.items())))
            branch_waves.append({k:dict(sorted(Counter(s["enemy"] for s in rows).items())) for k,rows in wave.get("branches",{}).items()})
            for actor in counts:seen[actor].append(n)
        if len(waves)!=row["waves"] or sum(sum(w.values()) for w in waves)!=row["direct"]:raise ValueError(gid+" totals")
        for actor in seen:current["appearances"][actor].append(gid)
        current["levels"][gid]={"waves":waves,"branch_waves":branch_waves,"by_actor":dict(seen)}
    return json.dumps(current,ensure_ascii=False,separators=(",",":"),sort_keys=True)+"\n"
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--write",action="store_true");args=parser.parse_args()
    out=BOOK/"m11_index.json"; value=build()
    if args.write:out.write_text(value,encoding="utf-8",newline="\n")
    elif not out.exists() or out.read_text(encoding="utf-8")!=value:raise SystemExit("out of date")
    j=json.loads(value);print("M11 book:",len(j["levels"]),"maps,",sum(len(v["waves"]) for v in j["levels"].values()),"waves;",len(j["appearances"]),"direct actor identifiers")
