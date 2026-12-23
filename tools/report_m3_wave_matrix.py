"""Turn a real guarded M3 matrix output into small reviewable files. No engine or save I/O."""
import argparse
import csv
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CHECKS = (ROOT / 'tmp' / 'checks').resolve()


def audit(arms, revised=False):
    checked, errors, changes = [], [], []
    index = {a['label']:a for a in arms}
    def key(s,b='N',mix='base',free=True):
        return f"{s}-{'free' if free else 'cap'}-{b}-{mix}-0-standard-priority"
    def q(a):return [w['spawns'] for w in a['schedule']]
    def check(label, condition):
        checked.append(label)
        if not condition:errors.append(label)
    def get(s,b='N',mix='base',free=True):
        existing=index.get(key(s,b,mix,free))
        if existing:return q(existing)
        return q(next(a for a in arms if a['sample']==s and a['band']==b and a['mix']==mix and a['free']==free and a['pattern']=='standard'))
    def stripped(row,*strip):return {k:v for k,v in row.items() if k not in strip}
    control=get('M2','L',free=False)
    for b in ['L','N']:
        check(f'S0 {b} troop-limit on/off does not change any queue bit',get('S0',b,free=True)==get('S0',b,free=False))
    check('S0 L keeps original M2 C2 full row equality',get('S0','L')==control)
    check('S2 L preserves R2 original rows, including lane/timestamp/elite',get('S2','L')==control)
    for s in ['S3','S3i']:
        for wi,(baseline,central) in enumerate(zip(control,get(s,'L')),1):
            check(f'{s} W{wi} original actors/ticks/attributes preserved except lane',
                [stripped(row,'lane') for row in central]==[stripped(row,'lane') for row in baseline])
            for j,(old,new) in enumerate(zip(baseline,central)):
                if old['lane']!=new['lane']:changes.append([s,wi,j+1,new['at_tick'],new['enemy'],old['lane'],new['lane']])
    central_quota=[[6,0,4,0],[5,6,0,4],[0,5,5,4],[5,0,0,5],[6,4,5,5],[6,6,6,6]]
    if revised:central_quota[0]=[10,0,0,0]
    for w,quota in zip(index[key('S3')]['schedule'],central_quota):
        check(f'S3 N W{w["wave"]} four-way quota',w['lanes']==quota)
    for a in arms:
        s,b,mix=a['sample'],a['band'],a['mix']
        if s=='M2':continue
        if a['pattern']=='standard':
            check(a['label']+' schedule independent of legal choices/roster',q(a)==get(s,b,mix))
        if s=='S3i':
            check(a['label']+' internal geometry uses identical queue',q(a)==get('S3',b,mix))
        if mix=='base' and b!='L' and a['pattern']=='standard':
            for i,(low,raised) in enumerate(zip(get(s,'L'),q(a)),1):
                gap={5:50,6:44}.get(i,0) if revised and b=='N' and s in ('S3','S3i') else 0
                check(f'{a["label"]} W{i} unchanged horizon except approved central second-formation phase offset',low[-1]['at_tick']+gap==raised[-1]['at_tick'])
                # S1 L contains 3 added low-threat W3 rows too.
                check(f'{a["label"]} W{i} only ordinary extras',all(r['enemy'] in ('slime','armadillo') for r in raised if r.get('m3_added')))
        if mix!='base':
            extra=Counter()
            for wi,(n,sub) in enumerate(zip(get(s),q(a)),1):
                check(f'{a["label"]} W{wi} same timeline and lanes',[(x['at_tick'],x['lane']) for x in n]==[(x['at_tick'],x['lane']) for x in sub])
                for o,v in zip(n,sub):
                    if o!=v:
                        check(f'{a["label"]} W{wi} safe ordinary replacement at {v["at_tick"]}',
                            o['enemy'] in ('slime','armadillo','shell_slime') and not o.get('elite') and o['enemy']==v.get('m3_replaced'))
                        extra[v['enemy']]+=1
            for actor,mode in [('shell_thrower','shell'),('chestnut_slinger','chestnut')]:
                if mix in [mode,'mixed']:check(a['label']+' additional authored opportunity '+actor,extra[actor]>=1)
    return {'checks':len(checked),'errors':errors}, changes


def export(source, central=None):
    source = Path(source).resolve()
    if source.name != 'm3_battle_matrix.json' or not source.is_relative_to(CHECKS):
        raise ValueError('Choose a fresh tmp/checks/.../m3_battle_matrix.json')
    data = json.loads(source.read_text(encoding='utf-8-sig'))
    if not data.get('complete'):
        raise ValueError('Matrix not complete; use its original JSON to inspect the last completed arm.')
    if central:
        supplemental=Path(central).resolve()
        if supplemental.name!='m3_battle_matrix.json' or not supplemental.is_relative_to(CHECKS) or supplemental.parent==source.parent:raise ValueError('Separate guarded central report required')
        other=json.loads(supplemental.read_text(encoding='utf-8-sig'))
        if not other.get('complete'):raise ValueError('Central retest incomplete')
        # Discard ALL superseded central N live outcomes (not just the failures); untouched controls remain valid.
        data['arms']=[a for a in data['arms'] if a['sample'] not in ('S3','S3i') or a['band']!='N']+other['arms']
        data['comparisons'].update(other.get('comparisons',{}));data['failures']+=other.get('failures',[])
        source=supplemental
    rows, queues = [], []
    for arm in data['arms']:
        for c in arm.get('schedule', []):
            for spawn in c['spawns']:
                queues.append([arm['label'], c['wave'], spawn['at_tick'], spawn['lane'], spawn['enemy'],
                               spawn.get('elite',False), spawn.get('throw_damage',''), spawn.get('throw_armor',''),
                               spawn.get('m3_added',False), spawn.get('m3_replaced','')])
        for j,w in enumerate(arm.get('waves', [])):
            c = arm['schedule'][j]
            pressure = Counter((actor, phase) for tick, actor, phase, sid, gid in w['ranged'])
            rows.append([arm['label'],j+1,c['queue'],','.join(map(str,c['lanes'])),c['last_spawn'],w['peak_enemies'],
                         w['ticks'],w['first_contact'],w['first_leak'],w['idle_tail'],w['initial_hp'],w['final_hp'],
                         json.dumps(w['leaks_by_lane'],ensure_ascii=False),len(w['retreats']),w['initial_grain'],w['harvest_gain'],
                         w['recruit_spend'],w['evolve_spend'],w['final_grain'],w['peak_alive'],w['attack_count'],
                         *[pressure[a,k] for a in ['shell_thrower','chestnut_slinger'] for k in ['warn','flight','cancel','cast']],
                         ','.join(str(x) for x in w['warning_to_release_ticks']),
                         ','.join(str(x[1]) for x in w['same_guard_successive_hits']),w['phase']])
    def table(path,header,content):
        with path.open('w',encoding='utf-8-sig',newline='') as dst:
            writer=csv.writer(dst);writer.writerow(header);writer.writerows(content)
    checks, changes = audit(data['arms'],revised=bool(central))
    source.with_name('queue-audit.json').write_text(json.dumps(checks,indent=2,ensure_ascii=False),encoding='utf-8')
    table(source.with_name('S3-reassigned-lanes.csv'),['scene','wave','original_seq','at_tick','enemy','C2_lane','central_lane'],changes)
    table(source.with_name('waves.csv'),['arm','wave','initial_enemies','lane_counts','last_spawn_tick','active_peak',
        'model_ticks','first_combat','first_leak','idle_tail_ticks','hp_in','hp_out','leaks_by_lane','down',
        'grain_in','harvest','recruit_cost','evolution_cost','grain_out','max_live_guardians','native_attack_count',
        'shell_aim','shell_launch','shell_cancel','shell_impact','ember_aim','ember_launch','ember_cancel','ember_impact',
        'warning_to_launch_ticks','repeat_hit_intervals_same_guard_ticks','phase'],rows)
    table(source.with_name('queues.csv'),['arm','wave','tick','lane','enemy','elite','shell_damage','shell_armor',
        'new_ordinary','replaced_ordinary'],queues)
    lines=['# M3 怪潮与实战矩阵（实测导出）','',
           '独立重建标准 C 养成；每局只用实际开局粮与正常收获，分开记录失败和未打到的波。不是人类试玩或正式平衡结论。',
           '出怪队列不随场上人数变动。表中怪量不含分裂/召唤；实际峰值取活动敌人数组。警告、投出、打断/落空和命中读取真实战斗事件。','',
           '自然优先策略只从实际展示的卡中选；first-offered 取首张合法卡；mass-recruit 不培养，优先将粮招募支援或拦截单位，不限制招募数。','',
           '| 情形 | 实打波 | 结果 | 仓血 | 最多守卫实例 | 敌峰值 | 首次 II 所在波 | 实收模拟金币 |',
           '|---|---:|---|---:|---:|---:|---:|---:|']
    for a in data['arms']:
        ws=a.get('waves',[])
        lines.append('| {} | {}/{} | {} | {} | {} | {} | {} | {} |'.format(a['label'],len(ws),len(a.get('schedule',[])),a.get('phase','未启动'),a.get('end_hp','—'),a.get('max_guardians',0),max((w['peak_enemies'] for w in ws),default=0),'—' if a.get('first_II_wave',-1)<0 else a['first_II_wave'],a.get('paid_gold','—')))
    lines += ['','真实逐波记录：waves.csv。全队列（包含未到达波，不能算战斗验证）：queues.csv。原始输入、卡面、每次购买、阶段与事件见 m3_battle_matrix.json。','',
              '兼容/内点首差：'+json.dumps({k:{key:val for key,val in v.items() if key not in ('left','right')} for k,v in data['comparisons'].items()},ensure_ascii=False),
              '断言失败：'+json.dumps(data['failures'],ensure_ascii=False), '输出队列独立核验：'+json.dumps(checks,ensure_ascii=False)]
    source.with_name('战斗矩阵.md').write_text('\n'.join(lines)+'\n',encoding='utf-8')
    print('arms',len(data['arms']),'waves actually fought',len(rows),'queue rows',len(queues),'failures',len(data['failures']),'schedule_checks',checks['checks'],'schedule_errors',len(checks['errors']))
    if checks['errors']:raise ValueError(checks['errors'][:4])


if __name__ == '__main__':
    p=argparse.ArgumentParser();p.add_argument('source');p.add_argument('--central',help='new output directory remains separately traceable; combine final-equivalent arms here');ns=p.parse_args();export(ns.source,ns.central)
