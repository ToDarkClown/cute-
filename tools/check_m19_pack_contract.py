"""M19 opening: reproducible, read-only preflight. No Godot, player saves, or generated game data."""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
ORIGIN = "ec50f1d2e46ab4aa8f1b27e75bc6b07952c3c941"
APP = "game/scripts/garden_guard/s5_app.gd"
COLL = "game/scripts/garden_guard/s5_card_collection.gd"
WALLET = "game/scripts/garden_guard/economy/wallet.gd"
PACK = "game/scripts/card_pack/card_pack_opening.gd"
ECON = "game/data/economy_v3.json"


def lf(raw):
    return raw.decode("utf-8-sig").replace("\r\n", "\n")


def digest(v):
    return hashlib.sha256(v.encode("utf-8")).hexdigest()


def origin(f):
    return lf(subprocess.run(["git", "show", f"{ORIGIN}:{f}"], cwd=ROOT,
                             check=True, capture_output=True).stdout)


def current(f):
    return lf((ROOT / f).read_bytes())


def method(s, name):
    m = re.search(rf"^(?:static )?func {name}\(.*?(?=^(?:static )?func |\Z)", s, re.M | re.S)
    if not m:
        raise ValueError(name)
    return m[0].rstrip()


def verify():
    rows = []
    def ck(name, ok, **data):
        rows.append({"name": name, "ok": bool(ok), **data})
    baseline = json.loads(origin(ECON))
    now = json.loads(current(ECON))
    ck("existing 3 pack styles", set(now["packs"]) == set(baseline["packs"]) == {"normal", "premium", "deluxe"})
    for style, rule in now["packs"].items():
        for field in ["price", "weights", "pity", "pay", "name"]:
            ck(f"{style}/{field}", rule[field] == baseline["packs"][style][field], actual=rule[field])
    for key in ["opening", "card_page_per_star", "card_rules"]:
        ck(key, now[key] == baseline[key], actual=now[key])
    ids = [("game/scripts/garden_guard/s5_card_collection.gd", ["catalog","collect","roll_star","roll_pack_detail","pity_after","card_payout","page_reward","page_complete","pending_record","pending_total","restore_pending","valid_pending"]),
           (APP,["settle_card_pack","mark_card_dex_pages_viewed"]),
           (WALLET,["credit","spend"])]
    for src,names in ids:
        for fn in names:
            old, new = method(origin(src),fn),method(current(src),fn)
            ck(f"untouched authoritative {fn}", old==new, sha256=digest(new))
    body = method(current(APP),"purchase_card_pack")
    path = ["flush_save()", "model.Wallet.spend", "CardCollection.collect", "CardCollection.pending_record", ".record_purchase(profile, payload)", "model.commit_economy(before)", 'return {"payload":payload}']
    order = [body.find(x) for x in path]
    ck("authoritative transaction and M19 mark precede presentation",min(order)>=0 and order==sorted(order),sequence=path)
    mrk = current("game/scripts/garden_guard/m19/album_marks.gd")
    ck("mark module has no currency/economy/file/engine action",not re.search(r"\b(?:Wallet|FileAccess|DirAccess|OS|Engine|commit_economy)\b",mrk))
    for f in [PACK,"game/scripts/card_pack/m19_pack_notes.gd","game/scripts/card_pack/m19_pack_view.gd","game/scripts/garden_guard/m19/album_marks.gd"]:
        src = current(f)
        for target in sorted(set(re.findall(r'preload\("(res://[^"]+)"\)',src))):
            ck(f"dependency {f.split('/')[-1]} -> {target}",(ROOT / 'game' / target.removeprefix('res://')).is_file())
    return {"scope":"Static authoritative-source/metadata checks only; no simulated or live Godot actions.",
            "baseline":ORIGIN,"checks":rows,"passed":sum(x["ok"] for x in rows),"failed":sum(not x["ok"] for x in rows)}


if __name__ == "__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--report",type=Path)
    opts=p.parse_args()
    result=verify()
    if opts.report:
        opts.report.write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(f"M19 pack static: {result['passed']} passed; {result['failed']} failed")
    for x in result['checks']:
        if not x['ok']: print("FAIL",x['name'])
    raise SystemExit(bool(result["failed"]))
