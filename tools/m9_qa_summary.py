"""Summarize actual signed M9 model receipts, without claiming human difficulty."""
import argparse,json,statistics,hashlib
from collections import Counter,defaultdict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
DOC=ROOT/"design/garden-guard/m9"

def read(p):
    return json.loads(Path(p).read_bytes())

def rows(indexes, name):
    data=[]
    for index in indexes:
        idx=read(index)
        for folder in idx["folders"]:
            d=Path(folder)
            if not d.is_absolute():d=ROOT/d
            r=read(d/name)
            sig=read(d/"model-build.json")
            if not (r.get("complete") and r.get("jobs_done")==r.get("jobs_total") and not r.get("failures") and sig.get("start")==sig.get("finish")):
                raise ValueError(f"incomplete/stale receipt {d}")
            for e in r["results"]:
                data.append({**e,"receipt":(d/name).relative_to(ROOT).as_posix(),"model_sha":sig["start"]["sha256"]})
    return data

def valid(x):
    return x.get("loaded",False) and x.get("technical_pass",False) and not x.get("gate_failures")

def order_terminal_retry_offset(e):
    """Old assertion compares post-terminal wave counter (total+1) to actual legal last-wave checkpoint.
    Preserve raw flags. Classify actual strategy loss only if all independent receipt fields support it.
    """
    r=e.get("result",{});t=r.get("retry",{});w=e.get("wave_count",0);end=r.get("waves",[])
    return bool(e.get("loaded") and not e.get("technical_pass") and e.get("gate_failures")==["actual failed wave retry restored"]
        and e.get("goal_kind")=="harvest" and r.get("outcome")=="defeat" and r.get("orders",{}).get("result")=="failed_harvest"
        and r.get("waves_cleared")==w and len(end)==w and end[-1].get("wave")==w
        and t.get("allowed") and t.get("applied") and t.get("failed_wave")==w+1 and t.get("actual_wave")==w and t.get("phase") in ("prep","reward"))
def battle_stats(e):
    r=e["result"]; waves=r.get("waves",[])
    sums=Counter()
    for w in waves:
        for k,v in w.get("ledger",{}).items():
            if isinstance(v,(float,int)) and k not in ["opening","closing","deployed_cells","harvest_skipped"]:
                sums[k]+=v
    completed=sum(1 for w in waves if w.get("phase")!="defeat" and w.get("ticks",0)>0)
    roles=Counter(pl[1] for pl in r.get("placements",[]) if isinstance(pl,list) and len(pl)>1)
    roster_names={"bigmouth":"大嘴","healer":"医师","fog":"雾团","bell":"铃铛","deepseek":"鸡太美","claude":"萝卜猫","longneck":"长颈","mushroom":"蘑菇"}
    roster_desc="、".join(f"{roster_names.get(role,role)}×{n}" for role,n in roles.items()) or "无招募记录"
    peak=max((w.get("ledger",{}).get("deployed_cells",0) for w in waves),default=0)
    reason=("仓/生命耗尽" if r.get("hp")==0 else "特殊目标/结算未满足") if r.get("outcome")=="defeat" else ""
    if r.get("orders",{}).get("result")=="failed_harvest":reason="订单未完成；守仓并非失败原因"
    if r.get("outcome")=="defeat" and r.get("special_goal",{}).get("kind") in ("escort","dual","order"):
        reason+=f"，{r.get('special_goal',{}).get('kind')}；见特殊目标回执"
    return dict(
        level=e["level"],profile=e.get("profile"),policy=e.get("policy"),roster=e.get("roster"),early_dual=e.get("early_dual",False),
        effective_id=e.get("effective_id",e.get("candidate_id","M8")), model_sha=e["model_sha"],receipt=e["receipt"],
        outcome=r.get("outcome"), hp=r.get("hp"), waves_played=len(waves),completed_waves=completed,total_waves=e["wave_count"],
        failed_wave=waves[-1]["wave"] if waves and r.get("outcome")=="defeat" else None,
        first_affordable=r.get("first_affordable_wave",-1),e1=r.get("e1_first_wave",-1),e2=r.get("e2_first_wave",-1),
        e1_count=r.get("e1_count",0),e2_count=r.get("e2_count",0),e2_completed=e.get("e2_completed_battle_waves",0),
        end_food=r.get("food_end"),mid_food=waves[(len(waves)-1)//2].get("ledger",{}).get("closing") if waves else None,
        sums=dict(sums),ticks=sum(w.get("ticks",0) for w in waves),chosen=r.get("chosen_routes",{}),placements=r.get("placements",[]),
        evolutions=r.get("evolutions",[]),special=r.get("special_goal",{}),leaks=r.get("leaks_total"),retry=r.get("retry",{}),
        raw_result=r,raw_technical_pass=e.get("technical_pass"),raw_gate_failures=e.get("gate_failures"),terminal_retry_offset=order_terminal_retry_offset(e),roster_desc=roster_desc,peak_guards=peak,reason=reason,guardian_metrics=r.get("guardian_metrics",{}),
    )
def med(values):
    a=[x for x in values if x is not None and isinstance(x,(int,float)) and x>=0]
    return round(statistics.median(a),1) if a else "无"

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--load",type=Path,nargs="*",default=[])
    p.add_argument("--battle",type=Path,nargs="*",default=[])
    p.add_argument("--old",type=Path,nargs="*",default=[])
    p.add_argument("--qualify",type=Path,nargs="*",default=[])
    p.add_argument("--out",type=Path,required=True)
    a=p.parse_args()
    l=rows(a.load,"m9_qa_runner.json")
    q=rows(a.qualify,"m9_qa_runner.json")
    b=rows(a.battle,"m9_qa_runner.json")
    old=rows(a.old,"m8_qa_runner.json")
    good=[battle_stats(x) for x in b if (valid(x) or order_terminal_retry_offset(x)) and "result" in x and x["result"].get("outcome") in ("victory","defeat")]
    oldgood=[battle_stats(x) for x in old if valid(x) and "result" in x and x["result"].get("outcome") in ("victory","defeat")]
    offsets=[x for x in b if order_terminal_retry_offset(x)]
    bad=[x for x in l+q+b if not valid(x) and not order_terminal_retry_offset(x)]
    def groups(g):
        o=defaultdict(list)
        for x in g:o[(x["profile"],x["policy"],x["roster"],x["early_dual"])].append(x)
        return o
    a.out.mkdir(parents=True,exist_ok=True)
    (a.out/"m9-qa-summary.json").write_text(json.dumps({"load":l,"qualify":q,"battle":good,"old":oldgood,"technical_issues":bad,"known_terminal_retry_assertion_offsets":offsets},ensure_ascii=False,indent=1),encoding="utf8")
    lines=["# M9 正常粮与阵容成长实战对照","",
        "只统计当前签名的真实模型合法支付与终局。脚本胜败不是玩家胜率、难度判定或正式平衡结论；另存完整失败回执。",
        f"- 加载记录：{len(l)}，技术通过{sum(valid(x) for x in l)}。 真实特殊资格记录：{len(q)}，通过{sum(valid(x) for x in q)}。",
        f"- 正常粮真实终局：{len(good)}，胜{sum(x['outcome']=='victory' for x in good)}，败{sum(x['outcome']=='defeat' for x in good)}；技术异常记录{len(bad)}（不得计为战略败）。",
        "", "|成长/策略/阵型/早双核|样本/胜|首可买|首一进|首二进|二进后完成实际交战波中位|收粮|末粮|", "|---|---:|---:|---:|---:|---:|---:|---:|"]
    for key,g in groups(good).items():
        lines.append(f"|{' / '.join(map(str,key))}|{len(g)}/{sum(x['outcome']=='victory' for x in g)}|{med(x['first_affordable'] for x in g)}|{med(x['e1'] for x in g)}|{med(x['e2'] for x in g)}|{med(x['e2_completed'] for x in g if x['e2']>0)}|{med(x['sums'].get('harvest',0) for x in g)}|{med(x['end_food'] for x in g)}|")
    lines+=["","## 实际二进成型时长","","|策略档|有二进/局|二进后完成≥2波|二进后完成≥3波|峰值守卫数中位|","|---|---:|---:|---:|---:|"]
    for key,g in groups(good).items():
        lines.append(f"|{key}|{sum(x['e2_count']>0 for x in g)}/{len(g)}|{sum(x['e2_completed']>=2 for x in g)}|{sum(x['e2_completed']>=3 for x in g)}|{med(x['peak_guards'] for x in g)}|")
    lines+=["","## 同成长同策略M8/M9对照","", "|关号|策略|M8胜败/一进/二进/粮收入/末粮|M9胜败/一进/二进/粮收入/末粮/二进后波|","|---|---|---|---|"]
    for x in good:
        candidates=[z for z in oldgood if all(z[i]==x[i] for i in ['level','profile','policy','roster'])]
        if not candidates or x["early_dual"]:continue
        z=candidates[-1]
        s=lambda v:"/".join(str(v[i]) for i in ['outcome','e1','e2'])+f"/{v['sums'].get('harvest',0)}/{v['end_food']}"
        lines.append(f"|{x['level']}|{x['policy']}/{x['roster']}|{s(z)}|{s(x)}/{x['e2_completed']}|")
    lines+=["","## 实际支付/成长与受伤","", "完整每波粮账（收、招募、E1/E2、开地、技能、其它净变动）、阵容、选择和交战时间、真实伤害/治疗/盾、支付与重试均在 m9-qa-summary.json 的 raw_result 中。无实际二进、未触发技能或末波购买均原样保留。"]
    (DOC/"M9-正常粮与阵容成长实战对照.md").write_text("\n".join(lines)+"\n",encoding="utf8")
    if offsets:
        detail=["","## 历史订单终局重试断言偏差","","原回执 technical_pass=false，不修改断言、不重新标记门禁通过。真实订单败局单独计入策略终局：终局计数已越过末波，实际恢复末波准备；以下全部满足订单失败、已完成末波和实际重试成功的严格条件。"]
        for x in offsets:detail.append(f"- {x['level']} {x.get('policy')}：{x['result']['orders']}；{x['result']['retry']}；{x['receipt']}")
        with (DOC/"M9-正常粮与阵容成长实战对照.md").open("a",encoding="utf8") as f:f.write("\n".join(detail)+"\n")
    by_level=defaultdict(list)
    for x in good:
        if x["profile"]=="C" and not x["early_dual"]:by_level[x["level"]].append(x)
    pending=[g for g,xs in sorted(by_level.items()) if not any(x["outcome"]=="victory" for x in xs)]
    fail=["# M9 待项目方真人验证关卡清单","",
          "仅列实际正常成长C的合法模型策略未取胜关卡，不是难度设计错误；自动失败不能断言玩家不可通关。故意失守、技术失败、尚未测试与战略失败分开。保留G041旧M8真实败局，不用本次成绩覆盖。",
          f"已取得C正常终局的地图 {len(by_level)}；当前尚无C模型胜证 {len(pending)}。未跑/技术未完成不可记作战略失败。",
          "", "|关号|策略|失败波/仓|实际进化路线|回执与版本（完整操作、粮账见JSON）|","|---|---|---|---|---|"]
    for g in pending:
        for x in by_level[g]:
            brief=";".join(f"{k}={v}" for k,v in x['chosen'].items()) or "无路线"
            fail.append(f"|{g}|{x['policy']}/{x['roster']}|W{x['failed_wave']}/{x['hp']}|{x['roster_desc']}；{brief}；峰值{x['peak_guards']}；{x['reason']}；漏怪{x['leaks']}|{x['receipt']} · {x['effective_id'][:16]} · {x['model_sha'][:16]}|")
    fail+=["","## 技术异常（独立）",""]
    for x in bad:fail.append(f"- {x['level']} {x.get('policy')} {x.get('gate_failures')}，{x['receipt']}")
    missing=[f"G{i:03d}" for i in range(1,301) if f"G{i:03d}" not in by_level]
    fail+=["","## 未取得正常C完整终局（不等于失败）","",", ".join(missing) if missing else "无"]
    (DOC/"M9-待项目方真人验证关卡清单.md").write_text("\n".join(fail)+"\n",encoding="utf8")
    print(json.dumps({"load":len(l),"qualify":len(q),"battles":len(good),"wins":sum(x['outcome']=='victory' for x in good),"strategic_fails":len(pending),"technical_issues":len(bad)},ensure_ascii=False))
if __name__=="__main__":main()

