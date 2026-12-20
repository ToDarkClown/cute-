"""Rank the measured production difficulties by the actual type of encounter they can change.
Read-only game inputs. Requires full final crosswalk; never marks an untested redesign as shipped."""
import csv,json
from itertools import combinations
from math import dist
from collections import Counter
from statistics import median,mean
from audit_s7_campaign_ease import OUT,directory,id_rows,BASELINE,RECHECK,write_csv,dump
from synchronize_s7_campaign_encounter import poly
from observed_s7_campaign_peaks import match
def md(p):return json.loads(p.read_bytes())
def separation(paths):
    pts=[poly(p)[1] for p in paths]
    secs=[[min(t,key=lambda q:abs(q[0]-v))[1]for v in(84,140,196,252,308)]for t in pts]
    def pd(l,r):return mean(dist(x,y)*56 for x,y in zip(secs[l],secs[r]))
    third=max((min(pd(a,b)for a,b in combinations(g,2))for g in combinations(range(len(pts)),3)),default=0)
    two=max((pd(a,b)for a,b in combinations(range(len(pts)),2)),default=0)
    return round(third),round(two)
def main():
    dst=OUT/'delivery';data=list(csv.DictReader((dst/'before-after-300.csv').open(encoding='utf-8-sig')));D=directory()
    partial=[r for r in data if r['verified_final']!='True' or r['verified_baseline']!='True'];assert len(data)==300 and not partial,[r['stage']for r in partial]
    core=[];prepare=[]
    for r in data:
        z={'id':r['stage'],'role':r['role'],'normal_target':float(r['wanted']),'C_ease':float(r['current_score']),'C_wins':int(r['current_normal_wins'])}
        prepare.append(z)
    b=match(prepare);relief={x['recovery'] for x in b.values() if x.get('recovery')};peaks={x['observed']for x in b.values()if x.get('observed')}
    for r in data:
        k=r['stage'];z=D[k][1];s=r['current_SHA'];raw=id_rows(OUT/RECHECK,k);rb=id_rows(OUT/BASELINE,k)
        q=[(raw.get(('C',t),{}) if raw.get(('C',t),{}).get('level_sha')==s else rb['C',t])for t in('0','1')]
        assert all(x['level_sha']==s for x in q)
        goal=z['goal'];m=z.get('mechanics')or{};P=z['recipe']['variants'][0]['paths'];tx,dx=separation(P)
        lo,hi=map(float,r['broad_band'].split('-'));C=float(r['current_score']);N=int(r['current_normal_wins'])
        w2=z['waves'][1];told=len(w2['spawns']);front=len(set(x['lane']for x in w2['spawns']));deploy=median(len(x['waves'][1]['lineup']) for x in q)
        if int(k[1:])<4:bucket='新手步骤优先'
        elif N<2:bucket='阵容敏感；先复核替代打法'
        elif k in relief:bucket='已实证回落；保留'
        elif lo<=C<=hi:bucket='当前处于阶段目标'
        elif C<lo:bucket='可能过难；优先具体目标复盘'
        elif m.get('boss'):bucket='首领；看本人死位/拦截窗口'
        elif z.get('sluice_revision')==2:bucket='水闸；比较两岸，保持既有分流'
        elif z.get('counterraid'):bucket='反攻；比较两窝援军差异'
        elif z.get('frontline_outpost') or k=='G028':bucket='前哨；仓库和哨站双结果'
        elif goal=='escort':bucket='护送；复盘车体实际血量和路线'
        elif goal=='harvest':bucket='订单；复盘交货时机和备战粮'
        elif len(P)>=3 and tx>=145 and front>=3:bucket='三前沿；较早出现一支完整小队'
        elif len(P)>=2 and dx>=210:bucket='两翼；检查真实同时压力和共防火力'
        elif len(P)>=2:bucket='早汇流；检查中段共防而非纸面路数'
        else:bucket='单路；检查敌人倒守位后是否还有突围窗口'
        watch=('实测原生关/实测终局；分组是下一轮假设，不是待批量发布的方案。')
        if r['production_changed']=='True':watch='第一批正式修改；实测终局，是否仍偏轻独立记录。'
        row=dict(关卡=k,正式终局评分=C,目标区间=r['broad_band'],正常获胜打法=N,零购买获胜打法=int(r['current_zero_wins']),
            几何路数=len(P),第二波出怪路=front,第二波实体槽=told,第二波两阵守卫中位=deploy,三条路前段最弱分离像素=tx,两路前段最大分离像素=dx,
            当前正式已调整=r['production_changed'],实际回落=k in relief,实际波峰=k in peaks,后续类型=bucket,验收边界=watch)
        core.append(row)
    write_csv(dst/'second-pass-routing-300.csv',core)
    g=Counter(x['后续类型'] for x in core);dump(dst/'second-pass-routing-counts.json',g)
    print(json.dumps(g,ensure_ascii=True))
if __name__=='__main__':main()
