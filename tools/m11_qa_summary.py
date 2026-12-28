"""M11 actual signed normal-grain receipts. An AI strategy result is not a difficulty score."""
import argparse,json,statistics,csv
from pathlib import Path
from collections import Counter,defaultdict
import m9_qa_summary as common
ROOT=common.ROOT
DOC=ROOT/"design/garden-guard/m11"
ROUTES=("bigmouth_bump","bigmouth_cover","healer_relay","healer_leaf","fog_corridor","fog_runner","bell_duet","bell_watch","deepseek_rebound","deepseek_pool","claude_fold","claude_trap","longneck_pierce","longneck_snipe","mushroom_burst","mushroom_mat")
def md(name,lines):
    (DOC/name).write_text("\n".join(lines)+"\n",encoding="utf8")
def valid(x):return bool(x.get("loaded") and x.get("technical_pass") and not x.get("gate_failures"))
def nums(target,source):
    for k,v in source.items():
        if isinstance(v,(int,float)) and not isinstance(v,bool):target[k]+=v
def main():
    a=argparse.ArgumentParser();a.add_argument("--battle",nargs="+",required=True,type=Path);a.add_argument("--out",required=True,type=Path);a.add_argument("--control",nargs="*",default=[],type=Path);o=a.parse_args()
    all_rows=common.rows(o.battle,"m11_qa_runner.json")
    if len({x["model_sha"] for x in all_rows})!=1:raise ValueError("Do not merge different final model signatures")
    tech=[x for x in all_rows if not valid(x)];good=[x for x in all_rows if valid(x) and x.get("result",{}).get("outcome") in ("victory","defeat")]
    groups=defaultdict(list);chosen=Counter();e1=Counter();e2=Counter();real=Counter();effects=defaultdict(Counter);actor=defaultdict(Counter);damage=defaultdict(Counter);heal=Counter();healpairs=0;ticks=0;remote=defaultdict(Counter)
    rows=[]
    for x in good:
        r=x["result"]; s=common.battle_stats(x); groups[x["level"]].append(s)
        for route in set(r.get("chosen_routes",{}).values()):chosen[route]+=1
        per=defaultdict(set)
        for item in r.get("evolutions",[]):
            if len(item)>=4:per[item[2]].add(item[3])
        for route,ts in per.items():
            e1[route]+=int(1 in ts);e2[route]+=int(2 in ts)
        realized=set()
        for key,val in r.get("evolution_contributions",{}).get("effects",{}).items():
            route=key.split("/")[0]
            if val.get("is_paid_effect") and val.get("proof")=="realized" and val.get("quantity",0)>0:
                realized.add(route);effects[route][str(val.get("effect"))+"/"+str(val.get("unit"))]+=val["quantity"]
        for route in realized:real[route]+=1
        m=r.get("m10_metrics",{});h=Counter()
        for k,v in m.get("guard_by_actor",{}).items():nums(actor[k],v)
        for k,v in m.get("sources",{}).items():nums(damage[k],v)
        for v in m.get("healing",{}).values():nums(h,v);nums(heal,v)
        healpairs+=int(m.get("two_or_more_live_healer_ticks",0));ticks+=int(m.get("battle_ticks",0))
        for k,v in r.get("enemy_threats",{}).items():
            if k in ("shell_thrower","chestnut_slinger"):nums(remote[k],v)
        s["realized_routes"]=sorted(realized);s["evolution_effects"]=r.get("evolution_contributions",{}).get("effects",{})
        s["threats"]={k:v for k,v in r.get("enemy_threats",{}).items() if k in ("shell_thrower","chestnut_slinger")}
        s["heal"]=dict(h);s["healer_pair_ticks"]=m.get("two_or_more_live_healer_ticks",0);s["total_ticks"]=m.get("battle_ticks",0)
        rows.append(s)
    controls=common.rows(o.control,"m11_qa_runner.json") if o.control else []
    winners=sum(x["outcome"]=="victory" for x in rows);failmaps=[g for g,v in sorted(groups.items()) if all(z["outcome"]!="victory" for z in v)]
    L=["# M11 正常粮阵容与八守卫实效","","真实正常C策略终局；不能当玩家胜率、不能因败局修改难度。受控技能演示和压力富粮另计。",f"有效终局 {len(rows)}，胜 {winners}，败 {len(rows)-winners}；覆盖 {len(groups)} 关；技术失败 {len(tech)}。","", "## 十六路线自然付费真实收益","|路线|选中局|一进支付|超级进化支付|真实付费额外收益局|效果/单位（不可相加）|","|---|---:|---:|---:|---:|---|"]
    for route in ROUTES:L.append(f"|{route}|{chosen[route]}|{e1[route]}|{e2[route]}|{real[route]}|"+("；".join(f"{k}={v}" for k,v in effects[route].items()) or "未观测")+"|")
    L+=["","未出现、未购买、状态授予和实际伤害/救治分列，0不是无效证明。","## 真实远程威胁","|类型|出生|预警|实际果壳命中/烤栗接触|守卫实际失血|漏怪|","|---|---:|---:|---:|---:|---:|"]
    for k,v in remote.items():L.append(f"|{k}|{v['spawned']}|{v['warnings']}|{v['ranged_hits']+v['ember_hits']}|{v['shell_guard_hp']+v['ember_guard_hp']}|{v['leaks']}|")
    L+=["","## 实际守卫伤亡、治疗","|守卫|实例|真实受击|实损HP|实际吸盾|倒地|替补|","|---|---:|---:|---:|---:|---:|---:|"]
    for k,v in sorted(actor.items()):L.append(f"|{k}|{v['instances']}|{v['contacts']}|{v['hp_damage']}|{v['shield_absorbed']}|{v['downs']}|{v['replacements_after_down']}|")
    L+=[f"\n实际治疗请求{heal['requested']}，实疗{heal['effective']}，满血未使用{heal['cap_spill']}；两医师同活{healpairs}/{ticks}ticks。没有足够单变量实证不做因果结论。","","## 实际同地图策略差异","|关卡|阵型|结果/仓|招募收益/收获/进化支出|首E1/E2|两医师活tick|真治疗|已证路线|","|---|---|---|---|---|---:|---:|---|"]
    for s in rows:
        sums=s["sums"];L.append(f"|{s['level']}|{s['roster']}|{s['outcome']}/{s['hp']}|招{sums.get('recruit',0)}/收{sums.get('harvest',0)}/进{sums.get('E1',0)+sums.get('E2',0)}|{s['e1']}/{s['e2']}|{s['healer_pair_ticks']}|{s['heal'].get('effective',0)}|{', '.join(s['realized_routes'])}|")
    L+=["","长颈4粮和鸡4粮比较为同价选择，不保证最终部署数量一致；单/双医师取相同两粮替换大嘴，读取真实各局收支和布置，不能用阵容名称代替真实购买。","后续仅真人反馈及基于合法战术讨论，未调节其他基础参数。"]
    md("M11-正常粮阵容与八守卫实效.md",L)
    P=["# M11 待项目方真人验证关卡清单","","只列当前真实失败、未测、技术异常，不将AI不能通关当关卡太难。",f"本轮有效终局覆盖{len(groups)}，其中{len(failmaps)}关没有受测胜法，另{300-len(groups)}关没有本轮正常粮终局；后者不可计作失败。","|关号|策略/阵型|失败波/仓|实际阵容/粮账|原因/回执|","|---|---|---|---|---|"]
    for g in failmaps:
        for s in groups[g]:
            q=s["sums"];P.append(f"|{g}|{s['policy']}/{s['roster']}|W{s['failed_wave']}/{s['hp']}|{s['roster_desc']}；收{q.get('harvest',0)}/招{q.get('recruit',0)}/进{q.get('E1',0)+q.get('E2',0)}|{s['reason']}；漏{s['leaks']}；{s['receipt']}|")
    P+=["","## 技术失败"]+[f"- {x['level']} {x.get('gate_failures')} {x['receipt']}" for x in tech]+["","## 最多三组实际试玩","1. G003：新档真实天赋购买、免费解锁、4+4与主动技能设置。","2. G006：4粮长颈、首次真实远程威胁、技能耗粮及换装。","3. G291：后期怪潮、新攻击辨识度、真实打断及追击；无需强刷牌或必须通关。","先单独双击 tools/play_m11_fx.cmd 查看全部40态受控攻击。"]
    md("M11-待项目方真人验证关卡清单.md",P)
    o.out.mkdir(parents=True,exist_ok=True)
    (o.out/"normal.json").write_text(json.dumps({"scope":"actual terminal receipts only","battles":rows,"failed_maps":failmaps,"technical":tech,"controls":controls},ensure_ascii=False),encoding="utf8")
    print(json.dumps({"battles":len(rows),"wins":winners,"maps":len(groups),"pending_maps":len(failmaps),"technical":len(tech),"real_routes":sum(v>0 for v in real.values())},ensure_ascii=False))
if __name__=="__main__":main()
