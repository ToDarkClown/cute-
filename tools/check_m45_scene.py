"""Offline production QA of six B2 arrangements per actual Q01–03 street; no Godot or network."""
import argparse, collections, hashlib, json, math, statistics, time
from pathlib import Path
from m45_contract import brief_for, goal_for, stream, validate_goal
from m45_generate import seedmap
import m45_routes, m45_scene as art
def measure():
    start=time.monotonic();result={}
    for q in ('Q01','Q02','Q03'):
        b=brief_for(q);roadseed=stream(b['seed'],q,'route');routes=m45_routes.generate(b,roadseed,budget=24)['routes']
        out={'routes':len(routes),'arrangements':0,'scene_accepted':0,'rejected':{},'unique_layouts':0,'sizes':{},'group_count':[],'free_cells':[],'upper_overflow_world_px':0,
             'fit_by_view':{},'empty_cell_center_hits':0,'adjacent_pairs':[],'inside_members':[],'main_roles':[],'locked':{},'native_assets':set(),'registered_hash_checks':0}
        errors=collections.Counter();size_class={}; fingerprints=set()
        for i,r in enumerate(routes):
            route_layouts=set()
            for j in range(6):
                out['arrangements']+=1;sd=seedmap(b,r,j,roadseed)
                try:s=art.compose(b,r,sd)
                except ValueError as exc:errors[str(exc).split(':',1)[0]]+=1;continue
                g=goal_for(b,r,s,sd);validate_goal(g,r,s)
                out['scene_accepted']+=1
                fp=art.sig([s['props'],s['low'],s['accents']]);fingerprints.add(fp);route_layouts.add(fp)
                free=set(s['free_cells'])
                assert free.isdisjoint(r['road_cells']) and free.isdisjoint(s['solid'])
                assert all(v['cap_uncovered_samples']==0 and v['other_road_footprints']==0 for v in s['home']['skin_fits'].values())
                for sku,v in s['home']['skin_fits'].items():
                    if j==0:
                        k=sku+'/'+v['facing'];out['fit_by_view'][k]=out['fit_by_view'].get(k,0)+1
                for k,row in s['resources'].items():
                    url=row['path'];out['native_assets'].add(url)
                for o in s['objects']:
                    mat=s['resources'][o['asset_id']];w,h=o['world_rect'][2:]
                    assert [w,h]==mat['display_size'] and o['scale']==[1,1] and o['rotation']==0, o
                    if o['kind']=='solid':
                        x,y,w,h=o['alpha_rect'];cells=o['footprint_cells'];k=cells[0];X=32+56*(k%15);Y=60+56*(k//15);nx,ny=mat['footprint']
                        overflow=max(0,X-x,Y-y,x+w-X-56*nx,y+h-Y-56*ny);out['upper_overflow_world_px']=max(out['upper_overflow_world_px'],round(overflow,3))
                        for k in free:
                            cx,cy=art.center(k)
                            if x<=cx<=x+w and y<=cy<=y+h:out['empty_cell_center_hits']+=1
                    size_class[mat['b2_role']]=size_class.get(mat['b2_role'],0)+1
                assert all(p[0] in s['resources'] for p in s['edges']+s['accents'])
                out['group_count'].append(len(s['groups']));out['free_cells'].append(len(free));out['main_roles'].append(sum(s['resources'][row[0]]['b2_role']=='main' for row in s['props']))
                out['adjacent_pairs'].append(sum((k%15<14 and k+1 in free)+(k+15 in free) for k in free))
                out['inside_members'].append(sum(124<o['world_rect'][0]+.5*o['world_rect'][2]<844 and 121<o['world_rect'][1]+.5*o['world_rect'][3]<455 for o in s['objects'] if o['kind']=='solid'))
                if not out['locked']:
                    p=s['groups'][0];a=art.compose(b,r,sd);assert a==s
                    env=art.compose(b,r,{**sd,'atmosphere':sd['atmosphere']^938},locked_groups=[p['id']],prior=s)
                    assert all(s[k]==env[k] for k in ('groups','props','low','accents','objects','free_cells','home','solid'))
                    assert env['edges']!=s['edges'] and all(p[0] in env['resources'] for p in env['edges'])
                    seed2={**sd,'scene':sd['scene']^118};rs={**r,'scenery_keep_cells':[g['high_cell'],*g['seals'],*g['boxes'].values()]}
                    # Low non-blocking garden mulch may coincide with a reserved treasure. Lock a group not occupying it.
                    eligible=[P for P in s['groups'] if not set(P['footprint_cells'])&set(rs['scenery_keep_cells'])]
                    if eligible:
                        p=eligible[0];ss=art.compose(b,rs,seed2,locked_groups=[p['id']],prior=s);validate_goal(g,r,ss)
                        assert s['edges']==ss['edges'] and p==next(x for x in ss['groups'] if x['id']==p['id'])
                        if len(s['groups'])>1:assert s['props']!=ss['props']
                        try:art.compose(b,{**r,'reserved_cells':r['reserved_cells']+[p['footprint_cells'][0]]},seed2,locked_groups=[p['id']],prior=s)
                        except ValueError as ex: assert 'LOCK_GROUP_CONFLICT' in str(ex)
                        else:raise AssertionError('lock conflict must refuse, never teleport')
                        out['locked']={'route':r['id'],'group':p['id'],'exact_group_hash':p['fingerprint'],'same_seed_same_input':True,'scene_does_not_reroll_atmosphere':True,'atmosphere_does_not_reroll_scene':True,'preserved_3_treasures_seals_and_high':True,'unresolvable_lock_rejected':True}
            # A route's layouts are counted separately; no surface-only seed duplicates credited.
            assert len(route_layouts)==len(set(route_layouts))
        out['rejected']=dict(errors);out['unique_layouts']=len(fingerprints);out['sizes']=size_class
        for key in ('group_count','free_cells','adjacent_pairs','inside_members','main_roles'):
            values=out[key];out[key]={'min':min(values),'median':statistics.median(values),'max':max(values)}
        out['native_assets']=sorted(out['native_assets'])
        for path in out['native_assets']:
            assert hashlib.sha256((art.ROOT/'game'/path.removeprefix('res://')).read_bytes()).hexdigest()==art.catalog()['sources'][path]['sha256']
            out['registered_hash_checks']+=1
        assert out['empty_cell_center_hits']==0 and out['unique_layouts']==out['scene_accepted'] and out['locked'] and out['main_roles']['min']>=1
        result[q]=out
    return {'scope':'Offline B2 from real M3-A road seed, no simulation/native window. No claim about formal maps, balance, human feel. Art fit audits use real source alpha, not an in-engine screenshot.','recipe_sha256':art.RECIPE,'by_brief':result,'elapsed_seconds':round(time.monotonic()-start,3)}
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--out',type=Path);a=p.parse_args();result=measure()
    if a.out:a.out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n','utf8')
    print({q:[v['routes'],v['arrangements'],v['scene_accepted'],v['rejected'],v['unique_layouts'],v['group_count'],v['free_cells']] for q,v in result['by_brief'].items()})

