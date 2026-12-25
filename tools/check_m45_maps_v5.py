"""V5 offline map receipts: no Godot, no implied wins, no screenshot claims."""
from __future__ import annotations
import argparse, copy, json, math
from collections import Counter
from m45_maps_v5 import *
from m45_map_routes_v5 import SPECIALS,create
from m45_road_similarity import _describe,_paths,audit_pair
from m45_route_geometry import expand
from m45_seal_v4 import half_up
from check_m45_frozen_scenery import audit as scene_audit

def treasure_chain(c,locks):
    g=c['goal'];available,_=site_info(c['route'],c['scene'])
    free=available-box_cells(g)-set(locks);radii=v4_actor_radii(read_reference(c))
    shooters={a:v for a,v in radii.items() if v['unlocked'] and a in ('mushroom','longneck','deepseek','claude')}
    left=copy.deepcopy(g.get('box_footprints') or {k:[v] for k,v in g['boxes'].items()}); res={}
    # Activated attack proof is geometric, not a timed assertion of DPS, paid skill, or player win.
    for tier in (0,1,2):
        for depth in range(4):
            stage={}
            for tag,foot in left.items():
                options=[]
                for k in free:
                    distance=min(math.dist(xy(k),xy(x))*56 for x in foot)
                    for actor,v in shooters.items():
                        base=v['radius'];radius=half_up(base*(1,1.12,1.25)[tier]) + (v['high_radius']-base if k==g['high_cell'] else 0)
                        if distance<=radius:
                            options.append((radius-distance,-k,actor))
                if options:
                    margin,neg,actor=max(options);stage[tag]=dict(free_foot=-neg,shooter=actor,stage=tier,prior_treasure_passes=depth,inside_by_px=round(margin,3))
            if not stage:break
            for tag in stage:free.update(left.pop(tag))
            res.update(stage)
        if not left:break
    if left:raise AssertionError((c['id'],'NO_REAL_RANGE_AFTER_UNLOCK',left))
    return res
def gate62(c,locks):
    assert 62 not in locks and c['goal']['high_cell']!=62
    pp=paths(c['route']); north,south=pp[0],pp[1]
    sp=c['route']['special']['paths'];fork=c['route']['special']['fork_cell']
    # Independent physical-port approaches (not fictitious four unique entrances),
    # then each gate-state branch and the actual common edges. Distinguish radius
    # excess of 11px from length of a road chord inside the circle.
    entrance=[p[:next(i for i,pt in enumerate(p) if cell(pt)==fork)+1] for p in (north,south)]
    outlet=[tuple(xy(z) for z in s['cells']) for s in sp]
    sets=[{tuple(sorted((a,b))) for a,b in zip(p,p[1:])} for p in pp]
    common=set.intersection(*sets)
    def cover(p,r):return round(sum(y-x for x,y in intervals(tuple(p),62,r)),3)
    actor=v4_actor_radii(read_reference(c))['mushroom']['radius']
    return {stage:dict(radius=r,upper_lower_ingress_px=[cover(p,r) for p in entrance],north_south_outlet_px=[cover(p,r) for p in outlet],common_edges_px=round(sum(cover(edge,r) for edge in common),3),radius_beyond_nearest_parallel_straight=r-112) for stage,r in zip(('base','E1','E2'),[half_up(actor*a) for a in (1,1.12,1.25)])}
def check(reproduce=False):
    cfg=read(INDEX);ma=cfg['maps']; records={}; allc={}
    assert len(ma)==90 and all(x.endswith('-A') for x in cfg['order'][:30])
    assert len(cfg['source_files'])==93
    for path,want in cfg['source_files'].items():assert sha(ROOT/path)==want,path
    for cid in cfg['order']:
        old=read(FROZEN/(cid+'.json'));verify(old)
        c,m=resolve_v5_map(old);verify(c);allc[cid]=c;r=c['route'];g=c['goal'];sc=c['scene'];locks=m['seals']
        assert m['original_candidate_id']==old['candidate_id'] and m['candidate_id']==c['candidate_id'] and c['id']==cid,cid
        assert not (set(locks) & (box_cells(g)|set(r['road_cells'])|{g['high_cell'],r['home_cell']}|set(sc['solid']))),cid
        assert {k for k,v in m['changes'][0].items()} if m['changes'] else True
        assert set(locks).isdisjoint(m['protected_opening_by_lane'].values())
        assert all([list(a) for a in expand(p)]==exp for p,exp in zip(r['paths'],r['expanded'])),cid
        validate_goal(dict(g,seals=locks),r,sc)
        if not m['geometry_changed']:assert c['scene']==old['scene'] and c['route']==old['route'],cid
        fits=sc['home'].get('skin_fits',{})
        for f in fits.values():
            assert not any(f[x] for x in ('cap_uncovered_samples','other_road_footprints','covered_legal_foot_cells')),cid
        wavecounts=[]
        for w in c['wave']['waves']:
            events=w['spawns'];cap=w['capacity'];idx=c['route']['expanded']
            assert len(events)>=15 and cap['accepted'] and cap['same_tick_pairs']==cap['severe_pairs']==0,cid
            # Escort ambushes use physical road points at spawn, not the main mouth.
            pairs=[(cell(idx[e['lane']][0]),e['at_tick']) for e in events if 'ambush_progress' not in e]
            assert len(pairs)==len(set(pairs)),cid
            wavecounts.append(len(events))
        q=treasure_chain(c,locks); info=measures(c) if m['route_metrics'] else None
        stats=dict(path_lengths=r['lengths'],physical_entries=len(r['mouths']),warehouse_skin_fits=len(fits),wave_counts=wavecounts,treasure=q,
                   source_scene_unchanged=sc==old['scene'],walked=info,free_visible_before_loot=len(site_info(r,sc)[0]),seal_count=len(locks))
        if cid=='Q13-A':stats['seat62']=gate62(c,locks)
        records[cid]=stats
    last=read(LONG);c,m=resolve_v5_map(last)
    assert c['id']=='Q18-A' and m==ma['Q18-A'] and c['candidate_id']==last['candidate_id']
    changed={s for s,m in ma.items() if m['geometry_changed']}
    near=[];fail=[]
    for s in sorted(changed):
        a=allc[s]; rank=[]
        for t,b in allc.items():
            if t==s:continue
            j=audit_pair(a['route'],b['route'],a['report'],b['report'])
            if j['reject']:fail.append((s,t,j))
            rank.append((j['score'],t,j))
        best=max(rank);near.append({'slot':s,'closest':best[1],**best[2]})
    assert not fail,fail
    cmp=[]
    if reproduce:
        occupied={_describe(_paths(read(p)['route']))[0] for p in FROZEN.glob('Q*.json')}
        occupied.add(_describe(_paths(last['route']))[0])
        for s in SPECIALS:
            if not (DEST/(s+'.json')).exists():continue
            result,_=create(read(FROZEN/(s+'.json')),occupied)
            occupied.add(_describe(_paths(result['route']))[0])
            assert canonical(result)==(DEST/(s+'.json')).read_bytes(),s
            cmp.append(s)
    for path,want in cfg['source_files'].items():assert sha(ROOT/path)==want,path
    return dict(scope='Python geometry/production replay, not native combat, not player test', maps=len(ma),protected_original_files=len(cfg['source_files']),
                original_index_sha={k:v for k,v in cfg['source_files'].items() if '/index' in k}, first_pass=30,second_pass=60,
                confirmed_seal_maps=sum(m['seals']!=m['prior_effective_seals'] for m in ma.values()),seal_swaps=sum(x['old']!=x['new'] for m in ma.values() for x in m['changes']),
                fresh_route_reproductions=cmp,near=near,existing_scenery_checker=scene_audit(DEST,False)['total'],rows=records)
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__);cli.add_argument('--reproduce',action='store_true');cli.add_argument('--out',type=Path)
    args=cli.parse_args();out=check(args.reproduce)
    if args.out:
        p=args.out.resolve();p.relative_to((ROOT/'tmp/checks').resolve());p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(canonical(out))
    print('offline maps',out['maps'],'protected files',out['protected_original_files'],'reproduced',len(out['fresh_route_reproductions']),'seal changes',out['confirmed_seal_maps'],out['seal_swaps'])

