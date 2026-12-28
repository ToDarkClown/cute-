"""Strict independent M12 audit after the escort-label fixture finding.
Never overwrite raw native receipts. The original 300 is a single signed set;
the separately re-run escort checks carry their own probe signature.
"""
import json,copy,csv,io,sys
from hashlib import sha256
from pathlib import Path
from collections import Counter,defaultdict
import m12_wave_witness as wave
import m12_benefit_audit as benefit
import m9_qa_summary as common
import m12_effective as effective
R=wave.ROOT; D=R/"tmp/checks/m12-final-serial-20261228"; DOC=R/"design/garden-guard/m12"
def read(p):return json.loads(Path(p).read_bytes())
def h(p):return sha256(Path(p).read_bytes()).hexdigest()
def need(x,m):
 if not x:raise ValueError(m)
def raw(name):
 i=read(D/name/"index.json");out=[]
 need(i["completed_jobs"]==i["total_jobs"],(name,"incomplete index"))
 for fold in i["folders"]:
  p=Path(fold)/"m12_qa_runner.json";d=read(p);b=read(p.parent/"model-build.json")
  need(d["complete"] and d["jobs_done"]==d["jobs_total"] and b["start"]==b["finish"]==i["source"],(name,"receipt signature mismatch"))
  for r in d["results"]:
   packet_path=next(p.parent.glob("*-"+r["level"]+"-"+r["policy"]))
   f=packet_path/"candidate.json";e=packet_path/"effective.json"
   need(h(f)==r["candidate_sha"] and h(e)==r["effective_sha"],(name,r["level"],"packet hash mismatch"))
   c,ef=read(f),read(e)
   need(c["candidate_id"]==r["candidate_id"] and ef["effective_id"]==r["effective_id"] and ef["m12"]==r["m12"],(name,r["level"],"packet identity"))
   need(ef["m12"]["scripts"]==effective._modules(),(name,r["level"],"actual runtime drift"))
   out.append((r,p,i["source"]["sha256"],c))
 return out
def verify_escort(r,c):
 need(c["goal"]["kind"]=="escort",(r["level"],"not escort"))
 plan=c["goal"]["special"]["wave_plan"]
 labels=[str(x["label"]) for x in plan]
 need([x["wave"] for x in plan]==list(range(1,r["wave_count"]+1)) and labels==r["m12_display"]["wave_names"] and all(labels),(r["level"],"real native station labels don't match signed goal"))
 return labels
def reconcile(old,repeat,scope):
 new={r["level"]:(r,p,sha,c) for r,p,sha,c in repeat};bad={}
 for r,p,sha,c in old:
  if r["gate_failures"]:
   expected=["M12 display-only wave title "+str(i+1) for i in range(r["wave_count"])]
   need(r["gate_failures"]==expected and not r["technical_pass"],(scope,r["level"],"unexpected original gate"))
   labels=verify_escort(r,c)
   n,np,nsha,nc=new[r["level"]]
   need(n["technical_pass"] and not n["gate_failures"] and n["candidate_sha"]==r["candidate_sha"] and n["effective_sha"]==r["effective_sha"] and sha!=nsha,(scope,r["level"],"retest did not prove same actual runtime"))
   need(verify_escort(n,nc)==labels,(scope,r["level"],"labels changed"))
   if scope=="qualify":need(r["qualification"]==n["qualification"],(scope,r["level"],"qualification facts changed"))
   if scope=="battle":need(r["result"]==n["result"],(scope,r["level"],"battle facts changed"))
   bad[r["level"]]={"old_receipt":p.relative_to(R).as_posix(),"new_receipt":np.relative_to(R).as_posix(),"old_probe_sha":sha,"new_probe_sha":nsha,"correct_signed_station_labels":labels,"scope":scope}
 need(set(bad)==set(new),(scope,"exact retest set"))
 return bad
def adjudicate(r,bad):
 if r["level"] not in bad or not r["gate_failures"]:return r
 q=copy.deepcopy(r);q["technical_pass"]=True;q["gate_failures"]=[]
 return q
def output_csv(rows,path):
 buf=io.StringIO(newline="");writer=csv.DictWriter(buf,fieldnames=list(rows[0]));writer.writeheader()
 for row in rows:writer.writerow({k:json.dumps(v,ensure_ascii=False,separators=(",",":")) if isinstance(v,(dict,list)) else v for k,v in row.items()})
 path.write_bytes(buf.getvalue().encode("utf-8-sig"))
def main():
 old=raw("all_qualification");new=raw("escort_qualification");qfix=reconcile(old,new,"qualify")
 dual=raw("dual_load");d_fix=reconcile(dual,raw("escort_dual_load"),"dual")
 b_orig=[z for p in D.glob("*/index.json") if p.parent.name.startswith("battle_") or p.parent.name=="alt_g006_291" for z in raw(p.parent.name)]
 bfix=reconcile([z for z in b_orig if z[0]["gate_failures"]],raw("escort_normal"),"battle")
 seen=set();waves=[];assertions=0
 for r,p,sha,c in old:
  need(r["level"] not in seen,"duplicate original G")
  seen.add(r["level"]);assertions+=int(r["assertion_count"])
  q=adjudicate(r,qfix);waves.extend(wave.qualify(q,p.relative_to(R).as_posix(),"m12"))
 need(seen=={f"G{i:03d}" for i in range(1,301)},"300 exact maps")
 good=[(adjudicate(r,bfix),p,sha) for r,p,sha,c in b_orig]
 audit=benefit.audit(good);d=D/"normal_summary";d.mkdir(exist_ok=True)
 (d/"m12_benefit_audit.json").write_text(json.dumps(audit,ensure_ascii=False,indent=1),encoding="utf8")
 output_csv(waves,DOC/"M12-300关真实出生独立复核.csv")
 summary=dict(original_source=next(iter({x[2] for x in old})),corrected_probe_source=next(iter({x[2] for x in new})),actual_runtime_files=len(effective._modules()),maps=len(seen),original_assertions=assertions,original_raw_failure_cases=len(qfix),original_wrong_label_assertions=sum(len(x["correct_signed_station_labels"]) for x in qfix.values()),wave_count=len(waves),direct=sum(x["actual_direct"] for x in waves),same_mouth=sum(x["same_mouth"] for x in waves),unforced_frames=sum(x["unforced_frames"] for x in waves),max_delay=max(x["max_delay"] for x in waves),normal=len(good),wins=sum(r["result"]["outcome"]=="victory" for r,p,sha in good),normal_maps=len({r["level"] for r,p,sha in good}),failed_maps=sorted(g for g in {r["level"] for r,p,sha in good} if not any(r["level"]==g and r["result"]["outcome"]=="victory" for r,p,sha in good)),proven_routes=audit["distinct_routes_with_paid_real_lower_bound"],corrected_qualification=qfix,corrected_dual=d_fix,corrected_battle=bfix)
 (d/"reconciled.json").write_text(json.dumps(summary,ensure_ascii=False,indent=2),encoding="utf8")
 rows=[common.battle_stats({**r,"receipt":p.relative_to(R).as_posix(),"model_sha":sha}) for r,p,sha in good]
 # Full native outcomes and grain transactions, distinguish strategy defeat from technical gates.
 (d/"normal.json").write_text(json.dumps({"scope":"raw M12 original signed normal grain results, escort label independently reconciled","battles":rows,"failed_maps":summary["failed_maps"]},ensure_ascii=False,indent=1),encoding="utf8")
 print(json.dumps({k:v for k,v in summary.items() if not k.startswith("corrected")},ensure_ascii=False))
 print("route selected/E1/E2/paid_real")
 for k,v in audit["by_route"].items():print(k,*[v[n] for n in ("selected","E1","E2","paid_real_lower_bound")])
if __name__=="__main__":main()
