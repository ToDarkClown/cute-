"""Offline Q scenery: replay the reviewed B2 compositor, preserve asset sizes and hard group locks.
No runtime game process, original HTML write or campaign data access. Absolute board-space output.
"""
import atexit, copy, functools, hashlib, json, math, os, subprocess, threading
from pathlib import Path
from m45_scene_home import scan,center
ROOT=Path(__file__).resolve().parents[1];STATE=threading.Lock();PROC=None
CATALOG=ROOT/'tools/m45_scene_catalog.json'
RECIPE='a0d59df91b2913d78d6c1c62e4cc2910311824eff0279e2bfedb51fdd23e0744'
@functools.lru_cache(maxsize=1)
def catalog():return json.loads(CATALOG.read_text('utf8'))
def close():
    global PROC
    with STATE:
        if PROC is not None:
            try:PROC.stdin.close();PROC.wait(timeout=2)
            except (OSError,subprocess.TimeoutExpired):PROC.terminate();PROC.wait(timeout=3)
        PROC=None
atexit.register(close)
def request(doc):
    global PROC
    with STATE:
        if PROC is None or PROC.poll() is not None:
            PROC=subprocess.Popen(['node',str(ROOT/'tools/m45_b2_scene_worker.cjs')],cwd=ROOT,stdin=subprocess.PIPE,stdout=subprocess.PIPE,
                                  encoding='utf8',text=True,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
        PROC.stdin.write(json.dumps(doc,separators=(',',':'))+'\n');PROC.stdin.flush();line=PROC.stdout.readline()
        if not line:raise ValueError('B2_WORKER: approved recipe did not return a row')
        r=json.loads(line)
        if 'error' in r:raise ValueError('B2_COMPOSE: '+str(r['error']))
        return r['result']
def keys(items):return set(int(x) for x in items)
def compact(x):return json.dumps(x,sort_keys=True,separators=(',',':'),ensure_ascii=False)
def sig(x):return hashlib.sha256(compact(x).encode()).hexdigest()
def box_o(resource,k):
    x,y=k%15,k//15;n,m=resource['footprint']
    if x+n>15 or y+m>8:raise ValueError('B2_FOOTPRINT: outside board')
    return [15*(y+j)+x+i for j in range(m) for i in range(n)]
def _scene_resource(c,z,key):
    m=z['art'][key];source=c['sources'][m['path']]
    return {**m,**{k:source[k] for k in ('tight_alpha_bbox','source_size','sha256')}}
def boxes_touch(a,b):return a[0]<b[0]+b[2] and b[0]<a[0]+a[2] and a[1]<b[1]+b[3] and b[1]<a[1]+a[3]
def click_audit(c,sources,objs,free):
    """Native alpha>=.55, sampled at true display size. Feet stay legal unless actually obscured.
    Palette objects can overhang nominal assigned cells at the edges, even if rounded 2x2, etc.
    Never declare a tall source blocking its whole transparent rectangle.
    """
    from m45_scene_home import _bits
    foot=[(0,0),(4,0),(-4,0),(0,-4),(0,4)]
    panel=[(dx,dy) for dx in (-19,-9,0,9,19) for dy in (-22,-12,0,9,18)]
    # Final three are the native treasure award badge/label attachment and the sealed-slot price pip.
    labels=[(-14,-23),(0,-26),(14,-23),(19,-21),(-9,18),(9,18),(19,16)]
    counts={};lostf=[];lostp=[];hitprops=0
    for k in free:
        cx,cy=center(k)
        adjacent=[]
        for o in objs:
            if o['kind']!='solid':continue
            x,y,w,h=o['alpha_rect']
            if x<=cx+24 and x+w>=cx-24 and y<=cy+21 and y+h>=cy-29:
                m=sources[o['asset_id']];px,py=m['source_size'];x0,y0,W,H=o['world_rect'];raw=c['sources'][m['path']]
                adjacent.append((x0,y0,W,H,px,py,(px+7)//8,_bits(raw['solid_mask_z64'])))
        if not adjacent:continue
        hitprops+=len(adjacent)
        def hits(off):
            x,y=cx+off[0],cy+off[1]
            for x0,y0,w,h,px,py,stride,data in adjacent:
                ix=math.floor((x-x0)*px/w);iy=math.floor((y-y0)*py/h)
                if 0<=ix<px and 0<=iy<py and data[iy*stride+ix//8]&(128>>(ix%8)):return True
            return False
        feet=sum(map(hits,foot));body=sum(map(hits,panel));label=sum(map(hits,labels))
        if feet or body or label:counts[str(k)]=[feet,body,label]
        if feet:lostf.append(k)
        if body>=4 or label>=2:lostp.append(k)
    return {'tested_cells':len(free),'samples_per_cell':[len(foot),len(panel),len(labels)],'opacity_threshold':.55,
            'adjacent_alpha_rects_flagged_for_pixel_test':hitprops,'any_painted_pixels':counts,
            'covered_foot_cells':lostf,'obscured_item_badge_cells':lostp,'blocked':sorted(set(lostf)|set(lostp))}
def rect_data(m,origin,centered=True):
    x,y=origin;w,h=m['display_size'];sw,sh=m['source_size'];l,t,r,b=m['tight_alpha_bbox']
    if centered:x-=w/2;y-=h/2
    return [[round(v,3) for v in (x,y,w,h)],[round(v,3) for v in (x+l*w/sw,y+t*h/sh,(r-l)*w/sw,(b-t)*h/sh)]]
@functools.lru_cache(256)
def _home(region,geometry):
    return scan(catalog(),region,json.loads(geometry))
def compose(brief,route,seeds,locked_groups=None,prior=None):
    c=catalog();region=brief['region'];z=c['regions'][region]
    if int(brief.get('region_no',z['region_no']))!=z['region_no']:raise ValueError('B2_REGION: inconsistent region index')
    lanes=route['expanded'];road=keys(route['road_cells']);home=route['home_cell'];terminal=route['terminal_cell']
    restricted=keys(route.get('reserved_cells',[]))|keys(route.get('special',{}).get('reserved_cells',[]))|{home}
    if route.get('special',{}).get('kind')=='dual':
        from m45_q06 import basket_scene_home
        house,house_guard=basket_scene_home(c,region,route)
    else:house,house_guard=_home(region,compact({k:route.get(k) for k in ('home_facing','terminal_cell','home_cell','road_cells','home_spur','home_junction')}))
    fixed=road|restricted|set(house_guard)
    # An entrance nest is a real road fixture, not an off-road 2x2 building.
    # Keep its clickable drawing/sign clear of scenic paint *without reserving any gameplay pad*.
    marker_ink=[]
    if int(brief['id'][1:])>=9:
        for mark in route.get('special',{}).get('markers',[]):
            bounds=mark.get('ink',[])
            if len(bounds)==4:
                x,y,right,bottom=bounds
                if right>x and bottom>y:marker_ink.append([x,y,right-x,bottom-y])
    visual_only=set()
    for k in range(120) if marker_ink else ():
        x,y=center(k)
        if any(boxes_touch([x-28,y-28,56,56],rect) for rect in marker_ink):visual_only.add(k)
    keep_for_loot=keys(route.get('scenery_keep_cells',[]))
    failed={sid:[v['cap_uncovered_samples'],v['other_road_footprints']] for sid,v in house['skin_fits'].items() if v['cap_uncovered_samples'] or v['other_road_footprints']}
    inkfeet={sid:v['covered_legal_foot_cells'] for sid,v in house['skin_fits'].items() if v['covered_legal_foot_cells']}
    if inkfeet:raise ValueError('B2_HOME_BLOCKS_LEGAL_FOOT: original warehouse ink covers legal foot or fringe '+compact(inkfeet))
    short_spur={sid:v['exposed_south_spur_px'] for sid,v in house['skin_fits'].items() if v.get('exposed_south_spur_px') is not None and v['exposed_south_spur_px']<9}
    if short_spur:raise ValueError('B2_SHORT_SPUR: actual unchanged models hide the stub '+compact(short_spur))
    if failed:raise ValueError('B2_WAREHOUSE: cap exposure or another road covered '+compact(failed))
    exclusive=(prior is not None and prior.get('independent_scene_seed')==int(seeds['scene']) and prior.get('region')==region and prior.get('route_geometry')==route.get('fingerprint',sig(route['expanded'])))
    if exclusive:
        # Only atmosphere changed. Reuse the previous solid/ground/decor rows literally.
        # Locked groups therefore need no reroll or renumbering. Keep complete resource data for new edge aliases.
        result=copy.deepcopy(prior);mouths={m['cell'] for m in route['mouths']};block=[v['world_rect'] for v in house['skin_fits'].values()]+[r[k] for r in house.get('targets',[]) for k in ('world_rect','hp_rect') if k in r]
        block.extend(marker_ink)
        for k in mouths:
            x,y=center(k);block.append([x-30,y-28,60,56])
        ed=request({'op':'edges','zone':z['region_no']-1,'env':int(seeds['atmosphere'])&0xffffffff,'lanes':lanes})
        result['edges']=[]
        result['resources']={k:v for k,v in result['resources'].items() if k in {p[0] for p in result['props']+result['low']+result['accents']}}
        for file,x,y,w,h,k in ed:
            rect=[x,y,w,h]
            if not boxes_touch(rect,[0,0,960,540]) or any(boxes_touch(rect,r) for r in block):continue
            path=file.replace('game/','res://',1);a=c['decor_alias_by_path'][path];src=c['sources'][path];result['edges'].append([a,x,y,w,h,k])
            if a not in result['resources']:result['resources'][a]={'alias':a,'path':path,'source_size':src['source_size'],'display_size':[w,h],'footprint':[0,0],'tight_alpha_bbox':src['tight_alpha_bbox'],'sha256':src['sha256'],'b2_role':'decor'}
        result['atmosphere']={'seed':int(seeds['atmosphere']),'region':region,'renderer':'M32-B2 biome feedback','edge_count':len(result['edges'])}
        return result
    mouthkeys=keys([a['cell'] for a in route.get('mouths',[])])
    lockids=keys([x['id'] if isinstance(x,dict) else x for x in (locked_groups or [])]);orig_objects=[]
    holdparts=[];holdlow=[];holdaccent=[];holdcells=set()
    if lockids:
        if not prior or prior.get('region')!=region:raise ValueError('LOCK_GROUP_CONTEXT: missing or different region')
        if not lockids.issubset({g['id'] for g in prior['groups']}):raise ValueError('LOCK_GROUP_ID: missing group')
        holdparts=copy.deepcopy([p for p in prior['props'] if p[4] in lockids]);holdlow=copy.deepcopy([p for p in prior['low'] if p[4] in lockids])
        origin=keys(p[1] for p in holdparts);holdaccent=copy.deepcopy([p for p in prior['accents'] if p[5] in origin])
        for row in holdparts+holdlow:holdcells.update(box_o(z['art'][row[0]],row[1]))
        if (fixed|keep_for_loot) & holdcells:raise ValueError('LOCK_GROUP_CONFLICT: protected road/warehouse/treasure/occupied cells '+str(sorted((fixed|keep_for_loot)&holdcells)))
    space=sorted(set(range(120))-fixed-keep_for_loot-holdcells-visual_only)
    if len(space)<21 and not lockids:raise ValueError('B2_NO_SPACE: fewer than 21 deployable cells before scenery')
    args={'zone':z['region_no']-1,'seed':int(seeds['scene'])&0xffffffff,'env':int(seeds['atmosphere'])&0xffffffff,'lanes':lanes,'free':space,'level':int(str(brief['source']).removeprefix('G'))}
    raw=request(args);production=None;locked_receipts=[]
    if int(brief['id'][1:])>=9:
        from m45_scene_production import allocate
        locked_receipts=[p for p in (prior or {}).get('production_clusters',{}).get('placements',[]) if p['group'] in lockids]
        raw,production=allocate(brief,seeds,z,raw,space,holdparts,locked_receipts,lambda keep:request({**args,'keep':keep}))
    ng={p[4] for p in raw['props']};total=(len(prior['groups']) if lockids else len(ng)); fresh=sorted(ng)[:max(0,total-len(lockids))]
    if lockids and len(lockids)<total and not fresh:raise ValueError('LOCK_GROUP_NO_SPACE: no space for unlocked clusters')
    available=iter(i for i in range(1,100) if i not in lockids);remap={i:next(available) for i in fresh}
    def rows(key):return [[*p[:4],remap[p[4]],p[5]] for p in raw[key] if p[4] in remap]
    props=holdparts+rows('props');low=holdlow+rows('low');sources={};objs=[];solid=set();ground=set()
    if len({p[4] for p in props})<2:raise ValueError('B2_NO_COMPOSITION: fewer than two scenic groups')
    for kind,ss in [('solid',props),('ground',low)]:
        for key,k,x,y,g,why in ss:
            m=_scene_resource(c,z,key);sources[key]=m;occ=box_o(m,k);rect,alpha=rect_data(m,(x,y))
            if (set(occ)&(fixed|solid|ground)):raise ValueError('B2_OCCUPANCY: overlapping scenery, income site or road')
            if kind=='solid':solid.update(occ)
            else:ground.update(occ)
            objs.append({'id':f'{g}:{kind}:{k}:{key}','group':g,'asset_id':key,'asset':m['path'],'role':why,'kind':kind,'world_rect':rect,'alpha_rect':alpha,'source_alpha_bbox':m['tight_alpha_bbox'],'footprint_cells':occ,'scale':[1,1],'rotation':0})
    hosts=keys(p[1] for p in rows('props'))
    def decorate(p,edges=False):
        file,x,y,w,h,k=p;path=file.replace('game/','res://',1);name=c['decor_alias_by_path'].get(path)
        if not name:raise ValueError('B2_UNREGISTERED_DECOR: '+path)
        if name not in sources:
            s=c['sources'][path];sources[name]={'alias':name,'path':path,'source_size':s['source_size'],'display_size':[w,h],'footprint':[0,0],'tight_alpha_bbox':s['tight_alpha_bbox'],'sha256':s['sha256'],'b2_role':'decor'}
        return [name,x,y,w,h,k]
    ac=holdaccent+[decorate(r) for r in raw['accents'] if r[5] in hosts]
    for alias,x,y,w,h,k in holdaccent:
        if alias not in sources:sources[alias]=copy.deepcopy(prior['resources'][alias])
    ed=[];excludes=list(marker_ink)
    for k in mouthkeys:
        x,y=center(k);excludes.append([x-30,y-28,60,56])
    excludes.extend(v['world_rect'] for v in house['skin_fits'].values())
    excludes.extend(r[k] for r in house.get('targets',[]) for k in ('world_rect','hp_rect') if k in r)
    for row in raw['edges']:
        shape=row[1:5]
        if boxes_touch(shape,[0,0,960,540]) and not any(boxes_touch(shape,ex) for ex in excludes):
            ed.append(decorate(row,True))
    groups=[];allids=sorted({p[4] for p in props})
    for g in allids:
        oo=[o for o in objs if o['group']==g];rr=[o['alpha_rect'] for o in oo]
        x=min(a[0] for a in rr);y=min(a[1] for a in rr);right=max(a[0]+a[2] for a in rr);bottom=max(a[1]+a[3] for a in rr)
        groups.append({'id':g,'members':[o['id'] for o in oo],'world_rect':[round(a,3) for a in (x,y,right-x,bottom-y)],
                       'footprint_cells':sorted({k for o in oo for k in o['footprint_cells']}),'roles':[o['role'] for o in oo],
                       'fingerprint':sig([o for o in oo]+[p for p in ac if p[5] in {j for o in oo for j in o['footprint_cells']}])})
    free=sorted(set(range(120))-road-restricted-solid)
    audit=click_audit(c,sources,objs,free)
    home_items=sorted((set(house.get('avoid_cells',[])) if house.get('kind')=='dual' else set().union(*(v['treasure_envelope_conflicts'] for v in house['skin_fits'].values()))) & set(free))
    audit['home_obscured_item_envelopes']=home_items
    audit['blocked']=sorted(set(audit['blocked'])|set(home_items))
    if set(audit['blocked'])&keep_for_loot:raise ValueError('B2_OCCLUDED_LOCKED_SITE: protected treasure or seal hotspot behind real art')
    if len(free)<17:raise ValueError('B2_TOO_LITTLE_FREE: '+str(len(free)))
    if not any(124<o['world_rect'][0]+o['world_rect'][2]*.5<844 and 121<o['world_rect'][1]+o['world_rect'][3]*.5<455 for o in objs if o['kind']=='solid'):raise ValueError('B2_EDGE_ONLY: empty interior; leave original art size, refuse this seed')
    if not any(sources[p[0]]['b2_role']=='main' for p in props):raise ValueError('B2_NO_LANDMARK: no full-size regional main asset fits')
    env={'seed':int(seeds['atmosphere']),'region':region,'renderer':'M32-B2 biome feedback','edge_count':len(ed)}
    extra={}
    if production is not None:
        accepted=[{**r,'group':remap[i]} for i,r in production['placements'].items() if i in remap]
        production['placements']=sorted([*locked_receipts,*accepted],key=lambda e:e['group'])
        production['native_environment']='existing M32-B2 regional renderer; hook cells are optional locations, not new particle emitters'
        production['free_low_cells']=sorted({k for item in production['placements'] for k in item['ground_visual_cells']} & set(free))
        if not production['placements']:raise ValueError('SCENE_NO_WHOLE_CLUSTER: no complete source cluster survived')
        if region=='snow' and sum(r[0] in ('star','littleStar') for r in props)<2:
            raise ValueError('SCENE_SNOW_STARS: keep two or more actual festive trees within playfield')
        production['visual_clearance_only']={'marker_ink_xywh':marker_ink,'cells':sorted(visual_only)}
        extra['production_clusters']=production
        for o in objs:
            if o['kind']=='ground':
                o['visual_cells']=o['footprint_cells'];o['footprint_cells']=[]
    return {**extra,'schema':'m45.b2-scene/1','route_geometry':route.get('fingerprint',sig(route['expanded'])),'region':region,'region_no':z['region_no'],'background':z['background'],'home':house,
            'props':props,'low':low,'accents':ac,'edges':ed,'objects':objs,'groups':groups,'resources':sources,'free_cells':free,'solid':sorted(solid),
            'home_protected_cells':list(house_guard),'technical_reserved':sorted(restricted),'atmosphere':env,'keep':raw['keep'],'top':raw['top'],'blocked_click_cells':audit['blocked'],'click_audit':audit,
            'recipe_sha256':RECIPE,'grid':[15,8],'board_size':[960,540], 'independent_scene_seed':int(seeds['scene'])}

