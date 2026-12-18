"""Prepare and verify the authored campaign ranged-pressure pass. Defaults to a read-only audit.
The install mode preserves every old stage revision. Never runs Godot or touches user saves.
"""
import argparse
from collections import Counter
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import random
import sys

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
CAT = GAME / "data/campaign_s7"
WORLD = CAT / "world.json"
HIST = CAT / "history/ranged-20261218"
TAG = "ranged_guard_pressure_v1"
from s7_3_formations import enemy_speeds, footprint, spacing_summary
from functools import lru_cache
@lru_cache(maxsize=1)
def speeds():
    return enemy_speeds()

def overlap_delta(spawns, j, actor):
    """Avoid picking slots where the larger thrower's body would newly overlap a neighbour at spawn."""
    current=spawns[j]; lane=current['lane'];pos=current.get('ambush_progress',0)
    prev=next((s for s in reversed(spawns[:j]) if s['lane']==lane and s.get('ambush_progress',0)==pos),None)
    nxt=next((s for s in spawns[j+1:] if s['lane']==lane and s.get('ambush_progress',0)==pos),None)
    changed=dict(current,enemy=actor);v=speeds()
    def crowded(left,right):
        return int(bool(left and right and (right['at_tick']-left['at_tick'])*v[left['enemy']]/20 < (footprint(left)+footprint(right))/2))
    return crowded(prev,changed)+crowded(changed,nxt)-crowded(prev,current)-crowded(current,nxt)

SHELL, CHEST = "shell_thrower", "chestnut_slinger"
RANGED = {SHELL, CHEST}
EARLY = [0, 1, 1, 1, 2, 2, 2, 1, 1, 2, 1, 1, 2, 1, 2]


def load(p): return json.loads(p.read_bytes())
def dump(d): return (json.dumps(d, ensure_ascii=False, indent=2) + "\n").encode()
def digest(b): return hashlib.sha256(b).hexdigest()
def disk(res): return GAME / res.removeprefix("res://")
def levels(world): return [e for r in world["regions"] for c in r["chapters"] for e in c["levels"]]
def counts(d): return Counter(s["enemy"] for w in d["waves"] for s in w["spawns"] if s["enemy"] in RANGED)


def target(d, n):
    if n <= len(EARLY): return EARLY[n-1]
    if any(s.get("boss") for w in d["waves"] for s in w["spawns"]): return 1
    diff = d["difficulty"]
    if diff == "easy": return 1 if n % 4 else 2
    if diff == "elite": return 3 if n < 81 else 4
    if diff == "advanced": return 2 if n < 41 else 3
    return 2 if n % 5 in (1, 3, 4) else 1


def chest_gate(n, d):
    # One deliberate preview in the actual G021 lesson. Don't spread an
    # untested burn status through the campaign before that trial is accepted.
    return n == 21


def tune(d):
    n = int(d["id"][1:])
    waves = d["waves"]
    if n == 1 or d.get("ranged_schedule_revision") == TAG: return []
    old = sum(counts(d).values())
    goal = max(old, target(d, n))
    rng = random.Random(17_212 * n + 54)
    need_chest = chest_gate(n, d) and not counts(d)[CHEST]
    changes = []
    boss = any(s.get("boss") for w in waves for s in w["spawns"])
    def apply(wi, j, actor, damage):
        w = waves[wi]; s = w["spawns"][j]; prev = s["enemy"]
        s["enemy"] = actor
        if actor == CHEST:
            s.pop("throw_damage", None); s.pop("throw_armor", None)
        else:
            s["throw_damage"] = damage
        delta = {CHEST: 2.4, SHELL: 2.1}[actor] - {SHELL:2.1, "slime":1.0, "armadillo":1.6}[prev]
        if "resolved_threat" in w:
            w["resolved_threat"] = round(w["resolved_threat"] + delta, 2)
            d["threat_budget"][wi] = w["resolved_threat"]
        changes.append(dict(wave=wi+1, index=j, tick=s["at_tick"], lane=s["lane"], old=prev, new=actor))
    # A single chestnut in this existing encounter, not on top of its healer/first warning.
    # Beyond the introduction prefer adding it to another wave, where the budget allows.
    if need_chest and (n == 21 or old >= goal):
        options = [(wi, j) for wi,w in enumerate(waves) for j,s in enumerate(w["spawns"])
                   if s["enemy"] == SHELL and not s.get("elite") and not s.get("boss") and (n != 21 or wi == 1)]
        if options:
            wi, j = rng.choice(options); apply(wi,j,CHEST,0); need_chest = False
    for k in range(goal-old):
        picked = []
        for wi,w in enumerate(waves):
            if ((n,wi+1) in {(6,2),(46,1)} or w.get("profile") == "recovery"
                or w.get("formation") == "boss" or any(s.get("boss") for s in w["spawns"])
                or (wi == 0 and (n <= 15 or boss))
                or wi+1 != 2 and n in (2,3)): continue
            spawns = w["spawns"]
            ranged = [s for s in spawns if s["enemy"] in RANGED]
            if len(ranged) >= (1 if n <= 40 or boss else 2): continue
            for j,s in enumerate(spawns):
                if set(s) != {"enemy","lane","at_tick"} or s["enemy"] not in {"slime","armadillo"}: continue
                if n <= 15 and s["enemy"] != "slime":continue
                if s["at_tick"] == 0 or (n == 3 and j <= 2): continue
                if any(q["lane"] == s["lane"] and abs(q["at_tick"]-s["at_tick"]) < 90 for q in ranged): continue
                # Don't overwrite the speed-support payoff: the unit immediately after a wind hare on its lane.
                left = [a for a in spawns[:j] if a["lane"]==s["lane"]]
                if left and left[-1]["enemy"]=="wind_hare": continue
                if n in (2,3) and s["enemy"]!="slime":continue
                rank = rng.random()*2 + (.85 if s["enemy"] == "slime" else 0)
                rank += (-4 if wi==0 else 0) - 6 * len(ranged)
                rank -= (4 if w.get("formation")=="escort" else 0)
                rank += (1 if .35 <= j / max(1,len(spawns)-1) <= .88 else 0)
                # Keep G002-003 extremely gentle: place the one ranged enemy after the speed/support demonstration.
                if n in (2,3): rank += j * 8
                if not left:rank-=.8
                used_lanes={q["lane"] for ww in waves for q in ww["spawns"] if q["enemy"] in RANGED}
                if s["lane"] not in used_lanes:rank+=1
                rank-=100*max(0,overlap_delta(spawns,j,CHEST if need_chest else SHELL))
                picked.append((rank,wi,j))
        if not picked:
            # Certain classic convoy stages are entirely scripted cart hunters. Keep their
            # original attack, wave and ambush slots; add one staggered ordinary escort instead.
            if sum(counts(d).values()) > 0:break
            if d["goal"] != "escort":raise ValueError(f"No safe ranged slot: {d['id']} {k}/{goal-old}")
            wi=1 if len(waves)>1 else 0; w=waves[wi]; sp=w["spawns"]; j=len(sp)
            previous=max(sp,key=lambda v:v["at_tick"])
            sp.append({"enemy":SHELL,"at_tick":previous["at_tick"]+35,"lane":previous["lane"],"throw_damage":8})
            if "resolved_threat" in w:
                w["resolved_threat"]=round(w["resolved_threat"]+2.1,2);d["threat_budget"][wi]=w["resolved_threat"]
            else:d["threat_budget"][wi]=len(sp)
            changes.append(dict(wave=wi+1,index=j,tick=sp[-1]["at_tick"],lane=sp[-1]["lane"],old=None,new=SHELL))
            break
        _,wi,j = max(picked)
        dmg=3 if n in (2,3) else 5 if n<6 else 6 if n<=12 else 8 if n<40 else 9 if n<=100 else 10
        apply(wi, j, CHEST if need_chest else SHELL, dmg)
        need_chest = False
    if changes:
        d["ranged_schedule_revision"] = TAG
        d["content_revision"] += 1
    return changes


def validate_step(before, after, changes):
    a,b=before,after
    assert len(a['waves'])==len(b['waves'])
    assert a['id']==b['id']
    excluded={'ranged_schedule_revision','content_revision','waves','threat_budget'}
    assert {k:v for k,v in a.items() if k not in excluded}=={k:v for k,v in b.items() if k not in excluded}
    actual=[]
    for i,(wa,wb) in enumerate(zip(a['waves'],b['waves'])):
        assert {k:v for k,v in wa.items() if k not in ('spawns','resolved_threat')}=={k:v for k,v in wb.items() if k not in ('spawns','resolved_threat')}
        if len(wa['spawns']) != len(wb['spawns']):
            assert a['goal']=='escort' and all(q.get('cart_hunter') for q in wa['spawns'])
            assert len(wb['spawns'])==1+len(wa['spawns']) and wb['spawns'][:-1]==wa['spawns']
            assert wb['spawns'][-1]['enemy']==SHELL and wb['spawns'][-1]['at_tick']>wa['spawns'][-1]['at_tick']
            actual.append((i+1,len(wa['spawns'])))
        for j,(x,y) in enumerate(zip(wa['spawns'],wb['spawns'])):
            if x==y:continue
            assert not any(s.get('boss') for s in wa['spawns']) and wa.get('profile')!='recovery'
            assert set(x) <= {'enemy','lane','at_tick','throw_damage','throw_armor'}
            assert (x['at_tick'],x['lane'])==(y['at_tick'],y['lane'])
            assert x['enemy'] in {'slime','armadillo',SHELL} and y['enemy'] in RANGED
            actual.append((i+1,j))
    assert sorted(actual)==sorted((c['wave'],c['index']) for c in changes)
    assert sum(counts(b).values())>=sum(counts(a).values())


def plan(ordinary_only=False):
    original=WORLD.read_bytes(); world=json.loads(original)
    todo=[]; rows=[]; entries=levels(world)
    assert len(entries)==300 and len({e['id'] for e in entries})==300
    for e in entries:
        p=disk(e['path']); raw=p.read_bytes(); d=json.loads(raw); old=deepcopy(d)
        assert d['id']==e['id'] and d['content_revision']==e['revision']
        changes=[] if ordinary_only and e["id"]=="G021" else tune(d);validate_step(old,d,changes)
        before_gap,after_gap=spacing_summary(old,speeds()),spacing_summary(d,speeds())
        for key in ("same_position_and_tick","below_20_px","within_footprint_px"):
            assert after_gap[key]<=before_gap[key],(e['id'],key,before_gap[key],after_gap[key])
        if changes:
            archive=HIST / f"{e['id'].lower()}-r{e['revision']}.json"
            assert not archive.exists() or archive.read_bytes()==raw
            assert all(h['revision']!=e['revision'] for h in e.get('history',[])),e['id']
            h={'revision':e['revision'],'path':'res://'+archive.relative_to(GAME).as_posix()}
            e.setdefault('history',[]).insert(0,h)
            e['revision']=d['content_revision']; e['test_status']='待验'
            todo.append((p,archive,raw,dump(d)))
        rows.append({'level':e['id'],'old':dict(counts(old)),'new':dict(counts(d)),'changes':changes,'waves':len(d['waves']),'revision':d['content_revision'],'prior_sha256':digest(raw),'new_sha256':digest(dump(d) if changes else raw)})
    return original,world,todo,rows


def install(original,world,todo):
    if not todo:return
    # Actor implementation must be present before shipping references to it.
    registry=load(GAME/'data/s7_chestnut_slinger.json')
    if any(CHEST.encode() in new for _,_,_,new in todo) and (registry.get("enemy",{}).get("id")!=CHEST or len(registry.get("frames",{}))<2 or not all(disk(uri).is_file() for uri in registry["frames"].values())):
        raise RuntimeError("Chestnut actor and both battle sprite resources must be registered; candidate only.")
    if WORLD.read_bytes()!=original or any(p.read_bytes()!=raw for p,h,raw,new in todo):raise RuntimeError("Catalog changed during validation; rerun.")
    HIST.mkdir(parents=True,exist_ok=True)
    # Archive before touching any current file. Do not clobber concurrent changes to world.
    for p,h,raw,new in todo:
        if not h.exists():h.write_bytes(raw)
        if h.read_bytes()!=raw:raise RuntimeError("Historical stage hash mismatch: "+str(h))
    def swap(p, data):
        from tempfile import NamedTemporaryFile
        import os
        with NamedTemporaryFile(prefix=".schedule-",suffix=".tmp",dir=p.parent,delete=False) as fp:
            staging=Path(fp.name)
            fp.write(data);fp.flush();os.fsync(fp.fileno())
        try:staging.replace(p)
        finally:staging.unlink(missing_ok=True)
    changed=[]
    try:
        for p,h,raw,new in todo:
            if p.read_bytes()!=raw:raise RuntimeError("Concurrent stage change: "+str(p))
            swap(p,new);changed.append((p,raw,new))
        if WORLD.read_bytes()!=original:raise RuntimeError("World changed during installation.")
        swap(WORLD,dump(world))
    except Exception:
        for p,raw,new in reversed(changed):
            if p.read_bytes()==new:swap(p,raw)
        raise


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--install',action='store_true')
    parser.add_argument('--evidence',type=Path);parser.add_argument('--ordinary-only',action='store_true',help='Leave G021 unchanged until its one new actor is ready.')
    args=parser.parse_args();orig,w,todo,rows=plan(args.ordinary_only)
    if args.install:install(orig,w,todo)
    if args.evidence:
        args.evidence.parent.mkdir(parents=True,exist_ok=True);args.evidence.write_bytes(dump(rows))
    print('changed',len(todo),'coverage',sum(bool(r['new']) for r in rows))
    for start in range(0,300,50):
        batch=rows[start:start+50]
        print(start+1,'before',sum(bool(r['old']) for r in batch),'after',sum(bool(r['new']) for r in batch),
              'counts',dict(sum((Counter(r['new']) for r in batch),Counter())),'mix',dict(Counter(sum(r['new'].values()) for r in batch)))
    if todo:
        assert all(bool(r['new']) for r in rows[1:]),"Non-teaching level without ranged enemy."
        b=[(r['level'],c['wave']) for r in rows for c in r['changes'] if c['new']==CHEST]
        assert not b or b[0]==('G021',2),b[:3]

if __name__=='__main__':main()

