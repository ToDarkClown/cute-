"""M10 isolation offline projection: no changes to map, waves, or gameplay budget."""
import json,sys,hashlib
from pathlib import Path
from m67_effective import FROZEN
from m9_effective import prepare as m9_prepare
from m10_effective import prepare as m10_prepare
from m45_contract import digest
def main():
    failures=[];count=0;waves=0;spawns=0;duals=0
    for n in range(1,301):
        gid=f"G{n:03d}";source=json.loads((FROZEN/(gid+".json")).read_bytes())
        try:
            a,base=m9_prepare(source);b,ten=m10_prepare(source);c,old=m10_prepare(source,old_spacing=True)
            assert a==b==c, "candidate changed"
            for key in ("native","wave","goal","scene","m8","m9"):
                assert base.get(key)==ten.get(key)==old.get(key),key
            assert ten["m10"]["old_spacing"] is False and old["m10"]["old_spacing"] is True
            assert len({base["effective_id"],ten["effective_id"],old["effective_id"]})==3
            assert ten["m10"]["base_m9_effective_id"]==base["effective_id"]
            assert ten["m10"]["wave_sha256"]==base["m9"]["wave_sha256"]
            if 31<=n<=99:
                _,dual=m10_prepare(source,early_dual=True)
                assert dual["native"]==ten["native"] and dual["m10"]["profile_tag"]=="m10-early-dual" and dual["effective_id"]!=ten["effective_id"]
                duals+=1
            ws=ten["native"]["wave_spawns"]; waves+=len(ws);spawns+=sum(map(len,ws));count+=1
        except Exception as e:failures.append([gid,str(e)])
    source=json.loads((FROZEN/"G031.json").read_bytes())
    denied=0
    for f in (
        lambda:m10_prepare(source,"live",{"experiment":"m9"}),
        lambda:m10_prepare(source,"C",{"experiment":"m10"}),
        lambda:m10_prepare(source,"live",{"experiment":"m10"},old_spacing=True),
        lambda:m10_prepare(source,"live",{"experiment":"m10-old-spacing"}),
        lambda:m9_prepare(source,"live",{"experiment":"m10"}),
    ):
        try:f();failures.append(["cross_domain","unexpected accepted"])
        except ValueError:denied+=1
    print(json.dumps({"scope":"offline candidate and effective payload before/after same native wave data; no battle outcome","maps":count,"waves":waves,"planned_direct":spawns,"early_dual":duals,"rejected_cross_domain":denied,"failures":failures},ensure_ascii=False,indent=2))
    return int(bool(failures))
if __name__=="__main__":sys.exit(main())
