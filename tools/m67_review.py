"""Read-only M6/M7 catalogue + append-only review branches. Formal and V5 trees never written."""
from __future__ import annotations
import json, hashlib, re, time, threading, copy
from pathlib import Path
from collections import Counter
from functools import lru_cache
from m45_contract import canonical, digest
from m67_freeze import verify_m67 as verify
from m67_map_audit import fun_status
ROOT=Path(__file__).resolve().parents[1]
FROZEN=ROOT/"game/tests/m67_frozen"
PLAN=ROOT/"game/tests/m67_plan.json"
RECEIPTS=ROOT/"tmp/checks/m67-qa-index.json"
IDS=tuple(f"G{i:03}" for i in range(1,301))
REGIONS=("spring","summer","autumn","forest","snow","ancient")
REVISION=re.compile(r"G[0-9]{3}-[0-9a-f]{32}\.json")
def read(p):
    return json.loads(p.read_bytes())
def checked_path(root,name):
    if not isinstance(name,str) or Path(name).name!=name or not re.fullmatch(r"[A-Za-z0-9_-]+\.json",name):
        raise ValueError("Invalid review candidate filename")
    p=root/name
    if p.resolve().parent!=root.resolve() or p.is_symlink() or not p.is_file():
        raise ValueError("Missing candidate or unsafe path")
    return p
def ref(g):
    if g not in IDS:raise ValueError("Unknown G identifier")
    return g
def hashfile(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def write_new(p,obj):
    p.parent.mkdir(parents=True,exist_ok=True)
    b=canonical(obj)
    try:
        with p.open("xb") as f:f.write(b)
    except FileExistsError:
        if p.read_bytes()!=b:raise ValueError("Immutable review object already exists with different content")
def index():
    f=FROZEN/"index.json"
    return read(f) if f.is_file() else {}
def plan_rows():
    rows=read(PLAN) if PLAN.is_file() else {}
    r=rows.get("maps",rows.get("levels",{}))
    if isinstance(r,list):return {x.get("id",x.get("gid",x.get("level"))):x for x in r}
    return r if isinstance(r,dict) else {}
def norm_cells(c): 
    xy=[(int(k)%15,int(k)//15) if isinstance(k,int) else tuple(k) for k in c["route"].get("road_cells",[])]
    return xy
def bitmasks(c):
    pts=norm_cells(c)
    if not pts:return [0]
    masks=set()
    for swap in (False,True):
        for sx in (1,-1):
            for sy in (1,-1):
                coords=[(x*sx,y*sy) if not swap else (y*sx,x*sy) for x,y in pts]
                minx=min(x for x,y in coords);miny=min(y for x,y in coords)
                masks.add(sum(1<<(16*(y-miny)+x-minx) for x,y in set(coords)))
    return sorted(masks)
def resemblance(a,b):
    if not a or not b:return 0
    ma=a[0]
    return max((ma & mb).bit_count()/max(1,(ma | mb).bit_count()) for mb in b)
def landscape(c):
    return Counter(str(s[0]) for s in c["scene"].get("props",[]) if s) # include original art alias ids, not shifted group ids.
def signature(c):
    return digest(c["wave"]["waves"])
def candidate_row(c):
    q=c["brief"];route=c["route"];goal=c["goal"];scene=c["scene"];waves=c["wave"]["waves"]
    kinds=[]
    for w in waves:
        counts=Counter(str(a["enemy"]) for a in w.get("spawns",[]))
        kinds.append(dict(sorted(counts.items())))
    special=goal.get("special") or {}
    fun=fun_status(c)
    return {"id":q["source"],"fun_review":fun,"source":"registered_frozen","candidate_id":c["candidate_id"],"candidate_sha":digest(c),
            "title":q.get("title"),"region":q.get("region"),"kind":special.get("kind",goal.get("kind",q.get("goal_kind"))),
            "difficulty":q.get("difficulty"),"family":route.get("family"),"family_label":route.get("family_label"),"lengths":route.get("lengths"),
            "mouths":len(route.get("mouths",[])),"scene_group_count":len(scene.get("groups",[])),
            "scene_fingerprint":digest(sorted(landscape(c).items())),"seals":goal.get("seals",[]),
            "advantages":c.get("report",{}).get("advantages",[]),"free":len(scene.get("free_cells",[])),
            "wave_count":len(waves),"wave_totals":[len(w.get("spawns",[])) for w in waves],"wave_counts":kinds,
            "tactical_screen":c.get("report",{}).get("geometry_similarity",{}),"tactical_signature":c.get("report",{}).get("tactical_signature",{}),"wave_families":[w.get("family") for w in waves], "wave_family":c["wave"].get("family"),"waves_sha":signature(c),"composition_sha":digest(kinds),
            "mechanism":special.get("kind"),"rejections":len(c.get("report",{}).get("rejects",[])),"fun":fun["candidate"]}
@lru_cache(maxsize=2)
def catalogue(stamp,plan_stamp):
    idx=index(); rows=plan_rows(); out={}; masks={}
    for g in IDS:
        if g not in idx.get("files",{}):
            b=rows.get(g,{})
            out[g]={"id":g,"source":"planned_only","title":b.get("title"),"region":b.get("region"),"kind":b.get("goal_kind",b.get("mechanism")),
                    "difficulty":b.get("difficulty"),"fun":b.get("fun_requested",b.get("fun",False))};continue
        c=read(checked_path(FROZEN,idx["files"][g]))
        if c["brief"]["source"]!=g or c["qid"]!=g or idx.get("briefs",{}).get(g,{}).get("candidate_id")!=c.get("candidate_id"):raise ValueError("Registry G identity drift "+g)
        verify(c)
        out[g]=candidate_row(c);masks[g]=bitmasks(c)
    for g,a in masks.items():
        scores=sorted((resemblance(a,b),h) for h,b in masks.items() if h!=g)
        best=[{"id":h,"score":round(s,4)} for s,h in scores[-3:][::-1]]
        near=[{"id":h,"score":round(s,4)} for s,h in scores if 0<abs(int(g[1:])-int(h[1:]))<=40 and s>=.6]
        out[g].update(road_nearest=best,road_nearby=near,road_metric="position/translation/rotation/mirror normalized road-cell Jaccard (screening, not gameplay proof)")
    for field, dest in (("scene_fingerprint","same_scene"),("composition_sha","same_composition")):
        counts=Counter(r[field] for r in out.values() if field in r)
        for r in out.values():
            if field in r:r[dest]=counts[r[field]]
    return list(out.values())
def stat(p):return p.stat().st_mtime_ns if p.is_file() else 0
class Review:
    def __init__(self,path=None):
        self.dir=Path(path) if path is not None else ROOT/"tmp/checks/m67-reviewed"
        self.lock=threading.RLock()
    def history(self):
        out=[]
        for p in sorted((self.dir/"events").glob("*.json")):
            row=read(p)
            if row.get("schema")=="m67-review-event/1":out.append(row)
        return out
    def _events(self,g):
        return [r for r in self.history() if r.get("level")==g]
    def selected(self):
        result={}
        for ev in self.history():
            if ev["action"]=="select":result[ev["level"]]=ev.get("revision")
            elif ev["action"]=="batch_restore":result=dict(ev["selection"])
        return result
    def _append(self,g,action,**kw):
        with self.lock:
            row={"schema":"m67-review-event/1","event_id":str(time.time_ns()),"level":ref(g),"action":action,**kw}
            write_new(self.dir/"events"/(row["event_id"]+".json"),row);return row
    def raw(self,g,revision=None):
        g=ref(g)
        if revision:
            p=checked_path(self.dir,revision)
            if not REVISION.fullmatch(revision) or not revision.startswith(g+"-"):raise ValueError("Wrong level revision")
            c=read(p)
            if g+"-"+digest(c)[:32]+".json"!=revision:raise ValueError("Revision hash mismatch")
        else:
            idx=index();files=idx.get("files",{})
            if g not in files:raise ValueError("Level not produced; planning is not gameplay")
            c=read(checked_path(FROZEN,files[g]))
            if c.get("candidate_id")!=idx.get("briefs",{}).get(g,{}).get("candidate_id"):raise ValueError("Frozen index fingerprint no longer matches "+g)
        if c.get("qid")!=g or c.get("brief",{}).get("source")!=g: raise ValueError("G identity mismatch")
        verify(c)
        return c
    def manifest(self):
        rows=copy.deepcopy(catalogue(stat(FROZEN/"index.json"),stat(PLAN)));selected=self.selected()
        notes={}
        for e in self.history():
            if e["action"]=="note":notes.setdefault(e["level"],[]).append(e)
        for r in rows:
            g=r["id"]
            if selected.get(g):
                c=self.raw(g,selected[g]);r.update(candidate_row(c),source="review_branch",revision=selected[g])
                r["road_nearest"]=[];r["road_nearby"]=[] # old assessment doesn't apply to new branch
                r["road_metric"]="new branch: needs global rescreen"
                r["tactical_screen"]={} # parent tactical nearest is not the active collection after editing.
            r["notes"]=notes.get(g,[])
            r["current_notes"]=[e for e in r["notes"] if e.get("candidate_sha")==r.get("candidate_sha")]
            if selected.get(g):
                r["same_scene"]=None;r["same_composition"]=None # no stale fingerprint counts
        return {"schema":"m67-review/1","checkpoints":[e for e in self.history() if e["action"]=="batch_checkpoint"],"rows":rows,"registered":sum(r["source"]=="registered_frozen" or r["source"]=="review_branch" for r in rows),"slots":300,"scope":"review only; no formal campaign writes"}
    def _effective(self,c,profile):
        from m67_effective import prepare
        return prepare(c,profile=profile)
    def item(self,g,profile="C",revision=None):
        if profile not in ("A","C","D"):raise ValueError("Unknown growth profile")
        c=self.raw(g,revision);base=candidate_row(c);steps=self._events(g)
        try:
            play,p=self._effective(c,profile)
            eid=p["effective_id"];meta=p.get("m67",{})
            if revision:cmd="python -B -X utf8 tools/play_m67.py --legacy-test "+g+" --profile "+profile+" --candidate-file "+self.dir.joinpath(revision).relative_to(ROOT).as_posix()
            else:cmd="python -B -X utf8 tools/play_m67.py --legacy-test "+g+" --profile "+profile
            r={"profile":profile,"effective_id":eid,"runtime":meta,"native":p.get("native",{}),"command":cmd,"effective":p}
            c=play
        except (ImportError,FileNotFoundError,KeyError,ValueError) as exc:
            r={"profile":profile,"unverified_reason":str(exc),"command":None}
        r.update({"data":c,"candidate":base,"receipts":self.receipts(g,base,r),"history":steps,
                  "revision":revision,"registered":not bool(revision)})
        from m67_review_receipts import references
        r["separate_references"]=references(g)
        from m67_review_boundaries import objective_receipts
        boundary=objective_receipts(g,profile)
        if any(boundary.values()):r["separate_references"]["objective_boundaries"]=boundary
        rej=ROOT/"tmp/checks/m67-production/rejections"/(g+".json")
        if rej.is_file():r["production_record"]=read(rej)
        return r
    def receipts(self,g,base,r):
        doc=read(RECEIPTS) if RECEIPTS.is_file() else {}
        row=doc.get("rows",{}).get(g,{})
        meta=r.get("runtime",{})
        # The referee emits real receipts per completed engine process. The separately
        # published compact index is optional; never present a planned sample as a match.
        merged={**row}
        from m67_review_receipts import for_gid
        for key,items in for_gid(g).items():
            merged[key]=list(row.get(key,[]))+items
        return receipt_groups(merged,base,r,meta)
    def note(self,g,revision,verdict,comment,profile,expected_sha=None,expected_effective=None):
        allowed={"favorite","recommend","reject","revise","keep","human_pass","human_fail","unreviewed"}
        if verdict not in allowed or not isinstance(comment,str) or len(comment)>2000:raise ValueError("Invalid reviewer note")
        r=self.item(g,profile,revision)
        if (expected_sha is not None and r["candidate"]["candidate_sha"]!=expected_sha) or (expected_effective is not None and r.get("effective_id")!=expected_effective):
            raise ValueError("The map or rules changed since opening this card. Refresh and review before saving; no decision was written.")
        return self._append(g,"note",revision=revision,candidate_id=r["candidate"]["candidate_id"],candidate_sha=r["candidate"]["candidate_sha"],
                            effective_id=r.get("effective_id"),profile=profile,verdict=verdict,note=comment)
    def select(self,g,revision):
        c=self.raw(g,revision)
        e=self._append(g,"select",revision=revision,candidate_id=c["candidate_id"],candidate_sha=digest(c))
        return {"event":e,"message":"Review pointer only; actual campaign index and prior results are unchanged."}
    def checkpoint(self,label):
        if not isinstance(label,str) or not 1<=len(label)<=100:raise ValueError("Invalid checkpoint label")
        idx=index()
        pin={}
        for g,n in idx.get("files",{}).items():
            p=checked_path(FROZEN,n);pin[g]={"candidate_id":idx["briefs"][g]["candidate_id"],"candidate_sha":hashfile(p)}
        return self._append("G001","batch_checkpoint",label=label,selection=self.selected(),base=pin,base_index_sha=digest(idx))
    def rollback(self,event_id):
        matches=[e for e in self.history() if e["action"]=="batch_checkpoint" and e["event_id"]==event_id]
        if not matches:raise ValueError("Unknown review batch checkpoint")
        check=matches[0];selected=check["selection"]
        now=digest(index())
        if check["base_index_sha"]!=now:
            if not check.get("base"):raise ValueError("Legacy snapshot has no map fingerprints; refusing a mixed-version restore")
            # Recover changed Gs from the immutable production history, keeping the
            # current production table untouched. Verify all sources before moving the pointer.
            idx=index()
            if set(check["base"])!=set(idx.get("files",{})):raise ValueError("Snapshot and current set of registered Gs differ")
            selected=dict(selected)
            for g,proof in check["base"].items():
                if selected.get(g):continue
                cur=checked_path(FROZEN,idx["files"][g])
                if hashfile(cur)==proof["candidate_sha"]:continue
                old=checked_path(FROZEN/"history",g+"-"+proof["candidate_id"]+".json")
                if hashfile(old)!=proof["candidate_sha"]:raise ValueError("Pinned frozen archive content mismatch "+g)
                obj=read(old);verify(obj);name=g+"-"+digest(obj)[:32]+".json";write_new(self.dir/name,obj)
                selected[g]=name
        for g,r in selected.items():
            if r:self.raw(g,r)
        return self._append("G001","batch_restore",origin=event_id,selection=selected,base_index_sha=now)
    def generate(self,g,revision,layer,iteration,expected_sha=None):
        c=self.raw(g,revision)
        if expected_sha is not None and digest(c)!=expected_sha:raise ValueError("Map changed since opening; regenerate only from a freshly reviewed source.")
        if layer not in ("full","scene","treasure","seal","atmosphere") or type(iteration)!=int or not 1<=iteration<=999999:raise ValueError("Invalid revision task")
        from m67_map_revision import revise_map
        d,proof=revise_map(c,layer,iteration,self.dir/'scratch')
        verify(d)
        if d["qid"]!=g or d["brief"]["source"]!=g or digest(c)==digest(d):raise ValueError("Invalid or unchanged revision")
        if layer!="full" and (d["route"]!=c["route"] or d["wave"]!=c["wave"] or d["goal"].get("special")!=c["goal"].get("special")):raise ValueError("Layer edit changed protected gameplay")
        name=g+"-"+digest(d)[:32]+".json";write_new(self.dir/name,d)
        event=self._append(g,"generate",revision=name,parent=revision,candidate_id=d["candidate_id"],candidate_sha=digest(d),layer=layer,iteration=iteration,proof=proof)
        return {"revision":name,"event":event}
def receipt_groups(row,base,r,meta):
    categories={k:[] for k in ("routine","challenge","growth","intentional","pressure","native","engine_load","qualification","resource_recovery","order_budget","historic","unmatched")}
    eid=r.get("effective_id");gid=meta.get("growth_hash",meta.get("growth_id",meta.get("growth_sha")))
    if not row:return {"status":"unverified",**categories}
    from m67_qa_build import model_build
    current_build=model_build()["sha256"]
    # Effective identifiers cover candidate, wave and rule versions. Growth ID / profile must also be explicit.
    def append(x,k):
        if not isinstance(x,dict):return
        packed={**row,**x}
        eff=r.get("effective") or {}
        check_rules=digest({"base":eff.get("rules_sha256"),"v4":eff.get("v4_rules_sha256"),"v5":eff.get("trial_v5",{}).get("source_sha256"),"m67":meta.get("runtime_rules_sha256")})
        check_waves=digest(eff.get("native",{}).get("wave_spawns",[]))
        builds_match=bool(packed.get("build_closed") and packed.get("build_sha")==current_build)
        if packed.get("supplement_paths"):
            from m67_review_receipts import supplement_hashes
            builds_match=bool(builds_match and packed.get("supplement_closed") and packed.get("supplement_hashes")==supplement_hashes(packed["supplement_paths"]))
        if packed.get("replay_source_hashes"):
            from m67_review_receipts import order_replay_hashes
            builds_match=bool(builds_match and packed["replay_source_hashes"]==order_replay_hashes())
        if k in ("native","pressure"):
            builds_match=bool(builds_match and packed.get("probe_match") and packed.get("probe_sha")==model_build(*packed["probe_paths"])["sha256"])
        ok=(builds_match and ("fixture_gate_failures" not in packed or packed.get("technical_pass") is True) and eid is not None and packed.get("candidate_id",packed.get("map_id"))==base["candidate_id"] and
            packed.get("effective_id")==eid and packed.get("growth_profile",packed.get("profile"))==r["profile"] and
            packed.get("rules_sha")==check_rules and packed.get("waves_sha")==check_waves and
            gid is not None and packed.get("growth_hash",packed.get("growth_id",packed.get("growth_sha")))==gid)
        # Avoid copying the bulk receipt list into individual rows; return only the original evidence record.
        categories[k if ok else "historic"].append({**x,"matched_current":ok,"mismatch_reason":None if ok else "missing or superseded engine build" if not builds_match else "independent fixture technical failed" if "fixture_gate_failures" in packed and packed.get("technical_pass") is not True else "candidate, effective rules, wave or growth signature differs"})
    for x in row.get("model",[]):
        category=x.get("category",x.get("suite",""))
        k={"normal":"routine","natural":"routine","routine":"routine","challenge":"challenge","order_budget":"order_budget","budget":"growth","growth":"growth","intentional":"intentional","unattended":"intentional","pressure":"pressure","native":"native","qualification":"qualification"}.get(category,"unmatched")
        append(x,k)
    for k in ("native","pressure","engine_load","qualification","intentional","resource_recovery"):
        rows=row.get(k,[])
        if isinstance(rows,dict):rows=[rows]
        for x in rows:append(x,k)
    return {"status":"matched" if any(categories[k] for k in categories if k not in ("historic","unmatched")) else "unverified",**categories}

