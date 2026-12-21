"""Render reproducible T10 R2 trial tables. Read only the signed-off isolated harness result."""
import argparse,csv,json
from pathlib import Path

def emit(src,report,supplement=None):
    data=json.loads(src.read_text(encoding="utf-8"))
    target=src.parent
    detailed=[]
    def measures(r):
        waves=r["waves"]
        return {k:sum(w.get(k,0) for w in waves) for k in ("recruit","harvest","sow","pay_I","pay_II","skill","other","ticks")}
    rows=[]
    for key,r in data["fixed"].items():
        r=dict(r,id="G134",style=key,hunt="none",pressure="fixed",food=key=="diet")
        rows.append(r)
    for r in data["natural"]:
        rows.append(dict(r,food=r["r2"]["food"],phase=r["outcome"]))
    sup=supplement or src.parent/"t10_r2_economy_followup.json"
    if sup.exists():
        ext=json.loads(sup.read_text(encoding="utf-8"))
        for key,r in ext["fixed"].items():
            rows.append(dict(r,id="G278",group="fixed-followup",style=key,hunt="none",pressure="fixed",food=key=="diet"))
        for r in ext["natural"]:
            rows.append(dict(r,group="natural-followup",food=r["r2"]["food"],phase=r["outcome"]))
    for r in rows:
        for w in r["waves"]:
            row={k:r.get(k,"") for k in ("group","id","style","hunt","pressure","profile","food")}
            row.update({k:w.get(k,0) for k in ("wave","opening","harvest","other","sow","recruit","pay_I","pay_II","skill","closing","hp","ticks","end_phase")})
            row.update(purchases=json.dumps(w["purchases"],ensure_ascii=False),selections=json.dumps(w["selections"],ensure_ascii=False))
            detailed.append(row)
    with (target/"actual-food-each-wave.csv").open("w",newline="",encoding="utf-8-sig") as f:
        writer=csv.DictWriter(f,fieldnames=list(detailed[0]));writer.writeheader();writer.writerows(detailed)
    lines=["# T10–T11 第二轮：局内粮、同阵容压力与培养对照","","**范围**：仅隔离试玩。未改正式作物、成长、天赋、箱金、存档或关卡文件。非人工试玩，不能据此宣布300关平衡合格。","",
        "## 项目方亲自指定：长波收成削减、不得涨价","",
        "保持首收和预备粮，成长与行动仍按原波次检查；新增加的备战窗口不再凭空多出等比例的粮。之后把收成里属于作物、沃土与持续增产的部分按“原本还有几次波间／现在有几次”折算。G017 为 3/4，G134 为 3/5，G201 为 2/6。每次至少1粮，余数跨田累计；经营牌直接给粮和下次收获的专项奖励仍足额。菜地报价即实际到账，同一守卫仍各付4粮一进、再付4粮二进。","",
        "正式规则没有固定的‘每波+N粮’；作物通常随波成长。原有条件性来源保留：地块与种植天赋、未用设施退款、存粮天赋限次收益、货箱条件给粮、主动选择的补给等。未实测的组合不作平衡结论。","",
        "## 独立审查：G134 固定对照","",
        "固定 C 档、开局守卫及站位、操作、不寻宝、不放主动技能、首波选蘑菇拦截爆散、W3/W4同一只守卫支付4+4；余下卡一律合法跳过。只在试验夹具里匹配能正常抽到此合法方向的手牌，不改变玩家抽卡逻辑。遇到提前失败只比较共同波段，并在 JSON 保留各波阵容和付款。果壳/烤栗是保持密度组其余怪、时间、分路不动后仅添加相应远程，两者不互相冒充。","",
        "|因素|结局|目标余血|守卫损血|战斗tick|末粮|作物总收成|一进/二进|","|---|---|---|---:|---:|---:|---:|---|"]
    keys={"sparse":"稀疏原样板","ordinary":"仅增加普通怪群","shell":"普通怪群+新增果壳投手","ember":"普通怪群+新增烤栗鼠","diet":"普通怪群+供粮收紧"}
    for key,r in data["fixed"].items():
        a=measures(r);lines.append(f"|{keys[key]}|{r['phase']}|{r['goal']}|暂不使用|{a['ticks']}|{r['food']}|{a['harvest']}|{a['pay_I']}/{a['pay_II']}|")
    lines.extend(["","## 自然抽牌：按真实打法记账","",
       "C/A/D 为测试用合法正常/零购成长/较高成长，不是玩家调查。三种打法分别优先同一只二进、两只各一进、保留免费方向后优先补兵；并不保证阵亡后仍能买完。非固定组各自真实抽牌，不把它当作新增某一个敌人的因果证据。G201 的本组阵容按守位覆盖度部署，不主动追车或强行保车。","",
       "|关|成长|策略|寻宝|压力|减粮|结局/目标余血|收成/其他净收入|招募/技能|一进/二进花粮|首次二进备战波|末粮|箱金|战斗tick|",
       "|---|---|---|---|---|---|---|---|---|---|---:|---:|---:|---:|"])
    for r in data["natural"]:
        a=measures(r);last=r['waves'][-1]
        lines.append(f"|{r['id']}|{r['profile']}|{r['style']}|{r['hunt']}|{r['pressure']}|{'是' if r['r2']['food'] else '否'}|{r['outcome']} / {r['goal']}|{a['harvest']}/{a['other']}|{a['recruit']}/{a['skill']}|{a['pay_I']}/{a['pay_II']}|{r['first_II_before'] or '未成型'}|{last['closing']}|{r['box_coin']}|{a['ticks']}|")
    lines.extend(["","**初轮读数边界：**旧探针会把已倒地但尚留在单位表的守卫损血重复累计。因此初轮 JSON 的 `guard_hp_lost` 全部排除，不用于结论；初轮 hunt_work 混有回防与续打标记，也不表示敲箱次数。目标血、阶段、收支、实际动作和终点 tick 不依赖它。G134 固定组三人没有补兵，稀疏组坚持到W6，普通群W3失守；再加烤栗鼠W2失守。只在共同存活的波段比较，不把提前失败当成伤害更大或通关更快。","",
        "**给下一轮的建议：**G017削减后集中二进和两只一进都能胜（8血），补兵也能胜（9血）；G134紧粮下集中二进并非必胜，分散与补兵有实际价值。G201正常成长固定站位的六波累计收成42→20，余粮20→3；两者均在W6丢车，不把它说成七站通关。G278三策略均满双筐但投入结构和耗时不同，该样本不支持某个进化策略全面最优。先验证追车调位时的技能用粮余地，再决定是否放宽中后程；不要改4+4价格。"])
    native=Path("tmp/checks/rework-R2-G201-1797862524302291700/rework_play.json")
    if native.exists():
        body=json.loads(native.read_text(encoding="utf-8"))
        trace=next((v for v in body.get("steps",[]) if v.get("r2_escort_gallery")),None)
        if trace and body.get("complete") and not body.get("failures"):
            last=trace["evidence"][-1]
            lines.append(f"\n**G201 不靠放宽资源也有不同结果。**同一阶段的原生可见独立调防样板全开，沿途实际换位{len(trace['moves'])}次，终局{last['phase']}，车{last['cart_hp']}/14、余{last['food']}粮。证据：`{native.as_posix()}`（含逐波截图）。这是另一套指令，不是静守实验的逐变量因果对照，也不是人工试玩。")
    sup=supplement or src.parent/"t10_r2_economy_followup.json"
    if sup.exists():
        follow=json.loads(sup.read_text(encoding="utf-8"))
        lines.extend(["","## 聚焦复核：五臂固定同阵与寻宝的实际作业量","",f"补充探针 {follow['assertions']} 项断言，失败 {len(follow['failures'])}；每 tick 重新建立存活血量样本，不沿用初轮旧累计。G278的阵容与G134不同，关内各臂采用同一阵容、同一付粮时点（到达W3/W4时）、同一个真实合法方向，不强行续关。","",
          "|G278 因素|目标|波数|实际一进/二进花粮|守卫逐tick净损血累计|tick|","|---|---|---:|---|---:|---:|"])
        for key,r in follow["fixed"].items():
            a=measures(r)
            lines.append(f"|{keys[key]}|{r['phase']} / {r['goal']}|{len(r['waves'])}|{a['pay_I']}/{a['pay_II']}|{r['guard_hp_lost']}|{r['ticks']}|")
        lines.extend(["","|G134 分散一进|结局/剩血|箱金|常规寻宝作业数|占用攻击冷却总tick（可并行）|战斗tick|","|---|---|---:|---:|---:|---:|"])
        for r in follow["natural"]:
            lines.append(f"|{r['hunt']}|{r['outcome']} / {r['goal']}|{r['box_coin']}|{r['hunt_work']}|{r['hunt_cooldown_work']}|{r['duration_ticks']}|")
        lines.append(f"\n补充实战逐波 JSON（含实际手牌、点击成交、作业次数与冷却）：`{sup.resolve().relative_to(Path.cwd()).as_posix()}`。")
        bc=follow["goal_boundary"]
        lines.append(f"\n测试夹具模拟到达最后收获目标：收前{bc['before']}，报价{bc['preview']}，实际{bc['after']}，归档所见{bc['archived_food']}。代表关没有以收菜为终点，这不是实际G134关卡胜利证据。")
    lines.extend(["","## 复验与证据","",f"- 受控5组、自然{len(data['natural'])}组；{data['assertions']}项断言，失败 {len(data['failures'])}；实际收成与界面报价比对 {data['checked_crop_quotes']} 次。",f"- 完整逐次收支、实际选牌/付粮对象、操作与终点血量：`{src.resolve().relative_to(Path.cwd()).as_posix()}`。同目录 `actual-food-each-wave.csv` 可直接筛选。","- 复跑：设置独立输出目录与本机 Godot 路径，用 `run_s5_runtime.run('t10_r2_economy_test',extra=['--preview','--rework'])`。入口强制隔离参数，每次四个新目录。","- 未验证：真实玩家选牌偏好/整个300关经济、商店最终定价、正式钱包、跨设备与发行包。"])
    report.write_text("\n".join(lines)+"\n",encoding="utf-8")
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("source",type=Path);p.add_argument("report",type=Path);p.add_argument("--supplement",type=Path,default=None);a=p.parse_args();emit(a.source,a.report,a.supplement)

