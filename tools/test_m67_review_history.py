"""Exercise batch rollback across real G history files in a disposable local catalogue. No production writes."""
import json,shutil,time,os
from pathlib import Path
import m67_review as rev
from m45_contract import canonical,digest
from m67_freeze import verify_m67
def main():
    src=rev.FROZEN;d=rev.ROOT/"tmp/checks"/("m67-review-history-"+str(time.time_ns()));d.mkdir()
    for name in ("APPDATA","LOCALAPPDATA","TEMP","TMP"):
        dest=d/"isolation"/name;dest.mkdir(parents=True);os.environ[name]=str(dest)
    cat=d/"catalog";(cat/"history").mkdir(parents=True);log=d/"events";g="G006";other="G035"
    latest=rev.read(src/(g+".json"));files=sorted((src/"history").glob(g+"-*.json"))
    hist=next((rev.read(f),f) for f in files if rev.read(f)["candidate_id"]!=latest["candidate_id"])
    old,oldpath=hist;verify_m67(old);verify_m67(latest)
    side=rev.read(src/(other+".json"));(cat/(other+".json")).write_bytes(canonical(side));inst=rev.Review(log)
    def install(c):
        idx={"files":{g:g+".json",other:other+".json"},"briefs":{g:{"candidate_id":c["candidate_id"]},other:{"candidate_id":side["candidate_id"]}}}
        (cat/(g+".json")).write_bytes(canonical(c));(cat/"index.json").write_bytes(canonical(idx))
    rev.FROZEN=cat
    try:
        install(old);begin=inst.checkpoint("old registry")
        orig_sha=rev.hashfile(cat/(g+".json"));install(latest)
        now=inst.checkpoint("new registry");assert orig_sha!=rev.hashfile(cat/(g+".json"))
        count=len(inst.history());failed=False
        try:inst.rollback(begin["event_id"])
        except ValueError:failed=True
        assert failed and len(inst.history())==count and inst.selected()=={}
        shutil.copyfile(oldpath,cat/"history"/oldpath.name);inst.rollback(begin["event_id"])
        old_rev=inst.selected()[g]
        assert inst.raw(g,old_rev)==old and inst.raw(g)==latest and other not in inst.selected()
        inst.rollback(now["event_id"]);assert inst.selected()=={}
        record={"scope":"isolated two-level registry using two actual archived G006 candidates and an unchanged G035; not a production rollback","old_candidate":old["candidate_id"],"new_candidate":latest["candidate_id"],"source_history":str(oldpath.relative_to(rev.ROOT)),"checks":["missing archive atomically rejects and preserves all prior decisions","restore selects verified archived G, unchanged G035 does not fork","updated production file remains intact","restore latest snapshot returns all pointers to current production"],"failures":[]}
        (d/"proof.json").write_bytes(canonical(record));print(d.relative_to(rev.ROOT),record["old_candidate"],record["new_candidate"])
    finally:rev.FROZEN=src
if __name__=="__main__":main()
