"""Independent, current-byte final proof; a shadow victory cannot count as a production pass."""
from pathlib import Path
from collections import Counter
import argparse,csv,hashlib,json
from run_s7_campaign_curve_audit import ROOT,PROJECT,sha,bundle
W=ROOT/'tmp/checks/campaign-curve-20261220'
def rd(p):return json.loads(p.read_text('utf-8-sig'))
def index(world):return {e['id']:e for r in world['regions'] for c in r['chapters'] for e in c['levels']}
def source_rows(labels,levels,guard,config,harness,world):
    found={};bad=[]
    for label in labels:
        d=W/label
        for vf in (d/'batches').glob('*/verified.json'):
            inp=rd(vf.parent/'input.json');cert=rd(vf)
            legacy_suite='s7_campaign_curve_audit' if (vf.parent/'s7_campaign_curve_audit.engine.log').is_file() and (vf.parent/'s7_campaign_curve_audit.json').is_file() else ''
            if Path(inp['project']).resolve()!=PROJECT.resolve() or inp['guard_code'] not in guard or inp['configuration_sha']!=config or inp['harness_sha']!=harness or inp.get('suite',legacy_suite)!='s7_campaign_curve_audit' or inp.get('suite_sha',inp['harness_sha'] if legacy_suite else '')!=harness or inp['world_sha']!=world:continue
            for k in cert['ids']:
                if k not in levels or inp['level_sha'][k]!=levels[k]:continue
                for pr in inp['profiles'].split(','):
                    for st in inp['policies'].split(','):
                        if pr not in ['A','C'] or st not in ['0','1']:continue
                        raw=d/'raw'/f'{k}-{pr}-{st}.json'
                        if not raw.is_file():bad.append([k,pr,st,'missing raw']);continue
                        r=rd(raw);actor=(k,pr,st)
                        if r['level_sha']!=levels[k] or r['phase'] not in ['victory','defeat'] or r['error'] or r['assist'] or r['profile']!=pr or int(r['style'])!=int(st) or r['level']!=k or r['growth']['future_income']!=0 or r['growth']['spent']>r['growth']['budget'] or (pr=='A' and r['growth']['spent']!=0):bad.append([*actor,'invalid receipt']);continue
                        found[actor]={'phase':r['phase'],'hp':r['goal_hp'],'seed':r['seed'],'sha':sha(raw),'batch':str(vf.relative_to(W)),'source_dir':'formal-game'}
    return found,bad
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--final-labels',nargs='*',default=['final-v2']);ap.add_argument('--out',type=Path);ap.add_argument('--require-complete',action='store_true');args=ap.parse_args()
    origin=W/'catalog-before-balancing';base=rd(origin/'manifest.json');eq=rd(W/'render-equivalence.json')
    oldworld=rd(origin/'world.json');newpath=PROJECT/'data/campaign_s7/world.json';newworld=rd(newpath);entries=index(newworld)
    orig={k['id']:k['sha'] for k in base['levels']};assert sorted(orig)==sorted(entries) and list(index(oldworld))==list(entries) and len(orig)==300
    current={k:sha(PROJECT/ent['path'][6:]) for k,ent in entries.items()}
    changed=[k for k in orig if current[k]!=orig[k]];dependency_changes=[]
    for k in changed:
        a,b=rd(origin/'levels'/(k+'.json')),rd(PROJECT/entries[k]['path'][6:])
        for field in ['id','stage','region_id','chapter','chapter_id','goal','unlock_after','legacy_milestone','first_clear_unlocks','economy']:
            if a.get(field)!=b.get(field):dependency_changes.append((k,field))
    for name,sig in base['config_files'].items():
        if sha(PROJECT/'data'/name)!=sig:dependency_changes.append(('game_config',name))
    current_guard=bundle((PROJECT/'scripts/garden_guard').glob('*.gd'));assert current_guard==eq['current_guard_code'] and len(eq['paired_identical_except_compute_ms'])==12
    accepted={current_guard,eq['old_guard_code']}
    configs=bundle([PROJECT/'data'/n for n in base['config_files']])
    harness=sha(PROJECT/'tests/s7_campaign_curve_audit.gd');battles,errs=source_rows(['baseline-v2'],orig,accepted,configs,harness,base['world_sha'])
    finals,bad=source_rows(args.final_labels,current,{current_guard},configs,harness,sha(newpath))
    rows={};missing=[];errs+=bad
    for k in sorted(current):
        records=finals if k in changed else battles
        modes={}
        for pr in ['A','C']:
            for policy in ['0','1']:
                key=(k,pr,policy)
                if key in records:modes[pr+policy]=records[key]
                else:missing.append(key)
        if len({x['seed'] for x in modes.values()})>1:errs.append([k,'different seeds'])
        rows[k]={'changed':k in changed,'source_sha':current[k],'original_sha':orig[k],'evidence':'post-promotion production' if k in changed else 'exact unchanged production stage','runs':modes}
    result={'current_world_sha':sha(newpath),'before_world_sha':base['world_sha'],'legal_units':4,'formal_levels':len(current),'changed':changed,'unchanged':300-len(changed),'all_four':sum(len(v['runs'])==4 for v in rows.values()),'actual_matched':sum(len(v['runs']) for v in rows.values()),'missing':missing,'errors':errs,'progression_or_rules_changed':dependency_changes,'scores_are_not_player_ratings':True,'rows':rows}
    if args.out:args.out.write_text(json.dumps(result,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps({k:v for k,v in result.items() if k not in {'rows','missing'}},ensure_ascii=False))
    return int(bool(errs or dependency_changes or (args.require_complete and missing)))
if __name__=='__main__':raise SystemExit(main())
