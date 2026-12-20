"""Produce a human-readable campaign clearance report from REAL matched Godot rows; partial runs remain visibly partial."""
from pathlib import Path
from collections import Counter
from statistics import median
import argparse,csv,json,html
from observed_s7_campaign_peaks import match
from audit_s7_campaign_ease import BASELINE,BASELINE_D,RECHECK,OUT,ROOT,annotate,id_rows,directory,roles,static_rows,dump,write_csv
def pick(seq):
    return ', '.join(seq) or '无'
def value(x):
    return '未测' if x is None else str(x)
def mk(mode='baseline',dest=None):
    out=Path(dest)if dest else OUT
    base=OUT/(BASELINE if mode=="baseline" else RECHECK); db=directory(); tar=static_rows(db,roles(db)); data=[]; watch=[]
    first_shas={}
    for qpath in sorted(OUT.glob('*/promotion-*.json'),key=lambda p:int(p.stem.split('-')[-1])):
        for trial in json.loads(qpath.read_bytes())['detail']:first_shas.setdefault(trial['id'],trial['before_source'])
    for s in tar:
        s=dict(s)
        id=s['id']
        if mode=='baseline' and id in first_shas:s['sha']=first_shas[id]
        r=id_rows(base,id)
        if mode=='combined':
            r=id_rows(OUT/BASELINE,id);r.update(id_rows(OUT/RECHECK,id))
        fixes=id_rows(OUT/'harvest-policy',id) if s['mode']=='harvest' else {}
        r.update(fixes);r.update(id_rows(OUT/BASELINE_D,id))
        r.update({k:v for k,v in id_rows(OUT/'v2-late-growth',id).items() if k[0] in ('D','E')})
        rows={k:v for k,v in r.items() if v.get('level_sha')==s['sha'] and not v.get('error') and not v['assist']}
        a=annotate(s,rows)
        extra=id_rows(OUT/'alt-v2',id,('2','3'))
        for profile in ('A','C','D','E'):
            alt=[v for (party,sty),v in extra.items() if party==profile and v['level_sha']==s['sha'] and not v.get('error') and not v['assist']]
            if alt:
                a[profile+'_extra_wins']=sum(v['phase']=='victory'for v in alt);a[profile+'_extra_trials']=len(alt)
                a[profile+'_extra_objectives']=';'.join(f"{v['policy']}:{v['phase']}:{v['goal_hp']}" for v in alt)
                if any(v.get('outpost')for v in alt):
                    a[profile+'_extra_outpost_saved']=sum(v.get('outpost',{}).get('hp',0)>0 for v in alt)

        for p in ('A','C','D','E'):
            if p+'_ease'not in a:continue
            a[p+'_why_loss']='/'.join(v.get('goal_result','')for (pp,_),v in rows.items() if pp==p and v.get('phase')=='defeat')
        msg=''
        if 'C_ease'in a and a['mode']=='harvest' and not fixes and any(v.get('goal_result')=='failed_harvest'for v in rows.values()):
            msg='订单脚本需复核，不能推断战力不够';a['trial_status']='needs_order_policy_check'
        elif id in ('G001','G002','G003'):msg='教学关优先保留无压力操作'
        elif 'C_outpost_saved'in a and a['C_outpost_saved']==0:msg='两套守仓阵均未保住额外前哨，不按满仓盲目加压'
        elif id in ('G190','G292'):msg='双岸阵或临波换防复核；旁路不可用数值掩盖'
        elif a.get('C_wins')==1:msg='两阵一胜一负，先找替代阵/战术再动数值'
        elif a.get('D_wins')==0 and a.get('C_wins',0)>0:msg='更高预算不等于更强阵型，复查主力星与战术'
        a['note']=msg
        if 'trial_status'not in a:a['trial_status']='complete_two_profiles'if 'C_ease'in a and 'A_ease'in a else 'partial_or_pending'
        for p in ('A','C','D','E'):
            if p+'_ease'not in a:continue
            parts=[v for (g,m),v in rows.items() if g==p]
            a[p+'_actual_spend']=round(median(v['growth']['spent'] for v in parts))
            a[p+'_min_required_hp_fraction']=round(min(min([v['hp']/max(1,v['hp_max'])]+[a/max(1,b)for a,b in zip(v['goal_hp'],v['goal_hp_max'])]) for v in parts),3)
        data.append(a)
    auth=[r for r in data if r['trial_status']=='complete_two_profiles']
    ntrial=sum(r.get('A_trials',0)+r.get('C_trials',0)for r in data)
    false_assessment=[r['id']for r in data if r['trial_status']=='needs_order_policy_check']
    groups=[]
    for first,last,lo,hi in ((1,60,8,9),(61,100,7,9),(101,200,6,8),(201,240,5.5,7.5),(241,300,5,7)):
        block=[r for r in auth if first<=int(r['id'][1:])<=last]
        if not block:
            groups.append(dict(range=f'G{first:03}–G{last:03}',count=0,median=None,total=last-first+1,match=0,zero_blocks=0,zero_tested=0));continue
        vals=[r['C_ease'] for r in block]
        groups.append(dict(range=f'G{first:03}–G{last:03}',count=len(block),total=last-first+1,median=round(median(vals),2),
            match=sum(lo<=v<=hi for v in vals),normal_loss=sum(r['C_wins']==0 for r in block),zero_blocks=sum(r['A_wins']==0 for r in block),rescued_by_extra=sum(r['A_wins']==0 and r.get('A_extra_wins',0)>0 for r in block),zero_tested=len(block),zero_pass_both=sum(r['A_wins']==2 for r in block),normal_pass_both=sum(r['C_wins']==2 for r in block),normal_tactic_sensitive=sum(r['C_wins']==1 for r in block),normal_too_easy=sum(r['C_ease']>hi for r in block),normal_too_hard=sum(r['C_ease']<lo for r in block),intended_band=[lo,hi]))
    by_n={int(r['id'][1:]):r for r in auth}
    pairs=[dict(peak=r['id'],recovery=by_n[n+1]['id'],peak_ease=r['C_ease'],recovery_ease=by_n[n+1]['C_ease'],advantage=round(by_n[n+1]['C_ease']-r['C_ease'],2))for n,r in by_n.items() if 'peak'in r['role'] and n+1 in by_n]
    frontier=0;first_block=None
    for n in range(1,301):
        if n not in by_n:break
        if by_n[n]['A_wins']==0 and not by_n[n].get('A_extra_wins',0):first_block=n;break
        frontier=n
    # Audit independent late maps without claiming that a zero-investment player could reach them naturally.
    matches=match(data)
    write_csv(out/f'curve-{mode}-natural-peaks.csv',list(matches.values()))
    queue=[]
    for r in auth:
        if r.get('note'):continue
        nearby=matches.get(int(r['id'][1:]),{})
        if nearby.get('observed') and nearby['observed']!=r['id']:continue
        n=int(r['id'][1:]);ease=r['C_ease']
        if not r['C_wins']:severity=4.5
        elif (r['role']=='peak' or r['role']=='boss_peak') and ease>r['normal_target_hi']+.4:severity=ease-r['normal_target_hi']+.7
        elif int(n)>=100 and r['A_wins']==2 and r['A_ease']>=7 and ease>r['normal_target_hi']+.4: severity=(ease-r['normal_target_hi'])+.5
        elif abs(ease-r['normal_target'])>1.15:severity=abs(ease-r['normal_target'])-.3
        else:continue
        queue.append(dict(id=r['id'],role=r['role'],mode=r['mode'],C_ease=ease,A_ease=r['A_ease'],priority=round(severity,2),suggest='实际波次减压'if ease<r['normal_target']else'恢复峰谷/检验阵容与养成收益'))
    queue.sort(key=lambda z:-z['priority'])
    write_csv(out/f'curve-{mode}-levels.csv',data);write_csv(out/f'curve-{mode}-peaks.csv',pairs);write_csv(out/f'curve-{mode}-worklist.csv',queue)
    summary=dict(source='matched Game model trials; no claims about human win rate',levels_safely_classified=len(auth),requested=300,rows_found=ntrial,score_band_windows=groups,heading='以上为可过分，不是百分比胜率',zero_continuous_prefix=frontier,first_both_failed_tested_progression=first_block,harvest_blocks_pending=false_assessment,pairs=count_pairs(pairs),neighbor_window_verified=sum(v['status']=='matched nearby natural beat'for v in matches.values()),neighbor_window_exposed=sum(v['status']in ('matched nearby natural beat','no verified local beat')for v in matches.values()),ranked_action_count=len(queue))
    dump(out/f'curve-{mode}-report.json',summary)
    h=['# 主线 300 关难度回归','',f'**{len(auth)}/300 关已获得可判定的 A/C 双阵对照。读到 {ntrial} 场对照记录。** 尚无数据的关卡不以静态推算补齐。','',
         '|区间|已测 / 总计|正常养成中位|落在目标带|零养成两阵都失败|','|---|---:|---:|---:|---:|']
    for g in groups:h.append(f"|{g['range']}|{g['count']}/{g['total']}|{value(g['median'])}|{g['match']}/{g['count']}|{g['zero_blocks']}/{g['zero_tested']}|")
    h+=['',f"自然顺序：零养成已连续通过前 {frontier} 关。"+(f'G{first_block:03} 是当前两套打法都过不去的第一关，并非证明无人能通关。'if first_block else '还未验证到连续推进的第一个阻断。'),
       f"已测相邻峰–谷 {len(pairs)} 对，难关后下一关明显放松（差≥0.3）{summary['pairs']['clear_recovery']} 对。",'',
       '正常养成：上一关之前的首胜/章节金币中，按 52% 预算合法购买；这是假定的平衡样本，不是假装代表真人均值。零养成保留正常已解锁守卫、正常粮食及操作，不买天赋和专精。每关独立重建新档。不使用失败援助/小游戏刷钱。',
       '容易度是可重复实战代理指标。胜局以最弱必守目标血量、阵亡、末段推进/压力估容错（5–10）；失败记录为0。一阵输而另一阵赢，分列，不将失败和高分均摊成「刚好能赢」。有粮田/反攻/护送/水闸的关卡另看目标；前哨奖励与仓库分开。','']
    h.append(f"另外，保留原始计划、允许非首领峰在相邻两关自然出现时，已有 {summary['neighbor_window_verified']}/{summary['neighbor_window_exposed']} 个可判定窗口有真实难峰和恢复；不为追表格制造连续硬关。")
    escapes=[r['id'] for r in auth if r['A_wins']==0 and r.get('A_extra_wins',0)>0]
    if escapes:h.append("额外合法阵容能救回的零养成关（不能说零养成绝对过不去）："+pick(escapes))
    if false_assessment:h.append('订单操作需重验，不列为难度失败：'+pick(false_assessment))
    if queue:h.append('优先复验：'+pick([r['id']for r in queue[:12]]))
    (out/f'curve-{mode}-report.md').write_text('\n'.join(h)+'\n',encoding='utf8')
    print(json.dumps(summary,ensure_ascii=True))
def count_pairs(pairs):return dict(tested=len(pairs),clear_recovery=sum(r['advantage']>=.3 for r in pairs),inverted=sum(r['advantage']<-.3 for r in pairs))
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--mode',choices=('baseline','combined'),default='baseline');a=p.parse_args();mk(a.mode)
