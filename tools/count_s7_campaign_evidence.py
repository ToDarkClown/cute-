"""Verified workload and scope: independent baseline rows, legality-confirmed candidate matches,
pre-gate probes and accompanying research are never added up as 'levels passed'."""
from pathlib import Path
from collections import Counter, defaultdict
import argparse,json,csv
from audit_s7_campaign_ease import OUT,BASELINE,HARNESS,RECHECK,write_csv,dump
from qualify_s7_campaign_ease import catalog_registry,read
from calibrate_s7_campaign_ease import canonical
from audit_s7_campaign_ease import id_rows, directory, score
def run():
    registry=catalog_registry();rows={}; ledger=[]
    for receipt in sorted(OUT.glob('*/batches/*/verified.json')):
        folder=receipt.parent.parent.parent;v=read(receipt);m=read(receipt.parent/'input.json')
        if m['harness_sha']!=HARNESS:continue
        suite=m.get('suite','s7_campaign_curve_audit')
        supported={'s7_campaign_curve_audit','s7_campaign_curve_boss','s7_campaign_curve_alt','s7_campaign_curve_encounter','s7_campaign_curve_habit'}
        if suite not in supported:continue
        if v['matches']!=len(v['ids'])*len(m['profiles'].split(','))*len(m['policies'].split(',')):continue
        for k in v['ids']:
            sha=m['level_sha'][k]; vv=registry.get((k,sha));leg='no record'if vv is None else'failed'if vv['error']else'passed'
            for party in m['profiles'].split(','):
             for style in m['policies'].split(','):
                f=folder/'raw'/f'{k}-{party}-{style}.json'
                if not f.is_file():continue
                r=read(f); rid=(folder.name,k,party,style,sha)
                if r.get('level_sha')!=sha or r.get('level')!=k or r.get('profile')!=party or str(r.get('style'))!=style or r['phase']not in ('victory','defeat') or r.get('error')or r.get('assist'):continue
                category=('production_baseline'if folder.name==BASELINE else'production_retest'if folder.name==RECHECK else
                    'boss_actual_position_observer'if suite.endswith('_boss') else'hit_source_observer' if suite.endswith('_encounter') else'habitual_loadout' if suite.endswith('_habit') else'alternative_tactics'if suite.endswith('_alt')else
                    'growth_sensitivity'if party in ('D','E')else 'legal_candidate' if leg=='passed'else'noneligible_experiment')
                rows[rid]=dict(group=folder.name,suite=suite,category=category,stage=k,growth=party,strategy=style,stage_sha=sha,phase=r['phase'],goal=r['goal'],formal_catalog=leg,receipt=receipt.relative_to(OUT).as_posix())
    ds=list(rows.values());dst=OUT/'delivery';dst.mkdir(exist_ok=True)
    write_csv(dst/'battle-evidence-manifest.csv',ds);scores=read(dst/'matched-summary.json')
    totals=Counter(d['category']for d in ds);rout=read(dst/'matched-summary.json'); docs={};q=Counter()
    for p in OUT.glob('*/qualification.json'):
        for r in read(p):
            if 'candidate_source' not in r:continue
            q['variants']+=1
            if r['eligible']:q['qualified']+=1
    # Include also the secondary success conditions. Protecting a bonus outpost or
    # neutralizing an actual reinforcement is not equivalent to a full warehouse.
    d=directory();part=[]
    for k,(_,z,raw)in d.items():
        live=id_rows(OUT/RECHECK,k) or id_rows(OUT/BASELINE,k)
        modes=[name for name,flag in [('auto_sluice',z.get('sluice_revision')),('counterraid',z.get('counterraid')),('outpost',z.get('frontline_outpost')),('escort',z['goal']=='escort'),('dual',z['goal']=='dual'),('harvest',z['goal']=='harvest'),('boss',(z.get('mechanics')or{}).get('boss'))]if flag]
        for (pf,sty),r in sorted(live.items()):
            if not modes or pf not in ('A','C'):continue
            a=r.get('outpost')or{};part.append(dict(stage=k,mode='+'.join(modes),profile=pf,style=sty,won=r['phase']=='victory',warehouse=r['hp'],goals=r['goal_hp'],goal_max=r['goal_hp_max'],outpost_bonus_saved=(a['hp']>0 if a else None),outpost_hp=a.get('hp'),outpost_bonus=(a.get('settlement',a.get('reward')) if a else None),raid_branch=r['counterraid_choice'],formal_gate=r['auto_sluice'],order_shipped=r.get('harvest_shipped'),enemy_danger=r['danger_ticks'],guard_deaths=r['guard_deaths'],guard_hp_lost=r['guard_hp_lost'],ease=score(r),source=r['level_sha']))
    write_csv(dst/'special-objective-evidence.csv',part)
    native={'tests':len(registry),'qualified':sum(not a['error']for a in registry.values())}
    result=dict(unique_certified_rows=len(ds),by_scope=dict(totals),qualifications=scores['candidate_test'],native_schema=native,net_coverage=scores['complete_comparison'],official_changed=scores['production_changed'])
    dump(dst/'battle-evidence-counts.json',result)
    text=['# 主线难度复验：可核对的进度','',f"实际关号 G001–G300。当前有同版本前后（或原样未改）证据 **{scores['complete_comparison']}/300**，正式改动 **{len(scores['production_changed'])}** 关。未达到目标的不计验收通过。", '',
    '| 范围 | 完整可比 | 目标 | 原正常中位 | 当前中位 | 达标/已测 | 仍偏易 | 仍偏难 |','|---|---:|---:|---:|---:|---:|---:|---:|']
    for b in scores['phase']:
        band='–'.join(str(v)for v in b['band']); show=lambda v:'待测'if v is None else str(v)
        text.append(f"| {b['section']} | {b['consistent']}/{b['total']} | {band} | {show(b['before_median'])} | {show(b['after_median'])} | {b['after_in_band']}/{b['consistent']} | {b['still_high']} | {b['still_low']} |")
    partial= scores['peak_pairs_after']; gate=scores['first_zero_stop'] or '尚未证实'
    text+=['',f"零养成：按顺序，已测阵容到首个卡点 {gate}。记录零养成能否换阵过，而不是将单阵失败说成无人能过。按相邻结果辨认亮点难关与随后回落：{partial['observed']}/{partial['evaluated']} 个已测候选窗口。",'',
    '正常档有开局余额和已完成关卡的首胜收入，按52%预算走真实购买，无刷钱、无援助；不是用经验伪装真实玩家平均值。零养成有相同进度解锁，没有天赋和伙伴专精。实测为Godot隔离新档两套阵容；能过程度是通关余量，不是玩家满意率。首领本人位置、双筐最弱侧、护送车、前哨额外奖励分别核对。','',
    '## 场次证据（不混算为关卡数）','']
    names={'production_baseline':'原正式版四臂基线','production_retest':'更改后的正式版四臂复验','legal_candidate':'符合原生规则的影子候选','noneligible_experiment':'不可准入的技术试验（不作验收）','boss_actual_position_observer':'首领本人追踪对照','alternative_tactics':'替代打法、主动护哨','hit_source_observer':'实际施法和命中来源对照（不重复算作关卡）','habitual_loadout':'沿用习惯阵容的补充对照','growth_sensitivity':'更高预算 D/E 敏感性'}
    for key,n in names.items():text.append(f'- {n}：{totals[key]} 场')
    text+=['','明细：同目录 `before-after-300.csv` 按关列出两个配置的前后结果、误差和剩余项；`battle-evidence-manifest.csv` 逐场列当前版本、实际阵容、通过关卡结构验证情况以及原始战斗凭证。V1错误夹具、只有静态推演及未完成战斗一律不算。','',
    'Windows发行包和真人手操未包含在这些数字中。']
    (dst/'verification-brief.md').write_text('\n'.join(text)+'\n',encoding='utf8')
    print(json.dumps(result,ensure_ascii=True))
if __name__=='__main__':run()
