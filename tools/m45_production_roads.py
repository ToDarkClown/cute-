"""Third-batch read-only Gemini road input + strict M45 geometry, independently seeded.

Input sheets describe candidate silhouettes, never certified playfields. A source
can be rejected by geometry, legal warehouse footprint, waves or the real app.
No candidate is produced by changing an old Q file's name, no runtime generation.
"""
from __future__ import annotations
from collections import Counter
from functools import lru_cache
from pathlib import Path
import copy, hashlib, json, random
from m45_route_geometry import W,H,Rejected,components,choose_home,expand,bends,adj,inside,sub,man,xy
from m45_road_similarity import _describe,_paths

ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'design/garden-guard/m45-gemini/production_roads_input.json'
VERSION="gemini-road-production/3.1"
# These are library prototype selectors, not authored paths. A failed prototype
# never forces a fake merger, a shorter runway, smaller art or a waived gate.
PREFER={
 "Q09":("M3A-T","M3A-I","FC-02"),"Q10":("M3A-H","M3B-Z06","FC-04"),
 "Q11":("FC-17","FC-04","M3A-U"),"Q12":("M3A-V","FC-05","M3A-S"),
 "Q13":("FC-05","M3B-Z08","M3A-V"),"Q14":("FC-04","FC-06","M3A-S"),
 "Q15":("FC-01","M3B-Z19","FC-07"),"Q16":("FC-17","M3B-Z06","FC-13"),
 "Q17":("M3A-R","FC-13","M3B-Z06"),"Q18":("M3B-Z06","FC-01","FC-07"),
 "Q19":("M3A-X","FC-10","M3B-Z13"),"Q20":("M3A-W","M3B-Z07","FC-08"),
 "Q21":("M3A-Q","FC-09","FC-17"),"Q22":("FC-17","M3A-X","M3A-Q"),
 "Q23":("M3B-Z12","FC-15","FC-16"),"Q24":("FC-04","FC-15","M3B-Z12"),
 "Q25":("FC-15","M3B-Z02","M3A-T"),"Q26":("M3A-P","FC-09","FC-15"),
 "Q27":("M3A-R","FC-13","M3A-Q"),"Q28":("M3A-Q","M3A-P","FC-17"),
 "Q29":("FC-17","M3A-Q","M3A-R"),"Q30":("M3A-P","M3A-Q","FC-17")}
def _seed(*values):
    return int.from_bytes(hashlib.sha256(json.dumps(values,sort_keys=True).encode()).digest()[:8],"big")
@lru_cache(maxsize=4)
def _load(raw):
    obj=json.loads(raw);rows=obj.get("candidates",[])
    if obj.get("schema")!="m45-gemini.production-roads-input/2.0":raise ValueError("ROAD_SOURCE_SCHEMA")
    if not rows or len({r["candidate_id"] for r in rows})!=len(rows):raise ValueError("ROAD_SOURCE_DUPLICATE")
    for r in rows:
        lanes=[expand(p) for p in r["paths"]]
        components(lanes);choose_home(lanes,False)
        if [tuple(e['xy']) for e in r['entrances']]!=[l[0] for l in lanes]:raise ValueError("ROAD_SOURCE_PORT")
    return rows,hashlib.sha256(raw).hexdigest()
def library():
    return _load(SOURCE.read_bytes())

def _morph(src,serial,rng):
    # Variation touches absolute streamed geometry before the strict tests. Do
    # not flip/rotate named silhouettes. Warp at most two coordinate bands by a
    # single tile each; entrances may additionally take a distinct lead-in.
    p=copy.deepcopy(src['paths'])
    edits=[]
    if serial and serial%4!=3:
        axes=[0,1];rng.shuffle(axes)
        for axis in axes[:1+(serial%4==2)]:
            used=sorted({a[axis] for l in p for a in l})
            options=[(k,k+d) for i,k in enumerate(used) for d in (-1,1)
                if (used[i-1] if i else -1)<k+d<(used[i+1] if i+1<len(used) else (W,H)[axis])]
            if not options:continue
            k,v=rng.choice(options)
            for l in p:
                for a in l:
                    if a[axis]==k:a[axis]=v
            edits.append({'axis':axis,'from':k,'to':v})
    if serial and serial%4 in (2,3):
        lanes=[expand(l) for l in p];roads=set().union(*map(set,lanes));choices=[]
        for i,l in enumerate(lanes):
            x,y=l[0];dx,dy=sub(l[1],l[0])
            for ux,uy in ((-dx,-dy),(-dy,dx),(dy,-dx)):
                for n in (2,3,4):
                    prepend=[(x+ux*j,y+uy*j) for j in range(n,0,-1)]
                    if all(inside(a) and a not in roads for a in prepend):
                        choices.append((i,prepend))
        if choices:
            i,lead=rng.choice(choices);p[i]=[list(a) for a in bends(lead+lanes[i])]
            edits.append({'inlet':i,'extension':len(lead),'start':list(lead[0])})
    return p,edits

def _q25_foothold(r):
    post=r.get('outpost',{});y=xy(post['cell'])[1]
    if {xy(c)[1]-y for c in post.get('guard_feet',[])}!={-1,1}:
        raise Rejected("OUTPOST_TWO_FLANKS",post.get("cell"))

def generate(brief,seed,budget=24,adapt=None):
    """Return legacy-compatible output, with strictly bounded diversified search.

    An optional pure adapt(route, brief, rng) may annotate or reject special
    geometry. Shared-land/dual-endpoint and four-state sluice can use dedicated
    constraint solvers; do not misreport their ancestry as Gemini.
    """
    from m45_routes import _candidate,_bank
    if not 1<=budget<=96:raise ValueError("third batch road budget 1..96")
    rows,rawsha=library();qid=brief['id'];low,high=brief['mouth_range'];pref=PREFER[qid]
    # Reserve complementary A4.1 solutions, especially for tight genuine multi-port
    # and objective constraints. The actual source and transformations stay visible.
    rng=random.Random(_seed(seed,qid,'library'));seen=set();accepted=[];rej=[];attempt=0
    rankseed={r['candidate_id']:rng.random() for r in rows}
    def priority(r):
        p=r['prototype_id']
        return (pref.index(p) if p in pref else 3+(brief['region'] not in r['suitable_regions']),
            not (low<=len(r['paths'])<=high),r['is_variant'],rankseed[r['candidate_id']]/max(.05,r['repetition_weight']))
    rows=sorted(rows,key=priority)
    preferred=[r for r in rows if r['prototype_id'] in pref];regional=[r for r in rows if r not in preferred and brief['region'] in r['suitable_regions']]
    legacy=0;cost=budget*42
    def push(q,local):
        if qid=='Q25':_q25_foothold(q)
        if adapt:q=adapt(q,brief,local)
        fp=_describe(_paths(q))[0]
        if fp in seen:raise Rejected("GEOM_D4_OR_LANE_RENAME")
        q['global_geometry_id']=fp
        if qid=='Q25':_q25_foothold(q)
        accepted.append(q);seen.add(fp)
    gem_limit=max(3,budget*3//4);gem_visits=Counter()
    n_pref=min(gem_limit,max(5,budget//2));pref_attempts=min(cost//2,max(45,budget*10))
    def attempt_rows(source,limit,want,offset=0):
        nonlocal attempt
        if not source:return
        for j in range(limit):
            if len(accepted)>=want or attempt>=cost:break
            # Round-robin among primary, alternates, and variants. first serial
            # uses original input verbatim; later geometry is seeded.
            r=source[j%len(source)];rid=r['candidate_id'];serial=gem_visits[rid];gem_visits[rid]+=1
            local=random.Random(_seed(seed,rid,serial));attempt+=1
            paths,edits=_morph(r,serial,local)
            # Never throw away one of an author's silhouette lanes just to hit a
            # single-mouth brief. A true extra ingress joins a walked suffix.
            target=max(low,len(paths))
            if high>target and serial%3!=0:target+=1
            try:
                if target>high:raise Rejected("GEMINI_REQUIRED_MOUTHS",detail={"native":len(paths),"range":[low,high]})
                # Q01's asymmetric 8-column *single-lane* exercise is not the
                # silhouette brief: twin ears/wings have two smaller flanks.
                # Require a truly broad, bent full silhouette and two separate
                # tactical approaches instead. All common geometry stays intact.
                icon=qid in ('Q09','Q12','Q15','Q19','Q23','Q27') and brief['goal_kind']=='warehouse' and r['prototype_id']==pref[0]
                q=_candidate(dict(brief,goal_kind='silhouette') if icon else brief,{"family":r['prototype_id'],"name":r['name']},
                             {"p":paths,"j":serial},rawsha,target,local,seed)
                if q['home_spur'] and q['home_junction'] is not None:
                    # A lateral confluence bay contains a real final road step.
                    # Re-run strict home placement *along that walked step* so
                    # the visible house has its own actual plot beyond the door,
                    # not the terminus cell masquerading as its whole footprint.
                    # Leave all unrelated legal feet alone; B2 still checks the
                    # original-size opaque artwork for every store skin.
                    j=q['home_junction'];end=q['terminal_cell'];oldadds=q['lineage']['added_tributaries']
                    pp=copy.deepcopy(q['paths'])
                    if serial%4==3:
                        step=sub(xy(end),xy(j));nx=(xy(end)[0]+step[0],xy(end)[1]+step[1])
                        if inside(nx) and nx[0]+15*nx[1] not in q['road_cells']:
                            for line in pp:line.append(list(nx))
                    try:
                        fitted=_candidate(dict(brief,goal_kind='silhouette') if icon else brief,
                            {"family":r['prototype_id'],"name":r['name']},{"p":pp,"j":serial},rawsha,len(pp),local,seed)
                    except Rejected:
                        fitted=None
                    if fitted and not fitted['home_spur'] and fitted['home_cell']!=fitted['terminal_cell'] and fitted['home_facing']==q['home_facing']:
                        fitted['home_spur']=True;fitted['home_junction']=j
                        fitted['lineage']['added_tributaries']=oldadds
                        fitted['lineage']['dock_fit']={'kind':'walked-apron-separate-house',
                            'join_cell':j,'door_cell':fitted['terminal_cell'],'body_cell':fitted['home_cell']}
                        q=fitted
                if icon:
                    xylist=[a for line in q['expanded'] for a in line]
                    width=1+max(a[0] for a in xylist)-min(a[0] for a in xylist)
                    height=1+max(a[1] for a in xylist)-min(a[1] for a in xylist)
                    maxturn=max(len(bends(line))-2 for line in q['expanded'])
                    if width<8 or height<5 or maxturn<4 or max(q['lengths'])<18:
                        raise Rejected('BRIEF_SILHOUETTE_TOO_SMALL',detail=[width,height,maxturn])
                    q['geometry_brief']={'kind':'recognizable-silhouette','size':[width,height],'bends':maxturn}
                q['lineage'].update(source="Gemini production road",source_candidate_id=rid,prototype_id=r["prototype_id"],
                    similarity_family=r["similarity_family"],source_sha256=rawsha,source_path=SOURCE.relative_to(ROOT).as_posix(),
                    repetition_weight=r["repetition_weight"],morph=edits,affinity=(1. if r["prototype_id"]==pref[0] else .66 if r in preferred else .3),
                    input_path_fingerprint=r['fingerprint'])
                push(q,local)
            except Rejected as exc:rej.append(dict(exc.row(),source_candidate_id=rid,variant=serial,target_mouths=target))
    # More chances for the actual titular shape rather than giving all preferred
    # slots to a secondary shape. Rejected titular layouts stay rejected.
    primary=[r for r in preferred if r['prototype_id']==pref[0]]
    attempt_rows(primary,pref_attempts//2,max(2,min(n_pref,4)))
    attempt_rows(preferred,pref_attempts,n_pref)
    attempt_rows(regional or rows,pref_attempts//2,gem_limit)
    # Respect all original A4.1 screening and accept only actual new edges/routes.
    for run in range(4):
        if len(accepted)>=budget or attempt>=cost:break
        bank=_bank(_seed(seed,run,'m3a')&0xffffffff)
        fams=list(bank['bank']);rng.shuffle(fams)
        pool=[(f,row) for f in fams for row in f['rows']];rng.shuffle(pool)
        for fr,row in pool[:max(12,budget*5)]:
            if len(accepted)>=budget or attempt>=cost:break
            attempt+=1;local=random.Random(_seed(seed,attempt,'m3a'))
            target=local.randint(low,high)
            try:
                q=_candidate(brief,fr,row,bank['source_sha256'],target,local,seed)
                q['lineage'].update(affinity=.25,repetition_weight=.82,prototype_id=fr['family'],
                    similarity_family='A4.1/'+fr['family'],source_candidate_id=fr['family']+':'+str(row['j']),
                    family_seed=_seed(seed,run,'m3a')&0xffffffff)
                push(q,local);legacy+=1
            except Rejected as exc:rej.append(dict(exc.row(),source='A4.1',family=fr['family'],source_variant_index=row['j'],target_mouths=target))
    if len(accepted)<budget:attempt_rows(rows,max(0,cost-attempt),budget)
    return {'routes':accepted,'attempts':attempt,'attempt_limit':cost,'shortfall':budget-len(accepted),'rejections':rej,
        'source_audit':{'version':VERSION,'source_sha256':rawsha,'library_candidates':len(rows),
        'library_prototypes':len({r['prototype_id'] for r in rows}), 'searched_gemini_rows':len(gem_visits),
        'accepted_gemini':len(accepted)-legacy,'accepted_m3a':legacy,'preferred':list(pref)}}

