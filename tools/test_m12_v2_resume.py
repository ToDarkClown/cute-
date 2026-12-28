"""Resume a copy of the actual prior M12 V1 test journey checkpoint.
Never read or write the owner's real save. Uses current native --continue.
"""
import hashlib,json,os,runpy,shutil,sys,time
from pathlib import Path
import play_m67 as player
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 root=player.ROOT
 source=root/"tmp/checks/m12-live-course-1798395672625279500/isolated-progress.json"
 if not source.is_file() or not player.play_m3.idle():raise RuntimeError("prior isolated V1 course missing, or Godot present")
 before=digest(source);old=json.loads(source.read_bytes())
 assert old["schema"]=="m67.isolated-profile/1" and old["experiment"]=="m12" and old["current"]=="G004"
 work=root/"tmp/checks"/("m12-v2-v1-resume-"+str(time.time_ns()));work.mkdir()
 slot=work/"isolated-progress.json";shutil.copy2(source,slot)
 assert digest(slot)==before
 run0,cur0,argv0=player.rt.run,player.current,sys.argv[:]
 results=[]
 def driver(name,visible,extra,timeout):
  assert name=="m67_play" and visible and "--m12" in extra and "--m12-art-v1" not in extra
  out=Path(os.environ["GARDEN_GUARD_REPORT_DIR"])
  try:run0("m67_journey",visible=True,extra=extra+["--journey=m11-resume"],timeout=210)
  finally:
   if not player.play_m3.idle():raise RuntimeError("Godot did not exit")
  row=player.read(out/"m67_journey.json")
  assert row["complete"] and not row["failures"] and row["ready"]["resumed"] and row["ready"]["id"]=="G004"
  shutil.copy2(out/"m67_journey.json",out/"m67_play.json")
  results.append({"folder":out.as_posix(),"ready":row["ready"],"checks":row["steps"]})
 try:
  player.current=lambda:slot
  player.rt.run=driver
  sys.argv=["play_m12.py","--continue"]
  runpy.run_module("play_m12",run_name="__main__")
  assert len(results)==1 and digest(source)==before
  new=json.loads(slot.read_bytes())
  # A real mission reopen increments its counter and appends the same selected route
  # (s5_model.gd); no other saved fields may change.
  route_id=old["profile"]["route_history"][-1]
  assert route_id.endswith(results[0]["ready"]["candidate_id"]),route_id
  expected=json.loads(json.dumps(old))
  expected["mission_counter"]+=1
  expected["profile"]["route_history"]=(old["profile"]["route_history"]+[route_id])[-24:]
  assert new==expected,{k for k in new.keys()|expected.keys() if new.get(k)!=expected.get(k)}
  out={"scope":"genuine prior V1 isolated G004 checkpoint copy; V2 default resume, original untouched","source":source.relative_to(root).as_posix(),"source_sha":before,"original_still_same":digest(source)==before,"result":results}
  (work/"resume.json").write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding="utf8")
  print("Actual V1 isolated save resumed on V2:",work)
 finally:
  player.rt.run=run0;player.current=cur0;sys.argv=argv0
if __name__=="__main__":main()
