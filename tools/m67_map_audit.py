"""Independent audit of the isolated G series. Does not change maps, launch Godot or write saves."""
from __future__ import annotations
import argparse,collections,hashlib,json,itertools,math,random,statistics
from functools import lru_cache
from pathlib import Path
from m45_contract import ROOT,canonical,digest,site_info,box_cells
from m45_road_similarity import _paths,_describe,_compare
from m45_scene import catalog
from m45_scene_production import stamped_input
from m45_production_roads import library
from m45_capacity import intervals
FROZEN=ROOT/'game/tests/m67_frozen'
EVID=ROOT/'tmp/checks/m67-production/map-audit'
@lru_cache(maxsize=1)
def _art_ids():return {r['prototype_id'] for r in library()[0]}
def fun_status(c):
    b=c['brief'];r=c['route'];family=r.get('lineage',{}).get('prototype_id') or r['family']
    requested=bool(b.get('fun_requested'));exact=bool(requested and b.get('fun_family')==family)
    candidate=requested and family in _art_ids()
    return {'candidate':candidate,'exact_request':exact,'family':family,'status':('requested_shape' if exact else 'alternative_named_shape') if candidate else 'ordinary_fallback' if requested else 'not_scheduled'}
def read(p):return json.loads(p.read_bytes())
@lru_cache(maxsize=None)
def asset_hash(s):
    if not isinstance(s,str) or not s.startswith('res://'):raise ValueError(str(s))
    f=ROOT/'game'/s.removeprefix('res://')
    if not f.is_file():raise ValueError('MISSING_ASSET '+s)
    return hashlib.sha256(f.read_bytes()).hexdigest()
def coord(a):return a[0]+15*a[1]
def span(r):return [min(r),max(r)] if r else []
def h(s):return hashlib.sha256(canonical(s)).hexdigest()
def brief_audit(c,raw):
    b,r,g,s,rep=c['brief'],c['route'],c['goal'],c['scene'],c['report'];gid=c['id'];n=int(gid[1:]);kind=g['kind'];tr=[];bad=[]
    def ck(v,id):
        tr.append(id)
        if not v:bad.append(id)
    ck(gid==b['source']==b['id'],'real_g_identity')
    paths=_paths(r);lengths=[len(a)-1 for a in paths]
    ck(lengths==r['lengths'] and all(0<=x<15 and 0<=y<8 for line in paths for x,y in line),'bounds_lengths')
    ck(all(abs(p[0]-q[0])+abs(p[1]-q[1])==1 for line in paths for p,q in zip(line,line[1:])),'contiguous_transport')
    ck(sorted(set(r['road_cells']))==sorted({coord(x) for l in paths for x in l}),'road_footprint')
    mouths=[x['cell'] for x in r['mouths']]
    ck(set(mouths)=={coord(p[0])for p in paths} and len(mouths)==len(set(mouths)),'physical_entries')
    ck(len(mouths)>=b['mouth_range'][0] and len(mouths)<=b['mouth_range'][1],'mouth_brief')
    ck(not rep['rejects'],'producer_tactics_hard_gates')
    visible,_=site_info(r,s);loot=box_cells(g);free=visible-loot-set(g['seals'])
    ck(set(g['seals'])<=visible-loot and loot<=visible-set(g['seals']),'interactive_visible')
    ck(set(rep['advantages']) & free,'unlocked_strong_seats')
    ck(g['high_cell']in free,'free_high_ground')
    ck(not set(s['solid'])&set(s['free_cells']) and not set(s['click_audit']['covered_foot_cells']) and not s['click_audit']['obscured_item_badge_cells'],'scenery_clicks')
    shape_sizes=[];used=set()
    for name,foot in g['box_footprints'].items():
        p=g['boxes'][name];shape_sizes.append(len(foot))
        ck(set(foot)=={p} or p%15<14 and p//15<7 and set(foot)=={p,p+1,p+15,p+16},'box_shape_'+name)
        ck(not set(foot)&used,'box_no_overlap_'+name);used.update(foot)
    ck(s['region']==b['region']==s['atmosphere']['region'] and b['region_no']==s['region_no'],'regional_b2_renderer')
    for k in s['background'].values():asset_hash(k)
    if not (ROOT/'game'/b['bgm'].removeprefix('res://')).is_file():bad.append('regional_bgm_file')
    for key,x in s['resources'].items():ck(asset_hash(x['path'])==x['sha256'],'resource_sha_'+key)
    arts=catalog()['regions'][s['region']]['art']
    ck(all(o['scale']==[1,1] and o['rotation']==0 and all(abs(a-b)<.0011 for a,b in zip(o['world_rect'][2:],arts[o['asset_id']]['display_size']))for o in s['objects']),'all_authored_sizes')
    ck(all(not set(o['footprint_cells']) & set(s['solid']) for o in s['objects'] if o['kind']=='ground'),'ground_overlay_not_solid')
    ck(len(s['groups'])>=2 and any(x[0] in s['resources'] and s['resources'][x[0]]['b2_role']=='main' for x in s['props']),'b2_landmark')
    home=s['home'];asset_hash(home['path'])
    for x in home['skin_fits'].values():asset_hash(x['path'])
    ck(all(not x['covered_legal_foot_cells'] and not x['other_road_footprints'] and not x['cap_uncovered_samples'] and (x.get('exposed_south_spur_px') is None or x['exposed_south_spur_px']>=9) for x in home['skin_fits'].values()),'whole_body_shop_skin_fit')
    ck(bool(home['skin_fits']) if kind!='dual' else len(home['targets'])==2,'warehouse_or_two_baskets')
    ss=s.get('production_clusters',{});groups=ss.get('placements',[]);group_ids=[x['cluster_id']for x in groups]
    if groups:
        source_sha,src=stamped_input();recipes={i['id']:i for i in src['clusters']};ex=[z['exclusive_group'] for z in groups if z['exclusive_group']]
        ck(ss['input_sha256']==source_sha and len(set(ex))==len(ex) and len(set(group_ids))==len(groups),'source_cluster_provenance')
        for z in groups:
            rec=recipes[z['cluster_id']]
            actual=[p for p in s['props']+s['low'] if p[4]==z['group']]
            ck(rec['region']==s['region'] and z['scale']==1 and z['rotation']==0 and len(rec['members'])==z['whole_members']==len(z['members']) and sorted((p[0],p[1]) for p in actual)==sorted((m['asset_id'],m['origin_cell']) for m in z['members']),'whole_group_'+z['cluster_id'])
            ck(set(z['solid_cells'])<=set(s['solid']) and set(z['ground_visual_cells']).isdisjoint(s['solid']) and set(z['clearance_cells']).isdisjoint(r['road_cells']),'group_space_'+z['cluster_id'])
    else:ck(n<=8,'legacy_b2_only_on_first_8')
    stars=sum(p[0] in ('star','littleStar') for p in s['props'])
    ck(s['region']!='snow' or stars>=2,'winter_festive')
    p=g.get('special',{});target={}
    if kind=='boss':
        i=p['boss_lane'];target={'lane':i,'length':lengths[i],'config':p['boss'],'entry_wave':p['boss_wave'],'cleanup':p['cleanup_wave'],'added':b['boss_added']}
        ck(33<=lengths[i]<=37 and p['boss_wave']<p['cleanup_wave']<=len(c['wave']['waves']),'actual_boss_lane_and_cleanup')
    elif kind=='escort':
        i=p['lane'];target={'lane':i,'length':lengths[i],'station_cells':[x['cell'] for x in p['stations']]}
        ck(32<=lengths[i]<=40 and len(p['stations'])==4 and len(p['wave_plan'])==7 and [v['mode'] for v in p['wave_plan']]==['drive','hold','drive','hold','drive','hold','drive'],'actual_escort_4_sections')
    elif kind=='counterraid':
        z=[x for x in p['markers'] if x['type']=='counterraid_nest'];target={'enemy':[v['enemy']for v in z],'cell':[v['cell']for v in z]}
        ck(len(z)==2 and all(x['cell']==coord(paths[x['lane']][0]) and x['enemy'] in ('shell_thrower','burrow_mole','chestnut_slinger') for x in z),'two_entrance_threats')
    elif kind=='outpost':
        o=g['outpost'];target={'ratio':o['position_ratio'],'cell':o['cell'],'facing':o['facing'],'approach':o['approach_feet']}
        ck(.40<=o['position_ratio']<=.60 and set((k//15-o['cell']//15)for k in set(o['guard_feet'])&free)>={-1,1} and bool(free&set(o['approach_feet'])),'outpost_flanks_and_approach')
    elif kind=='sluice':
        target=dict(rep['special']);ck(len(mouths)==2 and len(paths)==4 and target['max_shared_bank_coverage']<.80 and all(target['exclusive_bank_seats']) and p['wetland_cells'],'sluice_two_banks')
    elif kind=='dual':
        cells=[t['cell']for t in home['targets']];target={'cells':cells,'distance_px':round(math.dist(divmod(cells[0],15),divmod(cells[1],15))*56,2)}
        ck(set(cells)=={coord(l[-1])for l in paths} and len(set(cells))==2 and all(z['hp']>0 for z in home['targets']),'dual_independent_terminals')
    rank=lambda g0:(len(g0),sorted(g0))
    big=[name for name,feet in g['box_footprints'].items() if len(feet)==4]
    W=c['wave']['waves'];source=r.get('lineage',{})
    rr=ROOT/'tmp/checks/m67-production/rejections'/(gid+'.json');rejects=read(rr) if rr.exists() else []
    counts=collections.Counter(q.get('code') or q.get('rejected',{}).get('code') or q.get('reason','unknown').split(':')[0][:70] for q in rejects)
    raw_asset_pose=[(o['asset_id'],o['group'],o['world_rect'],o['footprint_cells'])for o in s['objects']]
    return dict(id=gid,candidate=c['candidate_id'],file_sha=hashlib.sha256(raw).hexdigest(),region=b['region'],bgm=b['bgm'],segment=b['segment'],stage=b['stage'],difficulty=b['difficulty'],goal=kind,target=target,
         fun=fun_status(c),family=r['family'],name=r['family_label'],source=source,seeds=c['seeds'],route_steps=lengths,entry=mouths,home=r['home_cell'],face=r['home_facing'],treasure_sizes=g['box_footprints'],large_treasure=big,
         seals=g['seals'],free_opening=len(free),golden=rep['advantages'],high=g['high_cell'],scenery_objects=len(s['objects']),scenery_hash=h(raw_asset_pose),authored_cluster_ids=group_ids,landmark_groups=len(s['groups']),native_dynamic=s['atmosphere'],assets=list(s['resources']),shop_fits=len(home['skin_fits']),winter_stars=stars,win_not_asserted=True,wave_families=[w['family']for w in W],direct=[len(w['spawns'])for w in W],rejection_count=len(rejects),rejection_codes=dict(counts),geo_sig=rep['tactical_signature'],assertions=len(tr),errors=bad)



def geometry_coverage(c):
    """Opening/paid disposition only, not estimated shots or a winning simulation."""
    r,s,g,rep=c['route'],c['scene'],c['goal'],c['report']
    visible,_=site_info(r,s);pads=visible-box_cells(g);free=pads-set(g['seals']);pp=_paths(r);out={}
    # True attack radii of unlocked ranged actors. Support delivery is not attack.
    for key,v in rep['actors'].items():
        if v['role']!='ranged':continue
        tiers=[]
        for mult in (1.,1.12,1.25):
            scores={}
            for k in sorted(pads):
                radius=math.floor(v['radius']*mult+.5)+(v['high_radius']-v['radius'] if k==g['high_cell'] else 0)
                arcs=[intervals(p,k,radius) for p in pp]
                scores[k]=sum(z-a for ar in arcs for a,z in ar)
            best=max(free,key=lambda k:(scores[k],-k));tiers.append(dict(total_free_coverage_px=round(sum(scores[k]for k in free),2),strongest_free_cell=best,strongest_free_px=round(scores[best],2),sealed_coverage_px={k:round(scores[k],2)for k in g['seals']}))
        out[key]=dict(base_plain_radius=v['radius'],base_high_radius=v['high_radius'],E0_E1_E2=tiers)
    return out

def _j(a,b):return len(a&b)/max(1,len(a|b))
def _tiles(rows,cs,order,target,ncol,blind=False):
    """Scalable offline *silhouette* wall: no title/theme hints in blind mode. Not engine imagery."""
    width,height=154,95;nrow=(len(order)+ncol-1)//ncol
    buf=[f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width*ncol} {height*nrow}" width="{width*ncol}" height="{height*nrow}"><rect width="100%" height="100%" fill="#faf8ec"/>']
    for i,idx in enumerate(order):
        x=(i%ncol)*width;y=(i//ncol)*height;ids,sel=rows[idx]['id'],cs[idx];r=sel['route']
        if blind:label=f'{i+1:02}'
        else:label=ids
        buf.append(f'<g transform="translate({x} {y})"><rect x="2" y="2" width="150" height="91" rx="6" fill="#eae6d7"/><text x="6" y="15" font-size="12" fill="#283b37" font-family="sans-serif">{label}</text>')
        for line in _paths(r):
            coords=' '.join(f'{11+9*a},{21+9*b}' for a,b in line)
            buf.append(f'<polyline points="{coords}" fill="none" stroke="#806644" stroke-width="4.1" stroke-linecap="round" stroke-linejoin="round"/>')
        if not blind:
            for mouth in r['mouths']:
                a,b=mouth['cell']%15,mouth['cell']//15;buf.append(f'<circle cx="{11+9*a}" cy="{21+9*b}" r="2.7" fill="#578b60"/>')
            home=sel['scene']['home'];h=(list(t['cell']for t in home.get('targets',[])) or [r['home_cell']])
            for k in h:buf.append(f'<rect x="{8+9*(k%15)}" y="{18+9*(k//15)}" width="6" height="6" fill="#c86a40"/>')
        buf.append('</g>')
    target.write_text(''.join(buf)+'</svg>',encoding='utf-8')

def produce(out=EVID):
    expected=[f'G{i:03}' for i in range(1,301)];out.mkdir(parents=True,exist_ok=True);cs=[];rows=[];scene=[];descs=[]
    for gid in expected:
        path=FROZEN/(gid+'.json');data=path.read_bytes();c=json.loads(data);cs.append(c);r=brief_audit(c,data)
        r['reach_by_evolution']=geometry_coverage(c);rows.append(r);descs.append(_describe(_paths(c['route'])))
        s=c['scene'];scene.append((set((x['asset_id'],bool(x['kind']=='solid'),int(round(x['world_rect'][0]/56)),int(round(x['world_rect'][1]/56)))for x in s['objects']),set(r['authored_cluster_ids']),set(r['golden'])))
    nearest=[None]*len(rows);pairs=[];scene_issues=[];scene_hot=[]
    for i,j in itertools.combinations(range(len(rows)),2):
        a,b=rows[i],rows[j];v=_compare(descs[i],descs[j],cs[i]['report'],cs[j]['report'])
        if v['reject']:pairs.append([a['id'],b['id'],v])
        for x,y in [(i,j),(j,i)]:
            if nearest[x] is None or v['score']>nearest[x]['score']:nearest[x]=dict(v,other=rows[y]['id'])
        if a['region']==b['region']:
            same=a['scenery_hash']==b['scenery_hash'];ji=_j(scene[i][0],scene[j][0]);ci=_j(scene[i][1],scene[j][1]);fi=_j(scene[i][2],scene[j][2])
            hit={'a':a['id'],'b':b['id'],'same_segment':a['segment']==b['segment'],'same_scene':same,'soc_jaccard':round(ji,4),'recipe_jaccard':round(ci,4),'golden_jaccard':round(fi,4),'road_score':v['score']}
            if same:scene_issues.append(hit)
            scene_hot.append(hit)
    for i,v in enumerate(nearest):rows[i]['nearest_road']=v
    seg=[{'segment':n+1,'ids':[v['id']for v in rows[n*5:n*5+5]],'region':rows[n*5]['region'],'difficulty':[v['difficulty']for v in rows[n*5:n*5+5]],'goals':[v['goal']for v in rows[n*5:n*5+5]]} for n in range(60)]
    gerr=[]
    if any(len({rows[i]['region'] for i in range(n*5,n*5+5)})!=1 for n in range(60)):gerr.append('five_level_span')
    if any(a['region']==b['region'] for a,b in zip(seg,seg[1:])):gerr.append('no_adjacent_equal_region')
    if dict(collections.Counter(r['region']for r in rows))!={name:50 for name in ('spring','summer','autumn','forest','snow','ancient')}:gerr.append('50_per_region')
    rr=collections.Counter()
    for a in rows:rr.update(a['rejection_codes'])
    report={'schema':'m67.map-audit/1','scope':'Final candidate files. Offline geometry, layout, resource hashes and geometric estimates. No playthrough or native/QA claim.',
     'total':len(cs),'offline_checks':sum(x['assertions']for x in rows),'errors':[(x['id'],x['errors']) for x in rows if x['errors']],'global_errors':gerr,
     'counts':{k:dict(collections.Counter(r[k]for r in rows)) for k in ('region','stage','difficulty','goal')},
     'pairs':len(rows)*(len(rows)-1)//2,'canonical_geometries':len(set(x[0]for x in descs)),'duplicate_roads':pairs,'identical_scenes':scene_issues,
     'closest_roads':sorted(((r['id'],r['nearest_road'])for r in rows),key=lambda t:-t[1]['score'])[:20],
     'same_region_scene_pairs':len(scene_hot),'closest_same_region_scenery':sorted(scene_hot,key=lambda x:-x['soc_jaccard'])[:25],
     'closest_same_five_scenery':sorted((v for v in scene_hot if v['same_segment']),key=lambda x:-x['soc_jaccard'])[:25],
     'rejections':dict(rr.most_common()),'rejected_count':sum(rr.values()),'legacy_failed':[{'file':p.name,'cause':p.read_text('utf8')}for p in sorted((ROOT/'tmp/checks/m67-production/rejections').glob('*.failed.txt'))],
     'recipe_pool':len(set(q for r in rows for q in r['authored_cluster_ids'])),'recipe_placements':sum(len(r['authored_cluster_ids'])for r in rows),'legacy_b2':[r['id']for r in rows if not r['authored_cluster_ids']],
     'assets':len({(x['path'],x['sha256'])for c in cs for x in c['scene']['resources'].values()}),'art_objects':sum(x['scenery_objects'] for x in rows),'shop_fits':sum(x['shop_fits']for x in rows),
     'one_square':sum(sum(len(z)==1 for z in r['treasure_sizes'].values())for r in rows),'large':sum(len(r['large_treasure'])for r in rows),'free_pad_range':span([r['free_opening']for r in rows]),'snow_stars_range':span([r['winter_stars']for r in rows if r['region']=='snow']),
     'fun_status':dict(collections.Counter(r['fun']['status']for r in rows)),'fun_ids':[r['id'] for r in rows if r['fun']['candidate']],'bosses':[{'id':r['id'],**r['target']}for r in rows if r['goal']=='boss'],
     'seals':sum(len(r['seals'])for r in rows),'segments':seg,'rows':rows}
    (out/'map-audit.json').write_bytes(canonical(report));_tiles(rows,cs,list(range(len(rows))),out/'all300.svg',10)
    blind=[i for i,r in enumerate(rows) if r['fun']['candidate']];random.Random(671225).shuffle(blind)
    _tiles(rows,cs,blind,out/'blind34.svg',6,True)
    import csv
    with (out/'blind-key.csv').open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.writer(f);w.writerow(('盲看编号','G号','实际原型','来源类型','图形族','是否经玩家辨认'));w.writerows((k+1,rows[n]['id'],rows[n]['name'],rows[n]['fun']['status'],rows[n]['fun']['family'],'未验')for k,n in enumerate(blind))
    print(json.dumps({k:v for k,v in report.items() if k in ('total','offline_checks','global_errors','errors','duplicate_roads','pairs','canonical_geometries','identical_scenes','recipe_pool','recipe_placements','assets','art_objects','shop_fits','one_square','large','free_pad_range','snow_stars_range','fun_status','seals','rejected_count')},ensure_ascii=False))
    return int(bool(gerr or pairs or scene_issues or report['errors']))
if __name__=='__main__':raise SystemExit(produce())

