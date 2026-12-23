"""Read-only audit of native M3-2 seasonal captures. No game launch or data writes.
Usage: python -X utf8 tools/check_m32_atmosphere.py [tmp/checks]
Missing capture is UNTESTED, missing/inconsistent native evidence is FAIL.
"""
from __future__ import annotations
import sys, json
from pathlib import Path

ZONES = (3,1,2,5,4,2,5,6,6,1,3,4)
SEASONS = ("", "spring","summer","autumn","forest","snow","ancient")

def check(folder:Path)->dict:
    runs={}
    for path in sorted(folder.glob("m32-P*/m32_play.json"),key=lambda p:p.stat().st_mtime):
        try:
            data=json.loads(path.read_text(encoding="utf-8-sig"))
        except (UnicodeError,ValueError,OSError):
            continue
        ready=data.get("ready",{})
        if ready.get("native") and data.get("complete") and ready.get("sample"):
            # Report natural and artificial separately; never infer either from a still.
            runs[(ready["sample"],bool(ready.get("stress")))] = (path,data)
    result={}
    for i,z in enumerate(ZONES,1):
        sample=f"P{i:02}"
        for stress in (False,True):
            arm=sample+("/pressure" if stress else "/natural")
            if (sample,stress) not in runs:
                result[arm]={"status":"UNTESTED"};continue
            path,data=runs[(sample,stress)]; failures=[]
            obs={s["moment"]:s["atmosphere"] for s in data.get("steps",[]) if isinstance(s,dict) and s.get("atmosphere")}
            if not obs: result[arm]={"status":"FAIL","reason":"missing live environment probe","source":str(path)};continue
            def require(test,note):
                if not test:failures.append(note)
            name=SEASONS[z]
            prep=obs.get("prep",{}); timings=[s for k,s in obs.items() if k.startswith("t+")]
            require(len(timings)>=3,"too few live samples")
            require(obs.get("paused",{}).get("paused") and "restart" in obs,"pause / real restart missing")
            require(all(s.get("visual_id")==f"s74_{name}_region" and s.get("mode")==name and s.get("region")==f"region-{z:02}" for s in obs.values()),"biome/visual_id mismatch")
            paused=obs.get("paused",{}); later=obs.get("paused_later",{})
            require(later.get("paused") and paused.get("clock") is not None and paused.get("clock")==later.get("clock"),"native ambience advanced during pause")
            require(obs.get("reduced_motion",{}).get("reduce_motion") is True and obs.get("motion_restored",{}).get("reduce_motion") is False,"reduced-motion/restore missing")
            tracks=("","sweet_shade_in_summer_noon.mp3","constellation_journey.mp3","sunset.mp3","melty_night.mp3","snow_puppet.mp3","hidden_land.mp3")
            require(any(str(s.get("music","")).endswith(tracks[z]) for s in obs.values()),"actual regional BGM binding missing")
            require(len(list(path.parent.glob("04-live-*.png")))>=3 and (path.parent/"01-scene.png").is_file(),"actual screenshots missing")
            require(not data.get("failures"),"gallery contains failed assertions")
            if stress:require((path.parent/"03-artificial-full.png").is_file(),"full-roster evidence missing")
            extra={}
            if sample=="P06":
                extra["gates"]=prep.get("gate_count")
                require(all(s.get("gate_count")==2 for s in obs.values()),"shared sluice lanes drew more/less than two physical inlet badges")
            if name in ("spring","forest"):
                bugs=prep.get("insects",{});extra["insects"]=bugs.get("count")
                require(bugs.get("count",0)>0 and bugs.get("perches",0)>=2,"no insects on real perches")
                require(len({str(s.get("insects",{}).get("positions")) for s in timings})>1,"no observed flight")
                if name=="forest":
                    extra["torches"]=len(prep.get("torches",[]));require(extra["torches"]>=1 and prep.get("torch_atlas"),"torch flames missing")
                else:require(prep.get("petals",0)>0,"no petals")
            elif name=="snow":
                for key in ("stars","pines","squirrels","winter_tier"):extra[key]=prep.get(key)
                require(3<=prep.get("stars",0)<=5 and prep.get("pines",0)>0,"missing festival trees")
                require(3<=prep.get("squirrels",0)<=5 and prep.get("squirrel_status")=="ok","no functional shelter graph")
                require(prep.get("snow") and prep.get("winter_tier") in (0,1,2),"missing snow")
                require(len({str(s.get("squirrel_positions")) for s in timings})>1,"no squirrel motion sampled")
                extra["bounces"]=max((s.get("squirrel_bounces",0) for s in timings),default=0)
            elif name=="summer":
                life=prep.get("summer_life",{});extra["dragonflies"]=life.get("dragonflies")
                require(life.get("dragonflies",0)>0,"no actual dragonflies")
                require(len({str(s.get("summer_life",{}).get("roam_positions")) for s in timings})>1,"no observed flight")
            elif name=="autumn":
                wind=timings[-1].get("autumn",{}) if timings else {}
                require(wind.get("configured") and wind.get("effect")=="harvest_wind","no native harvest wind")
            elif name=="ancient":
                fog=timings[-1].get("fog",{}) if timings else {}
                require(fog.get("textures",0)>0 and fog.get("active_patches",0)>0,"no live mist")
            result[arm]={"status":"FAIL" if failures else "PASS","source":str(path),"notes":failures,"evidence":extra}
    return result

if __name__=="__main__":
    rows=check(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/"tmp/checks")
    print(json.dumps(rows,ensure_ascii=False,indent=2))
    required=["P%02d/natural"%i for i in range(1,13)]
    absent_natural=any(rows[k]["status"]=="UNTESTED" for k in required)
    absent_region_pressure=any(not any(rows["P%02d/pressure"%i]["status"]=="PASS" for i,v in enumerate(ZONES,1) if z==v) for z in range(1,7))
    raise SystemExit(1 if any(row["status"]=="FAIL" for row in rows.values()) else 2 if absent_natural or absent_region_pressure else 0)
