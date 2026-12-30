"""Generate/read-back the M19 recognition projection; inputs are formal map & packet bytes."""
import argparse, gzip, hashlib, json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "game/data/m14"
DEST = ROOT / "game/scripts/garden_guard/m19/honor_index.gd"

def project():
    index = json.loads((DATA / "index.json").read_bytes())
    plan = json.loads((DATA / "runtime/m67_plan.json").read_bytes())
    catalog, regions, bosses, inputs = {}, {}, {}, hashlib.sha256()
    for gid, entry in sorted(index["maps"].items()):
        def load(which):
            info = entry[which]
            buf = (ROOT / "game" / info["path"].removeprefix("res://")).read_bytes()
            assert hashlib.sha256(buf).hexdigest() == info["sha256"], (gid,which)
            return json.loads(gzip.decompress(buf))
        m, p = load("map"), load("packet")
        region = entry["region"]
        assert gid == m["id"] == p["id"] and region == m["brief"]["region"] == plan["maps"][gid]["region"]
        regions[region] = m["brief"]["region_title"]
        boxes = m["goal"].get("boxes", {})
        feet = m["goal"].get("box_footprints", {})
        assert set(boxes) == set(feet) and all(len(v) in (1,4) for v in feet.values())
        assert sorted(set(c for v in feet.values() for c in v)) == sorted(set(p["native"]["treasure_cells"])), gid
        catalog[gid] = [region, sorted(boxes)]
        if entry["kind"] == "boss":
            spec = p["goal"]["special"]
            bosses[gid] = [spec["boss"]["id"],spec["enemy"],int(spec["boss_wave"]),str(p["m67"]["boss_pattern"][1])]
            assert bosses[gid][0] == m["brief"]["boss_config"]["id"]
        inputs.update((gid + "|" + region + "|" + ",".join(sorted(boxes)) + "|" + str(bosses.get(gid, "")) + "\n").encode())
    assert len(catalog)==300 and sum(len(p[1]) for p in catalog.values())==891 and len(regions)==6
    assert len(bosses)==14 and len(set(p[0] for p in bosses.values()))==6
    def gd(obj): return json.dumps(obj, ensure_ascii=False, separators=(",",":"))
    def mapping(obj): return "{\n" + "".join("\t"+gd(k)+":"+gd(v)+",\n" for k,v in obj.items())+"}"
    return ('extends RefCounted\n## Generated from verified formal map/packet inputs by tools/m19_honor_index.py. Do not edit.\n'
            + 'const INPUT_SHA := ' + gd(inputs.hexdigest()) + '\nconst REGIONS := ' + mapping(regions)
            + '\nconst MAPS := ' + mapping(catalog) + '\nconst BOSSES := ' + mapping(bosses) + '\n')

def main():
    ap=argparse.ArgumentParser(); ap.add_argument("--write",action="store_true");args=ap.parse_args()
    data=project().encode("utf-8")
    if args.write:
        DEST.parent.mkdir(parents=True,exist_ok=True); DEST.write_bytes(data)
    assert DEST.read_bytes()==data, "M19 honor index stale; audit formal data before regeneration"
    print("300 maps / 6 regions / 891 unique caches / 14 boss nodes / 6 identities. sha256",hashlib.sha256(data).hexdigest())
if __name__=="__main__": main()
