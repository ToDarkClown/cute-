"""Immutable Gemini cluster input -> ordinary B2 props/low rows for generated Q09+.
No artwork changes; clear rectangles are composition-space only, never gameplay blockers.
"""
from __future__ import annotations
import functools
import hashlib
import json
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
INPUT = ROOT / 'design/garden-guard/m45-gemini/production_scene_clusters_input.json'
SCHEMA = 'm45.production-clusters/1'
INPUT_SCHEMA = 'm45-gemini.production-scene-clusters-input/2.0'

def cells(x, y, w, h):
    if w < 1 or h < 1 or x < 0 or y < 0 or x+w > 15 or y+h > 8:
        return frozenset()
    return frozenset(15*j+i for j in range(y,y+h) for i in range(x,x+w))

def stamped_input():
    stat = INPUT.stat()
    return _input(stat.st_size, stat.st_mtime_ns)

@functools.lru_cache(2)
def _input(_size, _mtime):
    raw = INPUT.read_bytes()
    d = json.loads(raw.decode('utf-8-sig'))
    if d['schema'] != INPUT_SCHEMA:
        raise ValueError('SCENE_INPUT_SCHEMA: unsupported production input')
    return hashlib.sha256(raw).hexdigest(), d

def real_resource(art, member):
    key = member['asset_alias']
    m = art.get(key)
    if not m or m['path'] != member['asset_path'] or m['b2_role'] != member['b2_role']:
        raise ValueError('SCENE_ASSET: unknown role, alias or path '+str(key))
    if max(abs(a-b) for a,b in zip(m['display_size'],member['display_size'],strict=True)) > .006:
        raise ValueError('SCENE_SCALE: source and approved B2 dimensions disagree '+key)
    if m['footprint'] != member['visual_span_cells_wh']:
        raise ValueError('SCENE_SPAN: '+key)
    ground = member['z_layer']=='ground'
    foot = [0,0] if ground else m['footprint']
    if foot!=member['footprint_cells_wh'] or ground!=member['deployable_overlay'] or ground!=(m['b2_role']=='low'):
        raise ValueError('SCENE_SOLID: '+key)
    return m

@functools.lru_cache(3)
def _verify(digest):
    from m45_scene import catalog
    sha, d = stamped_input()
    if sha != digest:
        raise ValueError('SCENE_INPUT_CHANGED: restart stage with one version')
    cats = catalog()
    ids = set()
    for g in d['clusters']:
        if g['id'] in ids: raise ValueError('SCENE_ID: duplicate '+g['id'])
        ids.add(g['id'])
        z = cats['regions'][g['region']]
        if g['region'] not in g['compatible_regions']: raise ValueError('SCENE_REGION')
        constraint = g['transform_constraints']
        if not constraint['scale_locked'] or constraint['max_scale']!=1 or constraint['min_scale']!=1:
            raise ValueError('SCENE_SIZE_UNLOCKED: '+g['id'])
        for m in g['members']: real_resource(z['art'],m)
    if len(ids)!=48 or any(sum(g['region']==r for g in d['clusters'])!=8 for r in cats['regions']):
        raise ValueError('SCENE_INPUT_INVENTORY: require eight complete definitions per biome')
    return True

def _member_rows(group, art, anchor, rng, use_sub):
    x,y=anchor%15,anchor//15; rows=[]; changed=[]
    locked={m['asset_alias'] for m in group['non_deformable_members']}
    for member in group['members']:
        k = key = member['asset_alias']; info=real_resource(art,member)
        # Keep solid/low semantics as well as visual span. A ground prop must never become a blocker.
        # Primary and scale-locked designs stay exactly as authored. Rare variety only for other accents.
        if use_sub and not changed and key not in locked and member['role']!='primary':
            legal=[s for s in group['legal_substitutes'].get(key,())
                   if s['asset_alias'] in art and s['asset_path']==art[s['asset_alias']]['path']
                   and s['b2_role']==info['b2_role'] and s['footprint_cells_wh']==info['footprint']
                   and not any(s['asset_alias']==m['asset_alias'] for m in group['members'])]
            if legal:
                k=rng.choice(legal)['asset_alias']; info=art[k]; changed.append({'from':key,'to':k})
        dx,dy=member['relative_offset_cells']; ox,oy=member['relative_offset_px']
        w,h=info['footprint']; xx,yy=x+dx,y+dy
        wx=60+56*xx+(w-1)*28+ox; wy=88+56*yy+(h-1)*28+oy
        row=[k,15*yy+xx,round(wx,3),round(wy,3),0,member['role']]
        rows.append((member['z_layer'],row))
    return rows,changed

def _group_raw_extent(art,rows):
    out=set()
    for r in rows:
        k=r[1]; w,h=art[r[0]]['footprint']
        out.update(cells(k%15,k//15,w,h))
    return out

def allocate(brief,seeds,z,initial,space,locked_rows,locked_receipts,b2_refill):
    sha,d=stamped_input(); _verify(sha)
    region=brief['region']; art=z['art']; rng=random.Random(int(seeds['scene']))
    defs=[g for g in d['clusters'] if g['region']==region]
    if not defs: raise ValueError('SCENE_REGION: '+region)
    locked=[r for r in locked_receipts if isinstance(r,dict)]
    forbidden_ids={r['cluster_id'] for r in locked}
    exclusives={r['exclusive_group'] for r in locked if r.get('exclusive_group')}
    obstacles=set(initial['keep'])|set(initial['top'])
    free=set(space)-obstacles
    for r in locked: free.difference_update(r['clearance_cells'])
    protected={r[0] for r in locked_rows if art[r[0]]['b2_role']=='main'}
    quota=2 if len(space)<72 else 3
    rows=[]; receipts={}; garden=[]; clear_total=set(); focus=[]
    maxsolids=min(len(space)-21, int(len(space)*.47))
    whole=0;used_defs=set(forbidden_ids);attempted=0;initial_free=set(free)
    for slot in range(max(0,quota-len(locked))):
        choices=[]
        for g in defs:
            if g['id'] in used_defs or g['exclusive_group'] and g['exclusive_group'] in exclusives: continue
            if any(m['asset_alias'] in protected for m in g['members']): continue
            if whole+g['total_solid_cells']>maxsolids:continue
            W,H=g['min_clear_area_wh']
            for y in range(9-H):
                for x in range(16-W):
                    attempted+=1
                    ext=cells(x,y,W,H)
                    if not ext<=free:continue
                    if g['id']=='SP-01' and (x==0 or y==0 or x+g['bounding_cells_wh'][0]>=15 or y+g['bounding_cells_wh'][1]>=8):continue
                    # Spread groups in different visual quadrants; keep some scenes compact and some lush.
                    xx=x+(W-1)*.5; yy=y+(H-1)*.5
                    spread=min((abs(xx-a)+abs(yy-b) for a,b in focus),default=0)
                    land=sum(m['b2_role']=='main' for m in g['members'])
                    tier=max(0,W*H-6)
                    value=(min(tier,16)*1.5+land*8 if slot==0 else -abs(tier-3)*.5)+min(spread,10)*1.8+g['main_priority']+rng.random()*24
                    if region=='snow' and not any(r['cluster_id'] in ('SN-03','SN-08') for r in [*locked,*receipts.values()]) and g['id'] in ('SN-03','SN-08'): value+=33
                    choices.append((value,g,x,y,ext))
        if not choices:break
        _,g,x,y,ext=max(choices,key=lambda a:a[0])
        group_id=len(receipts)+1; resolved,subs=_member_rows(g,art,15*y+x,rng,rng.randrange(5)==0)
        group_rows=[];members=[];ground=[];solids=[]
        for layer,r in resolved:
            r[4]=group_id;group_rows.append(r);rows.append((layer,r))
            fp=_group_raw_extent(art,[r]);is_low=layer=='ground'
            members.append({'asset_id':r[0],'origin_cell':r[1],'kind':layer,'solid_cells':[] if is_low else sorted(fp)})
            if is_low:ground+=list(fp)
            else:solids+=list(fp)
        assert set(ground).isdisjoint(solids) and set(ground+solids)<=ext
        if len(solids)!=len(set(solids)):raise ValueError('SCENE_MEMBER_COLLISION: '+g['id'])
        hooks=[]
        for hint in g['dynamic_hooks']:
            hx,hy=hint['offset_cells'];hook={**hint,'cell':15*(y+hy)+x+hx}
            if not (0<=x+hx<15 and 0<=y+hy<8):continue
            hooks.append(hook)
        receipts[group_id]={'cluster_id':g['id'],'name':g['name'],'group':group_id,'anchor_cell':15*y+x,'exclusive_group':g['exclusive_group'],
                        'clearance_cells':sorted(ext),'whole_members':len(resolved),'members':members,'substitutions':subs,
                        'solid_cells':sorted(solids),'ground_visual_cells':sorted(set(ground)),'scale':1,'rotation':0,'hooks':hooks}
        whole+=len(solids); used_defs.add(g['id'])
        if g['exclusive_group']: exclusives.add(g['exclusive_group'])
        protected.update(r[0] for r in group_rows if art[r[0]]['b2_role']=='main')
        focus.append((x,y));free-=ext;clear_total.update(ext)
    if not receipts and not locked:raise ValueError('SCENE_NO_WHOLE_CLUSTER: no regional recipe fits actual clear area/strategic cells')
    # Preserve the dynamic B2 edges+weather, while filling the space outside authored clusters
    # using the original compositor and its melee coverage test. Never narrow those assets to fit.
    keep=sorted(obstacles|clear_total|{k for r in locked for k in r['clearance_cells']})
    refill=b2_refill(keep) if receipts else initial
    props=[r for layer,r in rows if layer=='solid']; low=[r for layer,r in rows if layer=='ground']
    used=sum(len(_group_raw_extent(art,[r])) for r in props)
    selected_origin=set(); next_id=len(receipts)
    # Don't reintroduce a competing main building via the original B2 fill.
    exclusive_alias={m['asset_alias']:g['exclusive_group'] for g in defs if g['exclusive_group'] for m in g['members']
                     if m['b2_role']=='main' or ('blue' in g['exclusive_group'] and ('028' in m['asset_alias'] or '010' in m['asset_alias'] or 'blue_roof' in m['asset_alias']))}
    group_ids=sorted({r[4] for r in refill['props']})
    for n in group_ids:
        pr=[r for r in refill['props'] if r[4]==n];lo=[r for r in refill['low'] if r[4]==n]
        occupied=_group_raw_extent(art,pr); aliases={r[0] for r in pr}; inferred={exclusive_alias[a] for a in aliases if a in exclusive_alias}
        if occupied&clear_total or aliases&protected or inferred&exclusives:continue
        if used+len(occupied)>maxsolids:continue
        next_id+=1; used+=len(occupied);exclusives|=inferred
        protected.update(r[0] for r in pr if art[r[0]]['b2_role']=='main')
        for r in pr:props.append([*r[:4],next_id,r[5]]);selected_origin.add(r[1])
        for r in lo:low.append([*r[:4],next_id,r[5]])
    return ({**refill,'keep':initial['keep'],'top':initial['top'],'props':props,'low':low,
             'accents':[r for r in refill['accents'] if r[5] in selected_origin]},
            {'schema':SCHEMA,'input_schema':INPUT_SCHEMA,'input_sha256':sha,'region':region,'catalog_groups':len(defs),
             'bounded_anchor_checks':attempted,'initial_eligible_cells':len(initial_free),'placements':receipts})
