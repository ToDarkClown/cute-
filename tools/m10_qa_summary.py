"""Read current signed M10 receipts, never treat automated outcomes as difficulty."""
import argparse, json, statistics
from pathlib import Path
from collections import Counter, defaultdict
import m9_qa_summary as common
ROOT=common.ROOT
DOC=ROOT/"design/garden-guard/m10"
ROUTES=("bigmouth_bump","bigmouth_cover","healer_relay","healer_leaf","fog_corridor","fog_runner","bell_duet","bell_watch","deepseek_rebound","deepseek_pool","claude_fold","claude_trap","longneck_pierce","longneck_snipe","mushroom_burst","mushroom_mat")
def md(path,lines):
    path.write_text("\n".join(lines)+"\n",encoding="utf8")

def val(x):
    return x.get("loaded") and x.get("technical_pass") and not x.get("gate_failures")
def merge_nums(dest,source):
    for key,value in source.items():
        if isinstance(value,(int,float)) and not isinstance(value,bool):
            dest[key]+=value
def main():
    p=argparse.ArgumentParser()
    for k in ("load","qualify","battle","order","old"):
        p.add_argument("--"+k,nargs="*",type=Path,default=[])
    p.add_argument("--out",required=True,type=Path)
    a=p.parse_args()
    data={k:common.rows(getattr(a,k),"m10_qa_runner.json") for k in ("load","qualify","battle","order","old")}
    # Gate failures remain visible, do NOT classify these as normal strategy failures.
    good=[x for x in data["battle"] if val(x) and x.get("result",{}).get("outcome") in ("victory","defeat")]
    real=[x for x in good if not x.get("old_spacing",False)]
    bad=[x for group in data.values() for x in group if not val(x)]
    stats=[{**common.battle_stats(x),"raw":x} for x in real]
    route_chosen=Counter();paid=Counter();e2=Counter();realized=Counter();effect_totals=defaultdict(Counter)
    by_actor=defaultdict(Counter);sources=defaultdict(Counter);healing=Counter();replacements=Counter()
    healer_pairs=0;total_ticks=0;route_paid_witness=defaultdict(list)
    for x in real:
        r=x["result"];metrics=r.get("m10_metrics",{})
        for route in set(r.get("chosen_routes",{}).values()):route_chosen[route]+=1
        tiers=defaultdict(set)
        for ev in r.get("evolutions",[]):
            if len(ev)>=4:tiers[ev[2]].add(ev[3])
        for route,ts in tiers.items():
            if 1 in ts:paid[route]+=1
            if 2 in ts:e2[route]+=1
        seen=set()
        for k,e in r.get("evolution_contributions",{}).get("effects",{}).items():
            route=k.split("/")[0]
            if e.get("is_paid_effect") and e.get("proof")=="realized" and e.get("quantity",0)>0:
                seen.add(route)
                effect_totals[route][e.get("effect","?")+"/"+e.get("unit","?")]+=e["quantity"]
        for route in seen:
            realized[route]+=1
            route_paid_witness[route].append(x["level"]+"/"+x.get("roster",""))
        for k,row in metrics.get("guard_by_actor",{}).items():merge_nums(by_actor[k],row)
        for k,row in metrics.get("sources",{}).items():merge_nums(sources[k],row)
        for row in metrics.get("healing",{}).values():merge_nums(healing,row)
        for row in metrics.get("replacements",[]):replacements["after_down" if row.get("old_down") else "other_same_pad"]+=1
        healer_pairs+=metrics.get("two_or_more_live_healer_ticks",0);total_ticks+=metrics.get("battle_ticks",0)
    a.out.mkdir(parents=True,exist_ok=True)
    (a.out/"m10-qa-summary.json").write_text(json.dumps({"receipt_groups":data,"real_normal_battles":len(real),"technical_issues":bad},ensure_ascii=False,indent=1),encoding="utf8")
    lines=["# M10 八守卫自然实效与后续建议","","仅采用当前签名、正常粮真实模型结算；未将受控演出、放置夹具、人工富粮视为通关。M9旧回执不计入本轮自然样本。",
       f"本轮实际正常策略终局{len(real)}局；胜{sum(x['result']['outcome']=='victory' for x in real)}、败{sum(x['result']['outcome']=='defeat' for x in real)}。技术异常{len(bad)}份单列。",
       "## 实际成长","", "|路线|选中局|E1支付局|E2支付局|有实际付费效果局|真实量/单位（不同单位不相加）|","|---|---:|---:|---:|---:|---|"]
    for route in ROUTES:
        eff="；".join(f"{k}={v:g}" for k,v in effect_totals[route].items()) or "未观测"
        lines.append(f"|{route}|{route_chosen[route]}|{paid[route]}|{e2[route]}|{realized[route]}|{eff}|")
    lines+=["","未抽到、未支付、已支付但条件未发生、状态授予和真实技能收益必须区分。0不是技能弱的直接证据，亦不能凭特效判定收益。","","|守卫|实际实例|受伤次数|HP实损|护盾实吸收|实际倒地|倒地后同格新实例|","|---|---:|---:|---:|---:|---:|---:|"]
    for k,row in sorted(by_actor.items()):
        lines.append(f"|{k}|{row['instances']}|{row['hp_damage_hits']}|{row['hp_damage']}|{row['shield_absorbed']}|{row['downs']}|{row['replacements_after_down']}|")
    lines+=["","## 主要实际伤害来源","", "|来源/动作|真实接触次数|HP实损|实际吸盾|倒地|","|---|---:|---:|---:|---:|"]
    for k,row in sorted(sources.items(),key=lambda z:z[1]["hp_damage"],reverse=True):
        lines.append(f"|{k}|{row['contacts']}|{row['hp_damage']}|{row['shield_absorbed']}|{row['downs']}|")
    lines+=["",f"医师真实结算请求 {healing['requested']}，实疗 {healing['effective']}，目标满血造成未使用 {healing['cap_spill']}，其他未结算 {healing['unrealized_other']}。含受控技能结算之前已真实进入治疗结算的请求，不推断从未发起的溢出。",
        f"至少两医师同时存活观察 {healer_pairs}/{total_ticks} 战斗tick；倒地后同格新实例 {replacements['after_down']}，其它同格新实例 {replacements['other_same_pad']}。不是两医师因果对照。",
        "守卫安全性本轮只记录，后续真人反馈后再决定远程威胁/治疗是否需调；不擅自修改医师或敌人。",
        "", "## 正常粮成长及机会成本",
        f"首次可买/E1/E2波中位：{common.med(x['first_affordable'] for x in stats)}/{common.med(x['e1'] for x in stats)}/{common.med(x['e2'] for x in stats)}；实际E2后完成≥2波{sum(x['e2_completed']>=2 for x in stats)}局，≥3波{sum(x['e2_completed']>=3 for x in stats)}局。另存逐波粮账、阵容、实际伤害与原路径。",
        "样本可能重合、地图与阵容策略不同，不据全局总量推断相对强度。"]
    md(DOC/"M10-八守卫自然实效与后续建议.md",lines)
    played=defaultdict(list)
    for x in stats:played[x["level"]].append(x)
    pending=[g for g,xs in sorted(played.items()) if all(x["outcome"]!="victory" for x in xs)]
    rows=["# M10 待项目方真人验证关卡清单","",
          "本轮实际正常粮失败策略不是关卡难度裁决，不修改初始粮、种田产量、地图、射程、怪物或特殊目标求胜。没有跑的关卡不能计作失败，M9原144关清单保留。",
          f"本轮新间距正常粮终局覆盖{len(played)}关，其中{len(pending)}关当前受测策略均未取胜。另有未测试{300-len(played)}关（全线加载单独审计）。",
          "|关号|策略/阵营|失败波/仓|实际部署及粮账|原因/回执|","|---|---|---|---|---|"]
    for g in pending:
        for x in played[g]:
            spend=x["sums"]
            rows.append(f"|{g}|{x['policy']}/{x['roster']}|W{x['failed_wave']}/{x['hp']}|{x['roster_desc']}；收{spend.get('harvest',0)}、招{spend.get('recruit',0)}、进化{spend.get('E1',0)+spend.get('E2',0)}；余{ x['end_food']}|{x['reason']}；漏{x['leaks']}；{x['receipt']}|")
    rows+=["","## 有限同条件旧/新间距实战对照","",
           "|关号|策略|旧间距结果|新版结果|旧/新完成波|旧/新实际到仓数量|","|---|---|---|---|---|---|"]
    old=[x for x in data["old"] if val(x)]
    for x in stats:
        match=next((y for y in old if all(y.get(k)==x["raw"].get(k) for k in ("level","profile","roster","policy","early_dual"))),None)
        if match:
            z=common.battle_stats(match)
            rows.append(f"|{x['level']}|{x['policy']}/{x['roster']}|{z['outcome']}/{z['hp']}|{x['outcome']}/{x['hp']}|{z['completed_waves']}/{x['completed_waves']}|{z['leaks']}/{x['leaks']}|")
    rows+=["","## 技术失败/未完成（不计策略败）",""]
    rows += [f"- {x.get('level')} {x.get('policy')} {x.get('gate_failures')} {x['receipt']}" for x in bad] or ["无（原始旧版失败报告仍保留）"]
    md(DOC/"M10-待项目方真人验证关卡清单.md",rows)
    print(json.dumps({"load":len(data["load"]),"load_pass":sum(val(x) for x in data["load"]),"qualify":len(data["qualify"]),"order":len(data["order"]),"new_battles":len(real),"new_wins":sum(x["result"]["outcome"]=="victory" for x in real),"old_battles":len(old),"pending":len(pending),"technical":len(bad)},ensure_ascii=False))
if __name__=="__main__":main()
