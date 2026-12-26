"""Refresh derived non-historical M67 QA handoff. Never starts Godot or alters a map."""
from pathlib import Path
from datetime import datetime
import json,time
from run_m67_qa import BASE,ROOT
from m67_qa_summary import summary
from m67_qa_bands import summarize
def dump(p,d):p.write_text(json.dumps(d,ensure_ascii=False,separators=(",",":")),"utf8")
def checkpoint(label):
    data=summary();token=time.time_ns();raw=BASE/f"actual-summary-{token}.json";dump(raw,data)
    bands=summarize(data);bands["input"]=raw.name;growth=BASE/f"growth-bands-{token}.json";dump(growth,bands)
    from m67_natural_evolution import evolution_summary
    er=evolution_summary(data);eff=BASE/f"natural-evolution-{token}.json";dump(eff,er)
    c=data["counts"]["C"];q=data["wave_qualification"];s=data["specialist_separate"];snapshot=datetime.now().astimezone().isoformat(timespec="seconds")
    doc=ROOT/"design/garden-guard"/"M6M7-全线验收动态清单-20261225.md"
    w=[f"# M6/M7 隔离主线：全线验收动态清单",f"\n采样 {snapshot}，节点 {label}。本表仅汇总同地图、同波表、同成长、同模型的回执；未测不是失败，脚本失败不是玩家无法过关。",f"\n- 实际引擎装载 {c.get('loaded',0)}/300；原生选波通过 {q['maps']}/300，覆盖 {q['waves']} 波、{q['direct']} 只真实直接来敌。门口同 tick {q['same_mouth']}，无外力持续近门重叠 {q['unforced_first84_pairs']} 对。前3关执行专用的新手数量，不把分裂或召唤子体算作直接来敌。",f"- 当前正常 C：{c.get('actual_battle',0)} 张已进行完整战斗；{c.get('victory',0)} 张以常规或备用合法阵容赢过；算上另列独立专项，{c.get('maps_with_verified_routine_or_distinct_specialist_victory',0)} 张已找到合法胜法。",f"- 常规/备用 C 运行记录真实胜 {c.get('run_victory',0)} 局、真实败 {c.get('run_defeat',0)} 局；两者不能和下列专项、人工、压力合计为玩家胜率。",f"- 首领：{sum(bool(v) for v in data['boss_observation'].values())}/{len(data['boss_observation'])} 个节点已记录真实首领出生和路径。","\n| 成长档 | 真战地图 | 有合法常规/备用胜局地图 | 实际胜局 | 实际败局 |","|---|---:|---:|---:|---:|"]
    for k in ("A","C","D"):
        z=data["counts"][k];w.append(f"| {k} | {z.get('actual_battle',0)} | {z.get('victory',0)} | {z.get('run_victory',0)} | {z.get('run_defeat',0)} |")
    from collections import defaultdict
    obj_wins={g for g,proofs in data.get("objective_independent",{}).items() if any(t.get("resolved")=="victory" and not any(t["missing"].values()) for proof in proofs for t in proof["records"])}
    kinds=defaultdict(lambda:dict(maps=0,qualified=0,actual=0,wins=0,defeats=0,retried=0,deliberate=0))
    for gid,stage in data['levels'].items():
        k=stage.get('mechanism','unidentified');x=kinds[k];p=stage['profiles'].get('C',{})
        x['maps']+=1;x['qualified']+=bool(p.get('qualified'));runs=p.get('attempts',[])
        x['actual']+=bool(runs);x['wins']+=bool(gid in obj_wins or any(t['outcome']=='victory' for t in runs) or any(t['outcome']=='victory' and not t.get('gate_failures') for t in s.get(gid,{}).get('current',[])))
        falls=[t for t in runs if t['outcome']=='defeat'];x['defeats']+=len(falls);x['retried']+=sum(bool((t.get('retry') or {}).get('applied')) for t in falls)
        x['deliberate']+=sum(t.get('outcome')=='defeat' and bool((t.get('retry') or {}).get('restored')) for proof,t in p.get('intentional',[]))
    w+=["","## 按地图主机制区分已测与未测","胜图按地图唯一计数，常规真败和重试列按局计数；独立专项策略的失败在另栏。故意失败不计胜率。","| 地图主机制 | 已装图 | 逐波资格 | 实战图 | 合法胜图 | 常规真败/实际重试 | 故意失守并实际重试 |","|---|---:|---:|---:|---:|---:|---:|"]
    for k,x in sorted(kinds.items()):
        w.append(f"| {k} | {x['maps']} | {x['qualified']} | {x['actual']} | {x['wins']} | {x['defeats']}/{x['retried']} | {x['deliberate']} |")
    w+=["","## 同一阵容同一操作策略的成长比较","仅实际完成A、C、D且首选打法一致的关卡入同组。W/L按零养成、正常、高成长顺序记录；每关其他合法打法、补证另列。","| 关段 | 同策略三档完整图数 | 结果组合及图数 |","|---|---:|---|"]
    for segment,v in bands["bands"].items():w.append(f"| {segment} | {v['same_policy_ACD_paired_maps']} | "+(", ".join(f"{a}: {n}" for a,n in sorted(v["paired_outcome_A_C_D"].items())) or "未形成三档对照")+" |")
    w+=["","## 自然战斗进化贡献（不计受控夹具）",f"完整16路线按实际等级/效果/计量单位列出，基础命中、标记、排队和实效分开，不重复累加二进子项：`tmp/checks/m67-qa/{eff.name}`。"]
    for group,section in er["counts"].items():
        w.append(f"- {group}: {section['maps']} 图、{section['runs']} 局，其中 {section['with_evidence']} 份实际贡献账本。")
    w+=["","## 专项与风险"]
    comparison=["","### 零养成 A 与高养成 D：同一策略，不换阵容策略脚本",
        "每图只取第一套相同策略的真实终局。相同策略会按真实解锁与余粮作不同购买；不是同一份逐格操作，也不等于玩家胜率。未形成配对的图不在表中。",
        "| 关段 | 已配对 | 两档都胜 | 仅高养成胜 | 仅零养成胜 | 两档都败 |",
        "|---|---:|---:|---:|---:|---:|"]
    for segment,v in bands["bands"].items():
        pairs=v["paired_outcome_A_D"];comparison.append(f"| {segment} | {v['same_policy_AD_paired_maps']} | {pairs.get('WW',0)} | {pairs.get('LW',0)} | {pairs.get('WL',0)} | {pairs.get('LL',0)} |")
    inverse=[g for v in bands["bands"].values() for g in v["AD_zero_won_high_lost"]]
    comparison.append("同策略出现零养成胜、高养成败："+("、".join(inverse) if inverse else "当前配对未观察到")+"。若出现，优先查实际购买、选卡和已见终局，不能据此断言成长数值倒挂。")
    w[-2:-2]=comparison
    for g,v in s.items():
        rr=[r for r in v['current'] if not r.get('gate_failures')]; wins=sum(r['outcome']=='victory' for r in rr); losses=sum(r['outcome']=='defeat' for r in rr)
        w.append(f"- {g} 当前独立合法专项 {wins} 胜 {losses} 败，另有 {v['historical_count']} 条非现行专项记录，不重复计数。")
    no=[g for g,x in data["levels"].items() if g not in obj_wins and x["profiles"].get("C",{}).get("attempts") and not any(y["outcome"]=="victory" for y in x["profiles"]["C"]["attempts"]) and not any(y["outcome"]=="victory" and not y.get('gate_failures') for y in s.get(g,{}).get("current",[]))]
    w.append("- 已实战但尚无合法胜证："+("、".join(sorted(no)) if no else "无（不含尚未运行的关卡）。"))
    errors=[g for g,x in data["levels"].items() if any(z["errors"] and (not z["qualified"] if k=="C" else not z["attempts"]) for k,z in x["profiles"].items())]
    w.append("- 无可覆盖证据的技术门禁失败："+("、".join(sorted(errors)) if errors else "无。历史失败见原日志。"))
    mixed=[(g,k,m) for g,x in data["levels"].items() for k,prof in x["profiles"].items() for m in prof.get("mixed_job_facts",[])]
    if mixed:
        w+=["","## 技术断言未通过的实战批（原样保留，不并常规胜率）"]
        for g,k,m in mixed:
            observed=", ".join(f"{r['strategy']}={r['phase']}" for r in m["observations"])
            w.append(f"- {g}/{k}：{observed}。其中备战卡住不算输，已结算的同批其他局保留事实，不算一个全通过的常规关。原始 {m['proof']}。")
    w+=["","原始全量清单（逐G的身份、各档/各策略、缺口、对照）见 `tmp/checks/m67-qa/"+raw.name+"`，同打法分段统计 `tmp/checks/m67-qa/"+growth.name+"`。原生窗口、真实用户决定、人工高粮压力不入本表。"]
    atomic=doc.with_name(doc.name+".pending");atomic.write_text("\n".join(w)+"\n","utf8");atomic.replace(doc)
    print(str(doc),raw.name,flush=True)
if __name__=="__main__":
    import sys
    checkpoint(sys.argv[1] if len(sys.argv)>1 else "手动复核")