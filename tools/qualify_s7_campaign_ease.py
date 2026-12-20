"""Qualify verified after-vs-before campaign ease candidates. Mutation is opt-in; no Godot/real save/package."""
import argparse, json, os, tempfile, statistics as st, time, hashlib
from copy import deepcopy
from pathlib import Path
from audit_s7_campaign_ease import BASELINE,HARNESS,OUT,ROOT,WORLD,dig,score,roles,static_rows,id_rows,annotate,directory,dump
from calibrate_s7_campaign_ease import read,canonical,tag,RECEIPTS,ALLOW,GAME
FORMALSCRIPTS=('s5_combat_v2.gd','s7_campaign_catalog.gd','s7_growth_profiles.gd','s7_counterraid.gd','s7_frontline_outpost.gd','s7_sluice_road_scope.gd')
def catalog_registry():
    if not hasattr(catalog_registry,'cache'):
        seen={}
        for path in sorted(OUT.glob('catalog-*/s7_curve_catalog_audit.json')):
            a=read(path);log=path.with_suffix('.engine.log')
            if a.get('failures') or a.get('checks')!=len(a.get('rows',[])) or not log.is_file():continue
            witness=log.read_text(encoding='utf8',errors='replace')
            if f"FORMAL CATALOG VALIDATE: {a['checks']} tested; {a['invalid']} invalid" not in witness:continue
            for row in a['rows']:
                k=(row['id'],row['sha'])
                assert k not in seen or seen[k]['error']==row['error'],('formal schema version drift',k)
                seen[k]={'error':row['error'],'file':str(path.relative_to(ROOT))}
        catalog_registry.cache=seen
    return catalog_registry.cache
def native_legal(k,sha):
    verdict=catalog_registry().get((k,sha))
    return verdict is not None and verdict['error']==''
def finished_original(levels):
    # Observe exact A/C x 0/1 certificates for each original stage, not just its name.
    # Rechecking after another selected bundle promotes a revision still uses its archived preimage.
    oldhash={z:dig(v[2]) for z,v in levels.items()}
    for pp in sorted(OUT.glob('*/promotion-*.json')):
        for r in read(pp)['detail']:oldhash[r['id']]=r['before_source']
    needed={(p,str(n)) for p in ('A','C') for n in (0,1)}
    return all(native_legal(k,sha) and needed<=certified(OUT/BASELINE,k,sha)[0].keys() for k,sha in oldhash.items())
def certified(base,id,cc):
    if not hasattr(certified,'cache'):certified.cache={}
    if base not in certified.cache:
        table={}
        for file in (base/'batches').glob('*/verified.json'):
            success=read(file);i=read(file.parent/'input.json')
            if i.get('harness_sha')!=HARNESS:continue
            approved=success['ids'];pro=i['profiles'].split(',');pol=i['policies'].split(',')
            if success.get('matches')!=len(approved)*len(pro)*len(pol):continue
            for key in approved:
                ksha=i['level_sha'][key]; pair=table.setdefault((key,ksha),{})
                for p in pro:
                    for t in pol:pair[p,t]=i
        certified.cache[base]=table
    certs=certified.cache[base].get((id,cc),{})
    rows=id_rows(base,id)
    return {(p,s):q for (p,s),q in rows.items() if (p,s)in certs and q['level_sha']==cc and not q['error'] and not q['assist']},certs
def reviewed_render_bridge(before,after):
    # Only the specifically reviewed G152 water renderer revision may cross a source boundary.
    # Do not permit further gameplay changes, or a rerun with a different asset/config version.
    a,b=before.get('guard_code'),after.get('guard_code')
    if a==b:return bool(a)
    pair={'e746035ae9a8712d32c0048a246df1aa35102af1ead73b97553d178bfedfd382',
          '09f58b35fd39afc8105b58e3d505e379c4cabba4052ba20feb6e8d7142817256'}
    if {a,b}!=pair:return False
    if getattr(reviewed_render_bridge,'good',False):return True
    fn=OUT/'render-equivalence.json'
    if not fn.exists():return False
    z=read(fn); names={'G014','G152','G292'}
    if {z['old_guard_code'],z['current_guard_code']}!=pair or set(z['matched_ids'])!=names:return False
    if z['world_sha']!='0ad0e3c01338593b461bed0ddda9f09f5146be05cba937a58daff26e799d1433':return False
    expected={'s5_main_view.gd':{'_process','build_battlefield','preamble','refresh','refresh_sluice_river'},
        's7_sluice.gd':{'paint_auto_water','paint_pool','uses_contiguous_water','uses_inset_art'},
        's7_sluice_inset_art.gd':{'paint_water','preamble','ready'}}
    if {k:set(v)for k,v in z['change_scope'].items()}!=expected:return False
    rows=z['paired_identical_except_compute_ms']
    if len(rows)!=12 or {f for f,*_ in rows}!={f'{j}-{p}-{s}.json'for j in names for p in ('A','C')for s in (0,1)}:return False
    for f,oh,nh in rows:
        x=OUT/BASELINE/'raw'/f;y=OUT/'render-switch-post/raw'/f
        if not x.exists() or not y.exists() or dig(x.read_bytes())!=oh or dig(y.read_bytes())!=nh:return False
        left,right=read(x),read(y);left.pop('compute_ms',None);right.pop('compute_ms',None)
        if left!=right:return False
    reviewed_render_bridge.good=True
    return True

def reviewed_config_drift(label,before,after):
    if before.get('configuration_sha') and before['configuration_sha']==after.get('configuration_sha'):return True
    if not before.get('configuration_sha') or not after.get('configuration_sha'):return False
    root=tag(label)/'project'; names=['content.json','economy_v3.json','s4_rules.json','s5_balance_v2.json','s5_battle_support.json','s5_battle_tuning.json','s5_rules.json','s5_shell_thrower.json','s7_1c_growth.json','s7_chestnut_slinger.json','campaign_s7/progression.json']
    if any((GAME/'data'/k).read_bytes()!=(root/'data'/k).read_bytes() for k in names):return False
    # Only permitted configuration difference is the exact gate registry revision that loads the reviewed shadow geometry.
    a=read(ALLOW);b=read(root/ALLOW.relative_to(GAME));aa=a.pop('official_revisions');bb=b.pop('official_revisions')
    if a!=b or set(aa)!=set(bb):return False
    known={q['id']for q in read(tag(label)/'batch.json')['stages']}
    for f in OUT.glob('*/promotion-*.json'):known.update(read(f)['ids'])
    return all(i in known and abs(aa[i]-bb[i])<=1 for i in aa if aa[i]!=bb[i])
def baseline_beats():
    if not hasattr(baseline_beats,'memo'):
        from observed_s7_campaign_peaks import match
        db=directory();tg=static_rows(db,roles(db))
        allrows=[annotate(t,id_rows(OUT/BASELINE,t['id'])) for t in tg]
        by={r['id']:r for r in allrows}; beats=match(allrows)
        baseline_beats.memo=(by,{r['observed']:r for r in beats.values() if r.get('observed')},{r['recovery']:r for r in beats.values() if r.get('recovery')})
    return baseline_beats.memo
def examine(q,t,plabel,rlabel):
    id=q['id']; br,bc=certified(OUT/BASELINE,id,q['before_sha']);ar,ac=certified(tag(rlabel),id,q['after_sha'])
    needed={(p,str(s))for p in ('A','C')for s in (0,1)}
    if not needed<=br.keys() or not needed<=ar.keys():return dict(id=id,eligible=False,reason='missing certified matched battles')
    for k in needed:
        if not reviewed_render_bridge(bc[k],ac[k]):return dict(id=id,eligible=False,reason='gameplay sources differ, needs independent check')
        if not reviewed_config_drift(plabel,bc[k],ac[k]):return dict(id=id,eligible=False,reason='economy or battle configuration differs rather than just this catalog revision')
        if br[k]['seed']!=ar[k]['seed'] or br[k]['legal_roster']!=ar[k]['legal_roster']:return dict(id=id,eligible=False,reason='different seed or available lineup')
        if bc[k]['harness_sha']!=ac[k]['harness_sha']:return dict(id=id,eligible=False,reason='harness changed')
        if br[k]['growth']['purchases']!=ar[k]['growth']['purchases']:return dict(id=id,eligible=False,reason='unmatched growth allocation')
        # No level can qualify just by having its formal gate/raid/outpost go missing.
        for key in ('auto_sluice','counterraid_present','team_cap','goal','wave_total','level'):
            if br[k][key]!=ar[k][key]:return dict(id=id,eligible=False,reason='changed invariant '+key)
        fd=sum(c['new']-c['old'] for c in q['changes']if c.get('kind')=='opening_food')
        if ar[k]['initial_food']-br[k]['initial_food']!=fd:return dict(id=id,eligible=False,reason='opening food not the reviewed local change')
        if bool(br[k]['outpost'])!=bool(ar[k]['outpost']):return dict(id=id,eligible=False,reason='outpost missing')
    ob=annotate(t,br);oa=annotate(t,ar);target=t['normal_target']
    by,natural,relief=baseline_beats()
    if id in natural:target=by[natural[id]['planned']]['normal_target']
    sb,sa=ob['C_ease'],oa['C_ease'];bwin,awin=ob['C_wins'],oa['C_wins']
    mode=q['mode']; error0=abs(sb-target);error1=abs(sa-target)
    allin=max(5,target-.75)<=sa<=min(9.55,target+.75)
    diff=round(error0-error1,3)
    notes=[]
    from catalog_s7_curve_legality import errors as catalog_errors
    invalid=catalog_errors(read(tag(plabel)/'maps'/f'{id}.json'))
    if invalid:notes+=['formal catalog policy rejects this layout: '+str(invalid)]
    if not native_legal(id,q['after_sha']):notes+=['missing or failed exact native Catalog.validate result']
    if not native_legal(id,q['before_sha']):notes+=['missing or failed original native Catalog.validate result']
    if id in natural and by[natural[id]['recovery']]['C_ease']-sa<.35:notes+=['breaks verified existing peak/recovery']
    if id in relief and sa-by[relief[id]['observed']]['C_ease']<.35:notes+=['turns existing relief into a second peak']
    if int(id[1:])<30 and any(isinstance(c.get('new'),dict)and c['new'].get('elite')for c in q['changes']):notes+=['moves first elite variant earlier than original G030']
    if not awin or awin<bwin:notes+=['normal now loses more']
    if ob.get('C_outpost_saved',0)>oa.get('C_outpost_saved',0):notes+=['normal lost optional outpost bonus more often']
    if ob.get('C_outpost_saved',0)==2 and oa.get('C_outpost_saved',0)==2:
        orig_hp=st.mean(br['C',str(i)]['outpost']['hp']/br['C',str(i)]['outpost']['spec']['hp']for i in (0,1))
        after_hp=st.mean(ar['C',str(i)]['outpost']['hp']/ar['C',str(i)]['outpost']['spec']['hp']for i in (0,1))
        if orig_hp-after_hp>.30:notes+=['optional objective margin degraded excessively']
    if mode=='press' and oa['A_wins']>ob['A_wins']:notes+=['zero-growth easier instead of harder']
    if mode=='relief' and oa['C_wins']==ob['C_wins'] and sa<sb:notes+=['normal easier goal missed']
    if mode=='press' and sa>sb+.05:notes+=['actual press moved the wrong way']
    if diff<.24 and not(bwin<awin and awin>=1):notes+=['no meaningful matched benefit']
    if t['role']in('tutorial','introduction') and (awin<2 or sa<8):notes+=['intro punishment']
    if mode=='press' and awin==2 and min(score(ar['C',str(s)])for s in (0,1))<5.35:notes+=['dangerous for one nominally normal formation']
    if not allin and diff<.67:notes+=['still off target without a substantial partial improvement']
    times=lambda rr:st.mean(x['combat_ticks']for k,x in rr.items()if k[0]=='C')
    if times(ar)>times(br)*1.18+40 and awin==bwin:notes+=['adds excessive battle time']
    # Resource pressure is a design consequence, not an alternative success label.
    summary={p:{'scores_before':ob[p+'_scores'],'scores_after':oa[p+'_scores'],'wins_before':ob[p+'_wins'],'wins_after':oa[p+'_wins']} for p in ('A','C')}
    # Numeric thresholds remain intact and are recorded. Owner-approved supplemental criterion for a materially
    # recoverable, fully advertised escort interaction is independent from the 0.67 score cutoff.
    from validate_s7_camera_ready_escort import paired_response
    formal_numeric=not notes
    escort_witness=(id in ('G128','G242','G269') and paired_response(OUT,id,q['after_sha']) and all(c.get('kind')=='existing_advertised_cart_hunter_ambush'for c in q['changes']))
    qualitative=not formal_numeric and id=='G242' and escort_witness and notes==['still off target without a substantial partial improvement'] and awin==2 and diff>=.24 and not allin
    actual_seconds={p:dict(before=br['C',p]['combat_ticks']/20,after=ar['C',p]['combat_ticks']/20,added_danger=(ar['C',p]['danger_ticks']-br['C',p]['danger_ticks'])/20) for p in ('0','1')}
    return dict(id=id,eligible=formal_numeric or qualitative,numerical_qualification=formal_numeric,distinct_escort_counterplay=bool(escort_witness),combat_seconds=actual_seconds,reason=('quality-only: advertised ambush is avoidable by public play; numeric off-target rule not met'if qualitative else '; '.join(notes)or('in band'if allin else 'substantial partial improvement; must still recheck')),target=target,before=sb,after=sa,improvement=diff,in_band=allin,outcomes=summary,
            render_bridge_used=any(bc[k]['guard_code']!=ac[k]['guard_code']for k in needed),before_source=q['before_sha'],candidate_source=q['after_sha'],pressure_change=q['changes'],source_batch=plabel,record_batch=rlabel)
def atomic(path,data):
    with tempfile.NamedTemporaryFile(mode='wb',dir=path.parent,prefix='.'+path.name+'.curve-',delete=False)as f:
        tmp=Path(f.name);f.write(data);f.flush();os.fsync(f.fileno())
    try:os.replace(tmp,path)
    finally:
        if tmp.exists():tmp.unlink()
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--candidates',required=True);p.add_argument('--battles',required=True);p.add_argument('--apply',action='store_true');p.add_argument('--ids',default='');p.add_argument('--world-sha');a=p.parse_args()
    base=tag(a.candidates);pack=read(base/'batch.json')
    levels=directory();tg={r['id']:r for r in static_rows(levels,roles(levels))};records=[]
    ids=set(a.ids.split(','))if a.ids else None
    for row in pack['stages']:
        id=row['id']
        if ids is not None and id not in ids:continue
        rep=examine(row,tg[id],a.candidates,a.battles);records.append(rep)
    evidence=base/'qualification.json';dump(evidence,records)
    print(json.dumps([(e['id'],e['eligible'],e['reason'],e.get('before'),e.get('after'))for e in records],ensure_ascii=True))
    if not a.apply:return
    assert ids and ids==set(r['id']for r in records) and all(r['eligible']for r in records)
    assert a.world_sha and dig(WORLD.read_bytes())==a.world_sha,'formal world changed'
    # No production writes while any baseline batch is running/incomplete.
    assert finished_original(levels),'finish all 1,200 native source-matched baseline arms before applying a tuning change'
    pair_baseline,paired,paired_recovery=baseline_beats()
    earlier={}
    for pp in OUT.glob('*/promotion-*.json'):
        for prev in read(pp)['detail']:earlier[prev['id']]=prev['after']
    forecast={r['id']:r['C_ease'] for r in pair_baseline.values() if 'C_ease'in r}
    forecast.update(earlier);forecast.update({r['id']:r['after']for r in records})
    for k,r in paired.items():
        if k in ids or r['recovery']in ids:
            assert forecast[r['recovery']]-forecast[k]>=.35,'do not flatten a genuine neighboring peak/recovery while promoting: '+k
    initial={x:x.read_bytes()for x in (WORLD,ALLOW,RECEIPTS)};final={}
    world,allow,receipts=[json.loads(initial[path])for path in (WORLD,ALLOW,RECEIPTS)]
    index={e['id']:e for reg in world['regions']for ch in reg['chapters']for e in ch['levels']}
    for r in records:
        id=r['id'];row=index[id];dest=GAME/row['path'].removeprefix('res://');old=dest.read_bytes(); new=(base/'maps'/f'{id}.json').read_bytes()
        assert dig(old)==r['before_source'] and dig(new)==r['candidate_source']
        before=json.loads(old);after=json.loads(new);v=row['revision'];assert before['content_revision']==v and after['content_revision']==v+1
        assert {k for k in before.keys()|after.keys() if before.get(k)!=after.get(k)}<={'content_revision','waves','threat_budget','initial_food','hp_multiplier'}
        from ready_s7_proved_pressure import scoped
        from ready_s7_g175_pressure import scoped as g175_only
        reviewed_frontload=scoped(a.candidates,id,before,after,r['pressure_change']) or g175_only(a.candidates,id,before,after,r['pressure_change'])
        for w,q in zip(before['waves'],after['waves'],strict=True):
            from collections import Counter
            assert set(e['lane']for e in w['spawns'])==set(e['lane']for e in q['spawns'])
            declared=sum(c.get('kind')=='cohort_member' and c.get('wave')==q['wave'] for c in r['pressure_change'])
            moves=sum((c['wave']==q['wave'])-(c['from_wave']==q['wave']) for c in r['pressure_change'] if c.get('kind')=='cohort_transfer')
            assert (abs(moves)<=2 or reviewed_frontload) and 0<=declared<=2 and len(w['spawns'])+declared+moves==len(q['spawns']) and max(e['at_tick']for e in q['spawns'])<=max(e['at_tick']for e in w['spawns'])
            from validate_s7_camera_ready_escort import same_hunters_or_checked_ambush
            assert same_hunters_or_checked_ambush(OUT,id,dig(new),before,after,q['wave'],w['spawns'],q['spawns'])
        archive=GAME/'data/campaign_s7/history'/'curve-20261220'/f'{id.lower()}-r{v}.json'
        archive.parent.mkdir(parents=True,exist_ok=True)
        assert not archive.exists() and not any(h['revision']==v for h in row['history'])
        ref='res://'+archive.relative_to(GAME).as_posix()
        row['revision']=v+1;row['history'].insert(0,{'revision':v,'path':ref})
        if id in allow['official_revisions']:
            assert allow['official_revisions'][id]==v
            allow['official_revisions'][id]=v+1
        initial[archive]=None;initial[dest]=old;final[archive]=old;final[dest]=new
        receipts['patches'].append(dict(id=id,before=v,after=v+1,role='difficulty',before_sha256=dig(old),after_sha256=dig(new),archive=ref,evidence_scope='formal baseline and matched temporary full-catalog Godot new-profile battle; A/C x two tactics, no assistance or user saves',evidence=evidence.relative_to(ROOT).as_posix(),local_battle_metadata_delta=({'initial_food':[before['initial_food'],after['initial_food']]} if before['initial_food']!=after['initial_food'] else {})))
    for path,doc in ((ALLOW,allow),(RECEIPTS,receipts),(WORLD,world)):final[path]=canonical(doc)
    touched=[]
    try:
        for path,planned in initial.items():assert (not path.exists() if planned is None else path.read_bytes()==planned),str(path)
        for path,b in final.items():
            if initial[path] is None:
                with path.open('xb')as f:f.write(b)
            else:atomic(path,b)
            touched.append(path)
        assert all(path.read_bytes()==b for path,b in final.items())
    except BaseException:
        for path in reversed(touched):
            if path.read_bytes()==final[path]:
                if initial[path] is None:path.unlink()
                else:atomic(path,initial[path])
        raise
    dump(base/f'promotion-{time.time_ns()}.json',dict(ids=sorted(ids),world_before=a.world_sha,world_after=dig(WORLD.read_bytes()),detail=records))
if __name__=='__main__':main()
