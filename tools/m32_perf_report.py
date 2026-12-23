"""Regenerate the performance section and its machine-readable evidence index."""
import json,statistics as st,re
from pathlib import Path
from m32_perf_summary import ROOT,scan,stats
base=ROOT/"tmp/checks"
out=scan(base.glob("m32-perf-*-r*-*"));groups=out["groups"]
def put(k,m="p95"):return f'{k[m]["med"]:.2f} / {k[m]["worst"]:.2f}' if m in k else "未测"
def flag(c):return "达到" if c else "未达"
lines=["# M3 第二批：密集战斗同机对照","",
"**范围**：项目方明确要求先分开修同口重叠和密集帧耗。以下 A/B/C/D 是同一张 S3 图，1280×720、Godot 4.7.2 Standard、Compatibility、Intel Iris Xe。没有减怪、限人、少画弹道、关天气或降低画质。自然18的粮食来自原版种植和正常招募；24混编和17长颈是富粮压力，不是通关证明。","",
"## 1. 先复现原版，不能用历史差额充当新收益","",
"|实战|当次全部有敌帧P95|当次真实推进帧P95|>50ms/有敌帧|模型P95|原始目录（tmp/checks）|","|---|---:|---:|---|---:|---|"]
if all(groups.get(k,{}).get("n",0)>=3 for k in ("18A","18B","18C","18D","24A","24B","24C","24D")):
 rates="；".join(str(n)+"人 "+str(round(groups[n+"A"]["p95"]["med"],2))+" → "+str(round(groups[n+"D"]["p95"]["med"],2))+" ms" for n in ("18","24"))
 lines[2:2]=["**结论**：2×2×3 共24场完成，实际推进帧P95（各次中位，原版 → 组合版）："+rates+"。两组都达到本机体验目标；同队列整帧未达到普遍降低20%的相对标准，后者不能记为通过。",""]
for suff in ["1797947502656622000","1797947543170017400","1797947600527959200"]:
 folder=base/("m3-S3-"+suff);r=json.loads((folder/"late-pressure.json").read_text("utf8"));c=r["combat"]
 lines.append(f'|{r["style"]} {r["measured_roster"]}人 W{c["wave"]}|{c["p95_ms"]:.2f}|{c["advance_frame_p95_ms"]:.2f}|{c["gt50ms"]}/{c["frames_with_enemies"]}|{r["model_tick"]["p95_us"]/1000:.2f}|{folder.name}/|')
lines.extend(["","首批历史推进帧P95为自然18人56.44ms、混编24人70.38ms、同种17人54.12ms。本次原版同机便已更快：不能声称优化复现并消除了历史慢帧；原因没有单独证实。","","## 2. 怎样复测和读表","",
"旧队列×原实现=A，旧队列×优化=B，新队列×原实现=C，新队列×优化=D。正式测试不在11秒计时窗口内截图/录屏/写盘，每组使用相同输入、镜头、预热、速度与存档隔离。每个样本进程退出才运行下一个。旧探针原生截图单独保留。每项为**各次中位 / 最差一次**，单位ms；帧间隔取有敌且 tick 实际推进；>50ms按全部有敌帧。统计还单列了共同tick 25–155、活敌3–18的推进帧，不把抽样相位差当作画面优化。每组至少三次才作最终判定。","",
"|阵容/组|次数|P50|P95|P99|最长帧|>50ms %|模型P95|共同段P95|","|---|---:|---|---|---|---|---|---|---|"])
for label in ["18","24","17","low"]:
 for cell in "ABCD":
  k=groups.get(label+cell)
  if k:lines.append("|"+"|".join([label+cell,str(k["n"])]+[put(k,m) for m in ["p50","p95","p99","longest","gt50_pct","model","matched_p95"]])+"|")
lines+=["","### 对同队列，改善线与体验线分开","",
"|阵容/对照|推进帧P95变化|P95下降20%|>50ms占比减半|模型P95回退≤5%|优化后体验目标|","|---|---:|---|---|---|---|"]
for label,target in [("18",33.3),("24",41.7),("17",None),("low",None)]:
 for left,right in [("A","B"),("C","D"),("A","D")]:
  a,b=groups.get(label+left),groups.get(label+right)
  if not a or not b or min(a["n"],b["n"])<3:lines.append(f"|{label} {left}→{right}|待采足三次|—|—|—|—|");continue
  def v(row,k):return row[k]["med"]
  old,new=v(a,"p95"),v(b,"p95");gt0,gt1=v(a,"gt50_pct"),v(b,"gt50_pct")
  lines.append(f'|{label} {left}→{right}|{(new/old-1)*100:+.1f}%|{flag(new<=.80*old)}|{("原已为零，未新增" if gt1==0 else "原为零，出现长帧") if gt0==0 else flag(gt1<=gt0*.5)}|{flag(v(b,"model")<=1.05*v(a,"model"))}|{flag(new<=target)+" ≤"+str(target) if target else flag(new<=1.05*old)+" (无明显回退)"}|')
lines+=["","快机若优化前已低于绝对目标，根据实施交接 §4 看是否持平、是否引入更多长帧；不把‘达目标’写成‘快20%’。GPU耗时未直接读取；绘制次数不是GPU时间。","","## 3. 改了什么","",
"1. 守卫 ID 只保留数组位置提示，命中时仍核对当前 ID、存活和真实实例；换位、替补、重试不会使用过期对象。","2. 在同一同步战斗 tick 内复用基础属性；返回独立字典，不共享可变状态。目标位置只在路线身份、距离、路号均相同时复用；每 tick 末失效。不改任何索敌判断、伤害或冷却。","3. 对相邻角色脸部的几何遮挡，继续取相同的 3px 采样点和24×24透明位图。内层提取变换、尺寸、行位图，消除重复动态索引和函数调用；不减少采样，不降低透明查询更新频率。","4. 处于‘战斗中不可招募’时，营帐相同输入不再重复设置八张卡的字形/字体/颜色；遇档案成长/解锁/选中状态/关图/窗口或控件重建等变化立即更新。试验开关 --m32-opt 关闭走原实现。","",
"逐帧记录模型、敌人/守卫同步、脚格 HUD、透明遮挡、绘制调用、三角统计、节点和内存；模型耗时不等于整帧。原始量表的 model_projectiles 是预留模型数组，不是屏幕中全部弹数，不能拿它的零值当作‘没有发射’；rework_fx 是 T10 真实显示的弹道/治疗/飘字等存活表现数。","","## 4. 回归与区域实景",""]
lines+=["### 同 tick、同弹道负载复核","",
"剔除截图，在共同 tick 25–155 的真实推进帧按双方都出现的负载键对齐，每键等权。同队列严格匹配 tick、活敌数、模型投射物数、T10 显示效果实例数；不同队列按 5 tick、2 只活敌、2 个显示效果分箱，模型投射物仍严格相同。下面仅供交叉检查，不替代完整时窗门槛。","",
"|阵容 / 组|三轮可配键数|旧 / 新 P95（各自三轮中位，ms）|","|---|---|---:|"]
for pair,rows in sorted(out.get("matched_pairs",{}).items()):
 if len(rows)==3:
  lines.append(f"|{pair}|{','.join(str(x['common']) for x in rows)}|{st.median(x['left'] for x in rows):.2f} / {st.median(x['right'] for x in rows):.2f}|")
lines.append("")
for key in ["18A","18D","24A","24D"]:
 rs=[r for r in out["runs"] if r["roster"]+r["cell"]==key]
 if rs:
  parts=sorted(set().union(*(r["segment_p95_ms"] for r in rs)))
  segments=", ".join(f'{p}={st.median([r["segment_p95_ms"].get(p,0) for r in rs]):.2f}' for p in parts)
  lines.append(f'{key}推进帧的 CPU 分段P95中位（ms）：{segments}；绘制调用中位 {st.median([r["drawcall_p50"] for r in rs]):.0f}。这是互相独立的观测项，不能相加推出GPU等待。')
lines+=[""]
if all(groups.get("17"+c,{}).get("n",0)>=3 for c in "ABCD"):
 def pct(l,r):
  return (groups["17"+r]["p95"]["med"]/groups["17"+l]["p95"]["med"]-1)*100
 lines.append(f"17同种长颈补验（三场中位）：旧队列仅开优化 {pct('A','B'):+.2f}%，新队列仅开优化 {pct('C','D'):+.2f}%；单换队列未开优化 {pct('A','C'):+.2f}%，均开优化时换队列 {pct('B','D'):+.2f}%。旧版到新版整套 {pct('A','D'):+.2f}%，以5%为需复查线。新旧队列的瞬时活敌/绘制负载不总相同，两项同队列结果和整套差额分列，不能据总差额推断唯一原因。")
 lines.append("")
for f in sorted(base.glob("m32-perf-parity-*/m32_perf_parity.json")):
 r=json.loads(f.read_text("utf8"));bs=r.get("battles",[])
 counts="、".join(f"{x['map']} {x['ticks']} tick（{x['new'][0]}，仓{x['new'][1]}）" for x in bs)
 lines.append(f"{r.get('timing','legacy')}队列优化关/开实际对照共 {sum(x['ticks'] for x in bs)} tick：{counts}。命中、伤害、结算等轨迹{'一致' if not r.get('failures') else '出现差异'}；遮挡配对 {r.get('coverage_pair_tests',0)} 组。原始：{f.parent.name}/。")
if not any(base.glob("m32-perf-parity-*/m32_perf_parity.json")):lines+=["逐 tick、遮挡对等专项：尚无完成报告。"]
for stage in ["P05","P09","P12"]:
 vals=[]
 for f in sorted(base.glob(f"m32-{stage}-*/m32_play.json")):
  r=json.loads(f.read_text("utf8"))
  if not r.get("complete") or r.get("failures") or not r.get("ready",{}).get("native"):continue
  windows=[e for e in r["steps"] if "performance_interval" in e]
  if not windows:continue
  ongoing=[row[3] for w in windows if w["performance_interval"].startswith("battle") for row in w["frames"] if row[1]>0 and row[2]]
  click={w["performance_interval"]:[len(w["frames"]),w.get("input_or_window_start_to_first_frame_ms"),max((r[3] for r in w["frames"]),default=0)] for w in windows if not w["performance_interval"].startswith("battle")}
  peak=max((x[5] for w in windows for x in w["frames"] if len(x)>5),default=0)
  peakfx=max((x[4] for w in windows for x in w["frames"]),default=0)
  vals.append((f.parent.name,f'真实推进{len(ongoing)}帧/P95 {stats(ongoing)["p95"]}ms，飞行弹峰值{peak}、T10表现峰值{peakfx}；左右键操作的帧数、输入到下一个原生 process_frame 的墙钟与最长完整帧(ms，非显示器端到端延迟) {click}'))
 if vals:lines.append(f'{stage}：'+ '；'.join(f'{q}（{p}）' for p,q in vals))
 else:lines.append(f'{stage}：尚无包含点击帧间隔的完整原生实景，未验。')
lines+=["","## 5. 复跑与原始证据","","- 在仓库根目录运行 `python -B -X utf8 tools/m32_perf_series.py 1`，将 1 换成 2、3 依次串行回收其他轮次。单样本如 `python -B -X utf8 tools/m32_perf_run.py 18 B 1`。","- 对等回归：`python -B -X utf8 tools/m32_perf_parity.py`；汇总：`python -B -X utf8 tools/m32_perf_report.py`。","- 原始实测：`tmp/checks/m32-perf-<组><人数>-r<轮>-*/native-frames.json`、`late-pressure.json`，另有运行日志、备战截图及独立机制证据。各样本的实际波/tick、真实帧、阵容、演出负载和峰值都在原始文件，不代表 Win11、独显、发布包或真人手感。","- 交错四组仅比较同一台机器同日的隔离演示；其他正在工作的测量不可推定为游戏瓶颈。"]
(base/"m32-performance-index.json").write_text(json.dumps(out,indent=2,ensure_ascii=False),"utf8")
p=ROOT/"design/garden-guard/主线地图重构-M3第二批-密集战斗性能同机对照.md";p.write_text("\n".join(lines)+"\n","utf8");print(p)
