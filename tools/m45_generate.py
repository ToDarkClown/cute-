"""Offline M4/M5 producer. Never edits game/data or opens Godot.

Examples:
    python -X utf8 tools/m45_generate.py Q01
    python -X utf8 tools/m45_generate.py all --freeze
    python -X utf8 tools/m45_generate.py all --verify-frozen
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import itertools
import json
import math
import os
from pathlib import Path
import tempfile

from m45_contract import (ROOT,FROZEN,REFERENCE,SCHEMA,BRIEFS,REGIONS,brief_for,canonical,digest,stream,cell,
                          goal_for,validate_goal,pick_boxes,pick_seals,seal,verify,box_cells,install_footprints,special_module,SPECIAL_MODULES,reference_id,HISTORICAL_BRIEFS,frozen_index,BATCH3_REGISTRY)

def versions(qid):
    paths=[ROOT/'tools'/name for name in ('m45_generate.py','m45_contract.py','m45_routes.py','m45_route_geometry.py','m45_m3a_routes.cjs','m45_scene.py','m45_scene_home.py','m45_scene_catalog.json','bake_m45_scene_catalog.py','m45_capacity.py','bake_m32_b2.cjs')]
    paths+=list((ROOT/'tools').glob('m45*scene*.cjs'))+list((ROOT/'tools').glob('m45*capacity*.py'))
    if qid in SPECIAL_MODULES:paths.append(ROOT/'tools'/(SPECIAL_MODULES[qid]+'.py'))
    paths += [ROOT/'design/garden-guard/M3A-随机道路生成室.html',ROOT/'design/garden-guard/M3B2-六区景群对照.html',REFERENCE/f'{reference_id(qid)}.json']
    if qid not in HISTORICAL_BRIEFS:
        paths.extend([BATCH3_REGISTRY,ROOT/"game/tests/m45_effective_rules.json",ROOT/"tools/m45_special_roads.py",ROOT/'design/garden-guard/m45-gemini/production_roads_input.json',ROOT/'design/garden-guard/m45-gemini/production_scene_clusters_input.json'])
        for pattern in ['m45_production*.py','m45_effective*.py','m45_road_similarity*.py','m45_batch3*.py','m45*scene*.py']:
            paths.extend((ROOT/'tools').glob(pattern))
    hashes={p.relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(set(paths)) if p.is_file()}
    return {'contract':SCHEMA,'component_hashes':hashes,'build':digest(hashes)}
def base_for(qid,legacy_rules=False):
    p=REFERENCE/f'{reference_id(qid)}.json'
    if not p.is_file():raise ValueError(f'缺少真实模型底本 {p.relative_to(ROOT)}，不会用模拟数字顶替')
    raw=json.loads(p.read_text(encoding='utf-8-sig'))
    if legacy_rules:return raw
    from m45_effective import effective_base
    return effective_base(raw,brief_for(qid))
def seedmap(b,r,j,roadseed):
    args=[b['id'],r['fingerprint'],j]
    return {'route':roadseed,'scene_slot':j,**{name:stream(b['seed'],*args,name) for name in ('scene','atmosphere','treasure','seal')}}
def rejection(raw,stage,route=None,slot=None):
    if isinstance(raw,dict):d=dict(raw)
    else:d={'reason':str(raw)}
    d.setdefault('stage',stage);d.setdefault('code',str(d.get('reason','REJECT')).split(':',1)[0][:64]);d.setdefault('reason',str(d.get('message',d['code'])))
    if route is not None:d.setdefault('route_id',route.get('id'));d.setdefault('family',route.get('family'));d.setdefault('fingerprint',route.get('fingerprint'))
    if route is not None and d['code']=='OUTPOST_SIDE' and route.get('outpost'):
        post=route['outpost'];d.update(cell=post['cell'],lane=post['lane'],guard_feet=post['guard_feet'])
    if route is not None and d['code'].startswith('B2_WAREHOUSE'):d.setdefault('cell',route['terminal_cell'])
    if slot is not None:d.setdefault('slot',slot)
    return d
def require_frontline_seat(goal,route,scene):
    """Current production gate: an early outpost strategy needs a real, free feet position."""
    if goal.get('kind')!='outpost':return
    from m45_contract import site_info,box_cells
    free,_=site_info(route,scene)
    valid=free-box_cells(goal)-set(goal['seals'])
    if not set(goal['outpost'].get('guard_feet',[])) & valid:
        raise ValueError('OUTPOST_SIDE: 前哨两侧均没有能立即部署的免费脚格；不能以守仓假称保护前哨')
    post=goal['outpost']
    if str(route.get('id','')).startswith('Q25-'):
        y=post['cell']//15
        if {k//15-y for k in set(post.get('guard_feet',[])) & valid}!={-1,1}:
            raise ValueError('OUTPOST_TWO_FLANKS: 中段前哨两侧必须各保留可点的免费脚格')
    if post.get('policy')=='route-middle-v1' and not set(post['approach_feet']) & valid:
        raise ValueError('OUTPOST_APPROACH: no free clickable early intercept tile distinct from scout support')
def distance(a,b):
    from m45_capacity import tactical_distance
    v=float(tactical_distance(a['report'],b['report']))
    if not math.isfinite(v) or v<0:raise ValueError('战术差异报告异常')
    return min(1.,v)
def prior_catalogue(qid,extra=None):
    from m45_road_similarity import GlobalRoadCatalogue
    cat=GlobalRoadCatalogue()
    idx=frozen_index(FROZEN)
    for id_,name in sorted(idx['files'].items()):
        if id_.split('-')[0]>=qid:continue
        c=json.loads((FROZEN/name).read_bytes());verify(c)
        cat.add(id_,c['route'],c['report'])
    for c in (extra or []):
        if c['id'] in idx['files'] or c['qid']>=qid:continue
        cat.add(c['id'],c['route'],c['report'])
    return cat

def winners(valid,catalogue=None):
    if not valid:return [],[],[]
    # Two landscapes per geometry: the highest score and the most tactically different
    # alternative. Search triples, not the top three scores from the same route.
    by={}
    for c in valid:by.setdefault(c['route']['fingerprint'],[]).append(c)
    pool=[]
    for rr in by.values():
        rr.sort(key=lambda c:(-c['report']['score'],c['candidate_id']))
        pool.append(rr[0])
        if len(rr)>1:pool.append(max(rr[1:],key=lambda c:(distance(rr[0],c),float(c['report']['score']),c['candidate_id'])))
    reject=[];pen={};geo={}
    if catalogue is not None:
        from m45_road_similarity import audit_pair
        ok=[]
        for c in pool:
            receipt=catalogue.assess(c['route'],c['report'])
            if receipt['reject']:
                reject.append(dict(stage='global',candidate=c['candidate_id'],reason='全库同构或攻防高度近似',**receipt));continue
            pen[c['candidate_id']]=receipt['penalty']
            ok.append(c)
        pool=ok
        if not pool:return [],[],reject+[{'stage':'ranking','code':'NO_GLOBAL_UNIQUE','reason':'与此前地图过于相似'}]
    def compatible(a,b):
        if catalogue is None:return True
        k=tuple(sorted((a['candidate_id'],b['candidate_id'])))
        if k not in geo:geo[k]=audit_pair(a['route'],b['route'],a['report'],b['report'])
        return not geo[k]['reject']
    def bias(c):
        return 0. if catalogue is None else c['route'].get('lineage',{}).get('affinity',0)*8-pen[c['candidate_id']]
    pool.sort(key=lambda c:(-c['report']['score'],c['candidate_id']))
    memo={}
    def dist(a,b):
        k=tuple(sorted((a['candidate_id'],b['candidate_id'])))
        if k not in memo:memo[k]=distance(a,b)
        return memo[k]
    # Scores are measured on 0..100; the local tactical vector distance is in [0,1].
    # Hard floor excludes appearance-only alternatives and clone geometry. No retries
    # with a silently weakened floor. Detailed pair distances are saved for inspection.
    threshold=.055
    best=None;winner=None;bestd=[]
    for a,b,c in itertools.combinations(pool,3):
        if len({x['route']['fingerprint'] for x in (a,b,c)})<3:continue
        # This brief promises more than the earlier multi-lane samples: one real
        # four-entrance variation must survive the same natural-wave gates.
        if a['qid']=='Q21' and not any(len(x['route']['mouths'])==4 for x in (a,b,c)):continue
        ds=[dist(a,b),dist(a,c),dist(b,c)]
        if min(ds)<threshold or not all(compatible(x,y) for x,y in ((a,b),(a,c),(b,c))):continue
        score=(sum(float(x['report']['score'])+bias(x) for x in (a,b,c))/3+31*min(ds)+6*sum(ds)/3+
               1.2*(len({x['route']['family'] for x in (a,b,c)})-1))
        ids=tuple(sorted([x['candidate_id'] for x in (a,b,c)]))
        title_shape=(a['qid'] in {'Q09','Q12','Q15','Q19','Q23','Q27','Q28'})
        identity=max(x['route'].get('lineage',{}).get('affinity',0) for x in (a,b,c)) if title_shape else 0.
        priority=(identity,score,tuple(reversed(ids)))
        if best is None or priority>best:best=priority;winner=[a,b,c];bestd=ds
    if winner:
        winner.sort(key=lambda c:(-c['route'].get('lineage',{}).get('affinity',0) if c['qid'] in {'Q09','Q12','Q15','Q19','Q23','Q27','Q28'} else 0.,-float(c['report']['score'])-bias(c),c['candidate_id']))
        pairs=[{'a':a['candidate_id'],'b':b['candidate_id'],'distance':round(dist(a,b),6)} for a,b in itertools.combinations(winner,2)]
        return winner,pairs,reject
    short=[pool[0]]
    for c in pool[1:]:
        if all(c['route']['fingerprint']!=a['route']['fingerprint'] and dist(c,a)>=threshold and compatible(c,a) for a in short):short.append(c)
        if len(short)==2:break
    return short,[],reject+[{'stage':'ranking','code':'TACTICAL_DIVERSITY_SHORTAGE','reason':'硬筛后不足三张不同道路且有可测战术差别的候选；不以换树或放低门槛填数','minimum_pair_distance':threshold}]
def generate_set(qid,seed=None,region=None,*,pool_sink=None,catalogue=None,legacy_rules=False):
    import m45_routes, m45_scene, m45_capacity
    brief=brief_for(qid,seed,region)
    if legacy_rules:
        if qid not in HISTORICAL_BRIEFS:raise ValueError("No earlier producer profile for this Q")
        brief.pop('runtime_rules',None)
    base=base_for(qid,legacy_rules);ver=versions(qid);roadseed=stream(brief['seed'],qid,'route')
    mod=special_module(qid);budget=int(brief['route_budget']);scene_budget=int(brief['scene_budget'])
    rr=(mod.generate if mod else m45_routes.generate)(brief,roadseed,budget=budget)
    rejects=[rejection(x,'route') for x in rr['rejections']]
    valid=[];seen=set();attempts=0;by_route=[];primary={};scored=[]
    for r in rr['routes'][:budget]:
        if mod:
            sp=r.get('special',{})
            if sp.get('kind')!=brief['goal_kind']:raise ValueError('SPECIAL: missing route mechanic')
            r['reserved_cells']=sorted(set(r.get('reserved_cells',[]))|set(sp.get('reserved_cells',[])))
        fp=r['fingerprint']
        if fp in seen:rejects.append(rejection('DUPLICATE: canonical route already seen','route',r));continue
        seen.add(fp)
        if not brief['mouth_range'][0]<=len(r['mouths'])<=brief['mouth_range'][1]:
            rejects.append(rejection('MOUTH_COUNT: route does not match the requested physical entry count','route',r));continue
        rid=r.get('id',fp);got=0;scores=[]
        try:wave=(getattr(mod,"compile_waves",m45_capacity.compile_waves) if mod else m45_capacity.compile_waves)(brief,r,base)
        except ValueError as exc:
            rejects.append(rejection(exc,'wave',r));primary['wave']=primary.get('wave',0)+1
            by_route.append({'route_id':rid,'fingerprint':fp,'family':r['family'],'attempted_scenes':0,'legal':0});continue
        if not wave.get('waves') or any(len(w.get('spawns',[]))<15 for w in wave['waves']):
            rejects.append(rejection('WAVE_FLOOR: each frozen wave must contain ≥15 direct arrivals','wave',r));primary['wave']=primary.get('wave',0)+1
            by_route.append({'route_id':rid,'fingerprint':fp,'family':r['family'],'attempted_scenes':0,'legal':0});continue
        for j in range(scene_budget):
            attempts+=1;seeds=seedmap(brief,r,j,roadseed)
            try:scene=m45_scene.compose(brief,r,seeds)
            except ValueError as exc:
                rejects.append(rejection(exc,'scene',r,j));primary['scene']=primary.get('scene',0)+1;continue
            try:goal=goal_for(brief,r,scene,seeds);validate_goal(goal,r,scene);require_frontline_seat(goal,r,scene)
            except ValueError as exc:
                rejects.append(rejection(exc,'goal',r,j));primary['goal']=primary.get('goal',0)+1;continue
            try:report=m45_capacity.evaluate(brief,r,scene,wave,base,goal)
            except ValueError as exc:
                rejects.append(rejection(exc,'tactics',r,j));primary['tactics']=primary.get('tactics',0)+1;continue
            if mod and not report['rejects']:
                try:
                    verdict=mod.validate(brief,r,scene,goal,wave,base)
                    if verdict is not None:report['special']=verdict
                except ValueError as exc:rejects.append(rejection(exc,'special',r,j));primary['special']=primary.get('special',0)+1;continue
            if report['rejects']:
                rejects.extend(rejection(x,'tactics',r,j) for x in report['rejects']);primary['tactics']=primary.get('tactics',0)+1;continue
            score=float(report['score'])
            if not math.isfinite(score) or not 0<=score<=100:raise ValueError('评分超出约定范围')
            if not report.get('tactical_signature'):raise ValueError('战术签名缺失，无法判断多个优选是否真正不同')
            candidate=seal({'schema':SCHEMA,'qid':qid,'id':qid,'brief':brief,'route':r,'scene':scene,'goal':goal,'wave':wave,'report':report,'seeds':seeds,'versions':ver,'parents':[]})
            valid.append(candidate);got+=1;scores.append(score)
            scored.append({'candidate_id':candidate['candidate_id'],'route_id':rid,'slot':j,'family':r['family'],'score':score})
        by_route.append({'route_id':rid,'fingerprint':fp,'family':r['family'],'attempted_scenes':scene_budget,'legal':got,'best_score':max(scores) if scores else None})
    if pool_sink is not None:
        pool_sink(valid,brief)
    if qid not in HISTORICAL_BRIEFS and catalogue is None:catalogue=prior_catalogue(qid)
    top,pairs,div_rej=winners(valid,catalogue);rejects.extend(div_rej)
    for idx,c in enumerate(top):c['id']=f'{qid}-{chr(65+idx)}'
    return {'schema':SCHEMA,'brief':brief,'top':top,'recommended':top[0]['id'] if top else None,'rejections':rejects,
            'statistics':{'requested_routes':budget,'route_attempts':rr.get('attempts'),'distinct_routes':len(seen),'requested_scenes_per_route':scene_budget,'scene_attempts':attempts,'valid':len(valid),'rejected_scene_attempts':attempts-len(valid),'rejections_by_primary_stage':primary,'routes':by_route,'scored':scored,'pairwise_top_distances':pairs,'shortage':max(0,3-len(top))},'versions':ver}
def revise(candidate,layer,iteration,locked_groups=None):
    import m45_scene, m45_capacity
    verify(candidate)
    if layer not in ('scene','treasure','seal','atmosphere'):raise ValueError('未知局部重抽层')
    if type(iteration) is not int or not 0<=iteration<=2**31-1:raise ValueError('无效重抽轮次')
    c=copy.deepcopy(candidate);b=c['brief'];r=c['route'];s=c['scene'];g=c['goal'];seeds=c['seeds']
    locks=list(locked_groups or [])
    if layer=='scene' and locks and {str(x) for x in locks}=={str(g['id']) for g in s['groups']}:
        raise ValueError('LOCK_GROUP_FULL: 所有景群都锁定了；没有可换的景群，原图保留')
    oldseed=seeds[layer];seeds[layer]=stream(b['seed'],b['id'],r['fingerprint'],seeds['scene_slot'],layer,'edit',oldseed,iteration)
    if layer in ('scene','atmosphere'):
        augmented=copy.deepcopy(r)
        augmented['scenery_keep_cells']=sorted({g['high_cell'],*box_cells(g),*g['seals']})
        proposal=m45_scene.compose(b,augmented,seeds,locked_groups=locks,prior=s)
        if layer=='atmosphere':
            # A pure atmosphere operation may never move foreground, footprints or loot.
            allowed={'atmosphere','ambient','resources','edges','dynamic','weather','ambient_points','atmosphere_seed','environment','environment_seed'}
            for k in allowed & proposal.keys():s[k]=proposal[k]
        else:
            # Scene changes cannot silently change the atmosphere stream/attachment program.
            # Geometric decals bound to selected groups can move when the groups change.
            if candidate['scene'].get('edges')!=proposal.get('edges') or candidate['scene'].get('atmosphere')!=proposal.get('atmosphere'):
                raise ValueError('LAYER_DRIFT: 重抽景群将移动未选的氛围层，保留原图')
            c['scene']=proposal;s=proposal
        if locks:
            before={str(x['id']):x for x in candidate['scene']['groups']};after={str(x['id']):x for x in s['groups']}
            for key in map(str,locks):
                if key not in before or key not in after or digest(before[key])!=digest(after[key]):
                    raise ValueError('LOCK_CONFLICT: 锁定景群被移动或 ID 不存在：'+key)
                def rows(sc):
                    props=[p for p in sc['props'] if str(p[4])==key]
                    cells={p[1] for p in props}
                    return [props,[p for p in sc['low'] if str(p[4])==key],
                            [p for p in sc['accents'] if p[5] in cells],
                            [o for o in sc['objects'] if str(o['group'])==key]]
                if rows(candidate['scene'])!=rows(s):
                    raise ValueError('LOCK_TRANSFORM: 锁定景群的实体、脚点、资源或变换发生漂移：'+key)
    elif layer=='treasure':
        g['boxes']=pick_boxes(r,s,seeds[layer],[g['high_cell'],*g['seals']])
        install_footprints(g,r,s,seeds[layer])
    else:g['seals']=pick_seals(b,r,s,seeds[layer],[g['high_cell'],*box_cells(g)])
    validate_goal(g,r,s);require_frontline_seat(g,r,s)
    if c['versions']!=versions(c['qid']):raise ValueError('版本或真实底本已更新；先在当前版本生成，不悄悄重解释旧候选')
    if (layer=='treasure' and g['boxes']==candidate['goal']['boxes']) or (layer=='seal' and g['seals']==candidate['goal']['seals']) or (layer=='scene' and all(s.get(k)==candidate['scene'].get(k) for k in ('props','low','accents','objects'))) or (layer=='atmosphere' and all(s.get(k)==candidate['scene'].get(k) for k in ('edges','weather','ambient_points','dynamic'))):
        raise ValueError('NO_CHANGE: 本次有限重抽没有产生可见变更，请选择另一轮次；原图保留')
    c['report']=m45_capacity.evaluate(b,r,s,c['wave'],base_for(c['qid']),g)
    mod=special_module(c['qid'])
    if mod and not c['report']['rejects']:
        verdict=mod.validate(b,r,s,g,c['wave'],base_for(c['qid']))
        if verdict is not None:c['report']['special']=verdict
    if c['report']['rejects']:raise ValueError('REJECT_EDIT: '+json.dumps(c['report']['rejects'][:3],ensure_ascii=False))
    c['parents']=[*c.get('parents',[]),{'id':candidate['candidate_id'],'action':layer,'iteration':iteration,'locked_groups':locks,'previous_layer_seed':oldseed}]
    return seal(c)
def atomic(path,obj):
    path.parent.mkdir(parents=True,exist_ok=True)
    data=(json.dumps(obj,ensure_ascii=False,sort_keys=True,indent=1,allow_nan=False)+'\n').encode('utf-8')
    if path.is_file() and path.read_bytes()==data:return
    fd,name=tempfile.mkstemp(prefix='.m45-',suffix='.tmp',dir=path.parent)
    try:
        with os.fdopen(fd,'wb') as f:f.write(data)
        os.replace(name,path)
    finally:
        if os.path.exists(name):os.unlink(name)
def freeze_result(result):
    b=result['brief'];qid=b['id']
    if not b['region']==BRIEFS[qid]['region'] or b['seed']!=BRIEFS[qid]['seed'] or b['exploratory']:raise ValueError('探索区域或非定版种子禁止覆盖推荐冻结')
    if len(result['top'])!=3 or result['statistics']['distinct_routes']!=b['route_budget']:raise ValueError('24条不同道路与三优未全部满足；不冻结')
    if qid in HISTORICAL_BRIEFS:
        raise ValueError('旧24张已归档；不可重新冻结覆盖原稿。可生成隔离候选进行新旧对照。')
    index_path=FROZEN/'index-v3.json'
    index=json.loads(index_path.read_text(encoding='utf-8')) if index_path.exists() else {'version':SCHEMA,'briefs':{},'files':{}}
    if index.get('version')!=SCHEMA:raise ValueError('未知冻结索引，不覆盖')
    if result['versions']!=versions(qid):raise ValueError('生产期间组件版本变动；保留诊断，但不以旧输入冻结')
    for c in result['top']:
        verify(c);require_frontline_seat(c['goal'],c['route'],c['scene']);name=c['id']+'.json'
        if '/' in name or c['id'] not in {qid+'-'+j for j in 'ABC'}:raise ValueError('invalid candidate name')
        dest=FROZEN/name
        if dest.exists():
            prior=json.loads(dest.read_text(encoding='utf-8'));verify(prior)
            if prior.get('id')!=c['id'] or prior.get('qid')!=qid:raise ValueError('已有冻结数据标识不同')
        atomic(dest,c)
        reloaded=json.loads(dest.read_bytes());verify(reloaded)
        if canonical(reloaded)!=canonical(c):raise ValueError('CONTRACT_JSON_ROUNDTRIP: '+name)
        index['files'][c['id']]=name
    index['briefs'][qid]={'recommended':result['recommended'],'top':[c['id'] for c in result['top']],'source':b['source'],'region':b['region'],'seed':b['seed']}
    atomic(index_path,index)
def main(argv=None):
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('qid',choices=['all',*BRIEFS]);ap.add_argument('--seed',type=int);ap.add_argument('--region',choices=REGIONS)
    mode=ap.add_mutually_exclusive_group();mode.add_argument('--freeze',action='store_true');mode.add_argument('--verify-frozen',action='store_true')
    a=ap.parse_args(argv)
    for qid in BRIEFS if a.qid=='all' else [a.qid]:
        res=generate_set(qid,a.seed,a.region);b=res['brief'];d=ROOT/'tmp/checks/m45-production'/qid/f"{b['region']}-{b['seed']}"
        atomic(d/'selection.json',{k:v for k,v in res.items() if k!='top'})
        for c in res['top']:atomic(d/(c['id']+'.json'),c)
        if a.freeze:freeze_result(res)
        if a.verify_frozen:
            idx=frozen_index(FROZEN);expected=idx['briefs'][qid]['top']
            if expected!=[c['id'] for c in res['top']]:raise ValueError('优选排列复现失败')
            for c in res['top']:
                old=json.loads((FROZEN/idx['files'][c['id']]).read_text(encoding='utf-8'))
                if canonical(c)!=canonical(old):raise ValueError('冻结数据逐字段复现失败：'+c['id'])
        print(qid,json.dumps({k:res['statistics'][k] for k in ['distinct_routes','scene_attempts','valid','shortage']},ensure_ascii=False),[c['candidate_id'] for c in res['top']],str(d),flush=True)
    return 0
if __name__=='__main__':raise SystemExit(main())
