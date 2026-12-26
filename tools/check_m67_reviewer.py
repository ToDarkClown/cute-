"""Serial, actual local HTTP acceptance. No Godot, no external service, no real review writes."""
import argparse,collections,gzip,hashlib,json,os,subprocess,sys,time,traceback
from pathlib import Path
from urllib.request import urlopen,Request
from urllib.error import HTTPError
from m45_contract import ROOT,digest
from m67_freeze import verify_m67
from m67_effective import FROZEN,prepare
def main():
    args=argparse.ArgumentParser();args.add_argument("--all-profiles",action="store_true");args=args.parse_args()
    tag="m45-review-qa-m67-http-"+str(time.time_ns());dest=ROOT/"tmp/checks"/tag;dest.mkdir(parents=True)
    env={**os.environ,"PYTHONDONTWRITEBYTECODE":"1"}
    for k in ("TEMP","TMP","LOCALAPPDATA","APPDATA"):
        q=dest/"isolation"/k;q.mkdir(parents=True);env[k]=str(q)
    server=subprocess.Popen([sys.executable,"-B","-X","utf8","tools/m45_review.py","--no-browser","--qa-root",tag],cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.PIPE,encoding="utf8",creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
    checks=[];errors=[];observations=[];ids=[];revisions=[];counts=collections.Counter();records=[]
    def ck(v,label):
        if not v:raise AssertionError(label)
        checks.append(label)
    try:
        uri=server.stdout.readline().strip().split()[-1];token=""
        def api(name,data=None,expected=200,auth=True):
            hdr={"Content-Type":"application/json","Accept-Encoding":"gzip"}
            if token and auth:hdr["X-Review-Token"]=token
            if data is not None:hdr["Origin"]=uri.rstrip("/")
            req=Request(uri+"api/"+name,data=None if data is None else json.dumps(data).encode(),headers=hdr)
            try:
                with urlopen(req,timeout=140) as resp:
                    assert resp.status==expected,(name,resp.status,expected)
                    body=resp.read();return json.loads(gzip.decompress(body) if resp.getheader("Content-Encoding")=="gzip" else body)
            except HTTPError as ex:
                if ex.code!=expected:raise
                return ex.read()
        session=api("session");token=session["token"];ck(len(session["frozen"])>=30,"existing Q01-Q30 freeze index retained")
        listing=api("m67/list");ck(listing["registered"]==300 and listing["slots"]==300,"300 actual frozen Gs");idx=listing["rows"];ck([r["id"]for r in idx]==["G%03d"%i for i in range(1,301)],"contiguous ordered IDs")
        ck(len({r["candidate_id"]for r in idx})==300 and all(r["source"]=="registered_frozen" for r in idx),"unique candidates and no placeholders")
        ck(set(collections.Counter(r["region"]for r in idx).values())=={50},"six complete regions");ck(sum(bool(r["fun"]) for r in idx)==34,"34 catalogue shapes marked as candidates, not owner-approved")
        for r in idx:
            g=r["id"];c=api("m67/thumb?g="+g)["data"];verify_m67(c)
            assert digest(c)==r["candidate_sha"] and c["candidate_id"]==r["candidate_id"]
            ck(json.loads((FROZEN/(g+".json")).read_bytes())==c,g+" real frozen thumbnail")
            for profile in ("C","A","D") if args.all_profiles else ("C",):
                t=api("m67/item",{"level":g,"profile":profile});e=prepare(c,profile)[1]
                assert t["effective"]==e and t["effective_id"]==e["effective_id"] and t["runtime"]["growth_hash"]==e["m67"]["growth_hash"]
                assert t["candidate"]["wave_totals"]==[len(w) for w in e["native"]["wave_spawns"]]
                assert t["command"].endswith(g+" --profile "+profile)
                ct={k:len(v) for k,v in t["receipts"].items() if isinstance(v,list)}
                for k,n in ct.items():counts[k]+=n
                records.append({"g":g,"profile":profile,"candidate_id":c["candidate_id"],"effective":e["effective_id"],"growth_hash":e["m67"]["growth_hash"],"waves_sha":digest(e["native"]["wave_spawns"]),"evidence_counts":ct})
            ids.append(g)
            if len(ids)%50==0:print("ACTUAL HTTP level profiles",len(ids),len(records),flush=True)
        ids0={r["id"]:r["candidate_sha"]for r in idx}
        base=api("m67/checkpoint",{"label":"isolated automated QA"})
        def note(g,rev,v):return api("m67/note",{"level":g,"revision":rev,"profile":"C","verdict":v,"comment":"Automated QA annotation in isolated test root; not human play or approval."})
        n=note("G006",None,"favorite")
        def make(g,layer,its):
            for i in its:
                key=api("m67/generate",{"level":g,"layer":layer,"iteration":i})["job"]
                for _ in range(600):
                    j=api("job/"+key)
                    if j["status"]!="running":break
                    time.sleep(.16)
                if j["status"]=="done":
                    val=j["result"];revisions.append({"g":g,"layer":layer,"revision":val["revision"],"proof":val["event"]["proof"]});return val["revision"]
                observations.append({"g":g,"layer":layer,"iteration":i,"reason":j.get("message")})
            return None
        branch=None
        for g,layer in (("G006","atmosphere"),("G006","scene"),("G006","treasure"),("G035","seal"),("G006","full")):
            v=make(g,layer,(2,1,3,4));ck(bool(v),"bounded real branch accepted "+g+"/"+layer)
            new=api("m67/item",{"level":g,"revision":v,"profile":"C"});old=api("m67/thumb?g="+g)["data"]
            ck(new["candidate"]["candidate_sha"]!=ids0[g] and not new["registered"] and not new["receipts"]["routine"] and new["command"] is not None,layer+" separate signature + no inherited wins")
            if layer!="full":ck(new["data"]["route"]==old["route"] and new["data"]["wave"]==old["wave"],layer+" does not change road or wave")
            else:ck(old["route"]["fingerprint"]!=new["data"]["route"]["fingerprint"],"full producer changed actual route")
            if layer=="atmosphere":branch=v
        api("m67/select",{"level":"G006","revision":branch});n2=note("G006",branch,"revise")
        v=api("m67/list")["rows"][5];ck(v["source"]=="review_branch" and [z["verdict"]for z in v["current_notes"]]==["revise"],"new branch does not inherit favorite")
        api("m67/rollback",{"event_id":base["event_id"]})
        v=api("m67/list")["rows"][5];ck(v["source"]=="registered_frozen" and v["candidate_sha"]==ids0["G006"] and len(v["notes"])==2 and v["current_notes"][0]["event_id"]==n["event_id"],"rollback restores old identity, keeps old and new human decisions")
        ck(bool(api("m67/note",{"level":"G006","profile":"C","verdict":"favorite","comment":"stale test","expected_sha":"old-no-longer-fits"},400)),"stale client decision rejected without relabelling it onto a regenerated map")
        ck(bool(api("m67/item",{"level":"G000"},400)) and bool(api("m67/select",{"level":"G006"},403,False)),"bad G and unsigned decision rejected")
    except Exception as exc:errors.append(traceback.format_exc())
    finally:
        server.terminate()
        try:server.wait(timeout=8)
        except subprocess.TimeoutExpired:server.kill();server.wait(timeout=8)
        report={"scope":"actual localhost HTTP; no Godot, owner play, or independent QA","checked_at_utc":time.time(),"checks":checks,"errors":errors,"levels":ids,"signed":records,"evidence_counts":dict(counts),"absent_in_index":300-len(ids),"revisions":revisions,"observed_rejections":observations}
        (dest/"http-proof.json").write_text(json.dumps(report,ensure_ascii=False,indent=1),"utf8")
        print(json.dumps({"evidence":str(dest/"http-proof.json"),"real_levels":len(ids),"profile_packets":len(records),"checks":len(checks),"revisions":len(revisions),"errors":errors},ensure_ascii=False),flush=True)
    return bool(errors)
if __name__=="__main__":raise SystemExit(main())
