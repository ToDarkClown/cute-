"""Summarize real queue/footpoint receipts; relaxed shortest-path bounds are NOT human wins."""
from collections import defaultdict
from functools import lru_cache
from itertools import product
from pathlib import Path
import csv
import json
import math

ROOT=Path(__file__).resolve().parents[1]
CHECKS=ROOT/"tmp/checks"
REPORT=ROOT/"design/garden-guard"/"主线地图重构-M3第二批-同口入场验证.md"

def last(mode):
    candidates=sorted(CHECKS.glob("m32-timing-"+mode+"-*/m32_timing_test.json"),key=lambda x:x.stat().st_mtime)
    return candidates[-1] if candidates else None

def lower_bound(cert):
    counts=tuple(cert["multiplicity"]);costs=cert["relaxed_pair_lower_bounds"];n=len(counts)
    # Held-Karp DP by enemy type multiplicity, not by individual IDs; origin
    # time, anchors and third-unit interactions are relaxed. Ergo a lower bound.
    if math.prod(x+1 for x in counts)*n>1500000:
        costs_min=sum(counts[u]*min(costs[u]) for u in range(n))-max(min(c) for c in costs)
        return costs_min,"loose"
    @lru_cache(None)
    def travel(counts,last):
        if not any(counts):return 0
        best=1000000000
        for i,num in enumerate(counts):
            if num:
                new=counts[:i]+(num-1,)+counts[i+1:]
                best=min(best,(0 if last==-1 else costs[last][i])+travel(new,i))
        return best
    return travel(counts,-1),"DP"

def ev(a):
    out=defaultdict(list)
    for w in a["waves"].values():
        at={}
        for tick,kind,actor,uid,phase,tgt in w["events"]:
            if kind!="enemy_skill_cue" or actor not in ["shell_thrower","chestnut_slinger"]:continue
            key=(actor,uid)
            if phase=="warn":at[key]=tick
            if phase=="flight" and key in at:out[actor].append(tick-at[key])
            if phase in ["cast","cancel"]:out[actor+"_"+phase].append(tick)
    return dict(out)

def main():
    f=last("model"); p=last("p-matrix"); real=last("p-real")
    assert f and p
    arms=json.loads(f.read_text("utf8"))["arms"]; matrix=json.loads(p.read_text("utf8"))["p_matrix"]
    msg=["# M3 第二批｜同口分批入场与拥挤验收","","**项目方反馈**：同一口多只怪同时出现、身体重叠；允许不同口同刻夹击，不能减怪、削画面、改移速或拖尾。本次只在隔离样板调度已确认的队列。旧首批菜单和正式主线保持原样。","","## 怎么复查","","- 首批模型新旧、自然粮：`python -B -X utf8 tools/check_m32_timing.py model`。指定 H/W5 的两条单列为人工进波，不算自然通关。","- 12 图三档：`.../check_m32_timing.py p-matrix` 核对每个实际队列；`p-real` 实测被标记的紧时间窗。","- S3/N W1 实窗：`python -B -X utf8 tools/check_m32_timing.py old` 或 `new`；另有 `fast`、`slow-render`。每次启动独立隔离，关窗不保存，不能多开 Godot。","","## 原因与修复","","同 tick 原始数据不全是错误：逻辑 lane 可能属于相同物理入口。S3/N W1 的 R2 与作者补怪经首波全部重映为西入口后，两个壳史莱姆同为 tick 0；另有 tick 15 两只。后台 20Hz 正确地在这些 tick 消费多行。单纯把 while 改为每帧生成一只，会破坏多入口同时进攻、低帧一致性，故未改。","","按出生格及共享道路分时钟，保留稳定源序、事件身份、怪物/奖励字段。普通行可以在局部调整先后；候选包括快前慢后，紧急时借别口未用的开场时间。对每个速度档和路径读取正式战斗实际脚点，预测前84逻辑像素（1.5格），在原波尾内正逆排。名义上保留约16–24像素，极限窗允许一瞬接触，专门检测连续4个20Hz tick低于0.6D。反攻先排再剔除选中窝点；伏击预警/中路生成和 pending 分裂不套队头。无改伤害、碰撞、速度或贴图偏移。","","## 首批回归：旧 → 新","","同口齐生/严重重叠都是实生数据。受阻、加减速、技能停步或分裂后受扰个体单列，不充作无外力首发；不代表整段路上不会自然追尾。D 是角色逻辑体宽估计，不是碰撞半径。","","|场景|实生只数|同口同刻对|首段持续严重对|严重重叠帧/百只|不同口同刻对|波尾/实战结果|","|---|---:|---:|---:|---:|---:|---|"]
    records=[]
    for i in range(0,len(arms),2):
        a,b=arms[i:i+2]
        def sums(r):
            ws=r["waves"].values();n=sum(len(w["spawn"]) for w in ws)
            return [n,sum(w["same_mouth"] for w in ws),sum(len(w["severe_pairs"]) for w in ws),round(100*sum(w["overlap_frames"] for w in ws)/max(1,n),1),sum(w["cross_mouth"] for w in ws)]
        sa,sb=sums(a),sums(b)
        tail="同一窗口"
        if "result" in a:tail=f"{a['result']} {a['total_ticks']} → {b['result']} {b['total_ticks']} tick"
        msg.append("|"+a["sample"]+" "+a["band"]+"|"+"|".join(f"{x}→{y}" for x,y in zip(sa,sb))+"|"+tail+"|")
        for arm in [a,b]:
            for wi,w in arm["waves"].items():
                records.append([arm["sample"],arm["band"],int(arm["retimed"]),int(wi)+1,len(w["spawn"]),w["same_mouth"],len(w["severe_pairs"]),w["overlap_frames"],w["external_frames"],w["gap_min"],w["gap_p10"],w["peak"],w["first_contact"],w["last_spawn"]])
    cs=f.parent/"per-wave.csv"
    with cs.open("w",encoding="utf-8-sig",newline="") as io:
        writer=csv.writer(io);writer.writerow(["sample","band","new","wave","born","same_gate_pairs","severe_pairs","severe_frames","controlled_close_frames","min_gap","p10_gap","peak","first_contact_tick","last_spawn_tick"]);writer.writerows(records)
    shell=ev(next(a for a in arms if a["sample"]=="S1" and a["retimed"]))
    msg+=["",f"远程：S1/N 混编果壳警报至出手 {sorted(set(shell.get('shell_thrower',[])))} tick；烤栗 {sorted(set(shell.get('chestnut_slinger',[])))} tick；实际施放/命中提示分别 {len(shell.get('shell_thrower_cast',[]))}/{len(shell.get('chestnut_slinger_cast',[]))} 次，果壳取消 {len(shell.get('shell_thrower_cancel',[]))} 次。原生灼烧状态与命中由正式技能处理；没观察到的打断不补记通过。","",f"**S3i 例外**：同一优先阵旧胜，新版第5波失守。因此新版少了第6波实战数据；不能宣称通关结果完全一致。此处不调难度。数据：`{f.relative_to(ROOT).as_posix()}`；逐波净距最小/P10、首接敌、实际末生、峰值等 `{cs.relative_to(ROOT).as_posix()}`。","","## 十二张样板与未通过窗口","",f"三档结构读数 {len(matrix['rows'])} 波，组成/末刻/同口同tick错误 {len(matrix['hard_errors'])}，无法建图 {len(matrix['config_rejected'])}。其中 {len(matrix['compressed_windows'])} 个窗口的预测净距不够（从首轮21个降下），这不是实际严重重叠次数。源：`{p.relative_to(ROOT).as_posix()}`。"]
    if real:
        d=json.loads(real.read_text("utf8"))["actual_front"];cases=d["cases"]
        msg+=["",f"对预测紧窗进行 {len(cases)} 个旧/新独立真实出生片段；人工进入对应波次，仅一名远置大嘴，不能当成通关。构建/启动异常 {d['errors']}。","","|样板/档/波|实际严重对旧→新|新同口齐生|原窗口 tick|新顺序仍冲突源行对|放宽锚点后所需最短窗下界|","|---|---:|---:|---:|---:|---:|"]
        for a,b in zip(cases[::2],cases[1::2]):
            if len(b["certificate"])!=1:continue
            c=b["certificate"][0];lb,method=lower_bound(c)
            msg.append(f"|{b['sample']}/{b['band']}/W{b['wave']}|{a['unforced_pairs']}→{b['unforced_pairs']}|{b['same_mouth']}|{c['end_bound']-c['start_bound']}|{len(c['conflict_source_pairs'])}|≥{lb} ({method})|")
        msg+=["","下界按该波真实种类数量、脚点速度及路型构造两两成本，用多重集最短路径求最优总间隔，忽略固定身份和第三者，只能作必要下界。表中下界超过原窗时，不能在既不改窗口也不改物理入口/数量/速度的情况下保证体距。完整证书含稳定序、怪种、实际触发与每个预测冲突源行对：`"+real.relative_to(ROOT).as_posix()+"`。"]
    else:msg+=["","紧窗的逐波实际身体间距尚未完成，不把预测当作验收。"]
    cands=sorted(CHECKS.glob("m32-timing-ranged-controls-*/s7_chestnut_combat_test.json"),key=lambda x:x.stat().st_mtime)
    if cands:
        ff=cands[-1];rr=json.loads(ff.read_text("utf8"));other=ff.parent/"s7_ranged_mole_test.json"
        msg+=["",f"既有正式战斗受控回归：烤栗警报、在途/灼烧、被拦截后造成持续伤害和打断等 {rr.get('assertions')} 断言，{len(rr.get('failures',[]))} 失败。"+"（同批远投/鼹鼠回归："+(str(json.loads(other.read_text("utf8")).get("assertions"))+" 断言，"+str(len(json.loads(other.read_text("utf8")).get("failures",[])))+" 失败" if other.exists() else "未产出")+"；详见原始记录，不冒称是自然波中触发。） `"+ff.parent.relative_to(ROOT).as_posix()+"`。"]
    if real:
        items=json.loads(real.read_text("utf8"))["actual_front"]["cases"]
        bad=[x for x in items if not x["old"] and x["unforced_pairs"]]
        counts=[sum(x["unforced_pairs"] for x in items if x["old"]==old) for old in [True,False]]
        frame_counts=[sum(x["unforced_frames"] for x in items if x["old"]==old) for old in [True,False]]
        msg+=["",f"同一组21个困难窗口（旧/新各一场）：源约束不动，严重重叠对 **{counts[0]}→{counts[1]}**，持续严重对帧 {frame_counts[0]}→{frame_counts[1]}。P11 六个锚点窗口和 P05/L 第3波归零。P05/N 末波26只须在104 tick内入场，去掉锚点后的最短间隔下界172 tick；实生从49对降到10对，仍不能签‘完全不拥挤’。P09仅 H 首波，12对→2对。若要全消，需下一轮在物理入口数量/原窗口/总量三者中至少放宽一项；本批没有改这些参数。"]
        controlled=sum(x["controlled_frames"] for x in items if not x["old"])
        msg+=["",f"分级：183波无同口同tick及延尾核对见上；首批已测无外力严重重叠为零。原21个高风险P窗口复测，仍有 {len(bad)} 个窗口出现无外力严重重叠，不能按‘全部消除’签收。另有 {controlled} 对帧出现在先前已受外力/技能停步的个体之间，单列不扣作齐生。"]
    msg+=["","## 画面证据与界限",""]
    for mode in ["old","new","fast","slow-render"]:
        candidates=sorted(CHECKS.glob("m32-timing-"+mode+"-*/m3_play.json"),key=lambda p:p.stat().st_mtime)
        if not candidates:msg.append(f"- {mode}：未取得实窗证据。");continue
        r=json.loads(candidates[-1].read_text("utf8"));fixture=r.get("ready",{}).get("entrance_footage",{})
        frames=fixture.get("frames",[]);samples=fixture.get("render_samples",[]);skip=max((c[2]-a[2] for a,c in zip(samples,samples[1:])),default=0);msg.append(f"- {mode}：{len(frames)} 张实窗全景 + 同帧1:1入口剪裁；相邻渲染采样最多跨 {skip} tick（包含取截图耗时，不是性能基准）；`{candidates[-1].parent.relative_to(ROOT).as_posix()}`。")
    msg+=["","实窗自审：S3 西口 tick42，旧图多只贴近同一脚点，修订后前后次序能分开，但美术轮廓和高密血条仍可交叠；没有承诺视觉零遮挡。模型的逻辑 tick 不等于屏幕帧；低帧时一个画面可以跨过多个逻辑 tick。真实阻挡、转弯汇流和射手停步仍能聚怪，未用视觉挪位遮掩。未测全300关、真人感受、其他机器或发行包。本模块不修改正式表/正式模型。",""]
    REPORT.write_text("\n".join(msg),encoding="utf-8")
    print(REPORT)
if __name__=="__main__":main()

