"""Collect M32 proof from actual reports (no launches). Missing records remain NOT TESTED."""
import argparse,json,re
from pathlib import Path
from play_m3_batch2 import ROWS
from run_s5_runtime import ROOT

def source(p):return "../../"+p.relative_to(ROOT).as_posix()
def short_link(p,label):return f"[{label}]({source(p)})"
def load(p):
    try:return json.loads(p.read_text(encoding="utf-8-sig"))
    except (OSError,UnicodeDecodeError,ValueError):return {}

def main():
    ap=argparse.ArgumentParser();ap.add_argument("--print",action="store_true",help="print Markdown instead of writing a workspace report")
    args=ap.parse_args();base=ROOT/"tmp"/"checks"
    galleries={};battles={}
    for p in sorted(base.glob("m32-*"),key=lambda p:p.stat().st_mtime_ns):
        if not re.fullmatch(r"m32-P\d\d-\d+",p.name):continue
        m=p.name.split("-")[1];native=p/"m32_play.json";normal=p/"m32_battle.json"
        if native.is_file():
            doc=load(native);ready=doc.get("ready",{})
            engine=p/"m32_play.engine.log"
            if engine.is_file() and any(line.startswith(("SCRIPT ERROR:","ERROR:")) for line in engine.read_text(encoding="utf8",errors="replace").splitlines()):
                doc.setdefault("failures",[]).append("Godot engine error")
            if ready.get("native") and ((p/"01-scene.png").is_file() or doc.get("failures")):
                galleries[(m,ready.get("size"),bool(ready.get("stress")))]=(native,doc)
        if normal.is_file():
            doc=load(normal)
            if doc.get("natural"):battles[m]=(normal,doc)
    page=["# M3 第二批 · 十二图实测与逐波证据索引","",
          "每个格只引用该样板独立隔离运行的实际产物。N 为正常经济，富粮满阵只看极端操作和显示，不计通关。窗口逐波截图是真实模型推进，不是逐帧实时录制；04-live 系列是真实时间。判定为自测与交叉复验，不代表玩家已验收。",
          "","|图 / 机制|正常经济 N 实测（仓血；V 胜，D 败）|原生 1280×720（自然）|人工满阵|额外窗口尺寸|","|---|---|---|---|---|"]
    notes=[];whole_runs=0;lost_runs=0;retry_runs=0;natural_wins=[];observed_views=[]
    for sample,(title,feat,waves) in ROWS.items():
        model=battles.get(sample)
        if model:
            p,d=model;arms=d.get("natural",[])
            whole_runs+=sum(a.get("phase") in ("victory","defeat") for a in arms);lost_runs+=sum(a.get("phase")=="defeat" for a in arms)
            retry_runs+=sum(a.get("retry",{}).get("phase")=="prep" for a in arms)
            if any(a.get("phase")=="victory" for a in arms):natural_wins.append(sample)
            armtext=", ".join(f"{x['policy']}:{ {'victory':'V','defeat':'D'}.get(x.get('phase'),'?')}{x.get('hp','?')} ({len(x.get('waves',[]))}波)" for x in arms)
            nat=short_link(p,armtext)
            if d.get("failures") or not d.get("complete"):nat+="（夹具未全过）"
            for a in arms:
                if a.get("policy")=="unattended":continue
                ws=a.get("waves",[]); rows=[]
                for w in ws:
                    rows.append(f"W{w['wave']} {w['grain0']}→{w['grain1']}粮/{len(w['guards'])}守卫/{w['hp1']}仓/{w['ticks']}tick")
                notes.append(f"- {sample} {a['policy']}："+ "；".join(rows)+"。")
        else:nat="未测"
        def window(size,stress):
            record=galleries.get((sample,size,stress))
            if not record:return "未测"
            p,d=record;errors=d.get("failures",[])
            if not d.get("complete") or errors:return short_link(p,"未通过")
            phase=next((i.get("phase") for i in d.get("steps",[]) if "postcards" in i),None)
            directory=p.parent
            parts=[short_link(p,f"{d.get('ready',{}).get('deployed','?')}人" if stress else "逐步记录")]
            for key,label in ([("03-artificial-full.png","满阵")] if stress else [("01-scene.png","全景"),("02-occupancy.png","占格"),("02-paths.png","路线")]):
                if (directory/key).is_file():parts.append(short_link(directory/key,label))
            timed=sorted(directory.glob("04-live-*.png"))
            if timed:parts.append(short_link(timed[0],f"{len(timed)}实动帧起点"))
            frames=sorted(directory.glob("06-W*.png"))
            if frames:parts.append(short_link(frames[0],f"{len(frames)}波记录起点"))
            special=sorted(directory.glob("08-W*.png"))
            if special:parts.append(short_link(special[0],f"{len(special)}份特殊机制帧起点"))
            if phase and (directory/"07-result.png").is_file():parts.append(short_link(directory/"07-result.png","胜利" if phase=="victory" else "失守"))
            return " / ".join(parts)
        refs=[]
        for (m,size,stress),(p,d) in galleries.items():
            if m==sample and size!="(1280, 720)":
                refs.append(short_link(p,str(size)+(" 压力" if stress else "")+(" 未通过" if d.get("failures") or not d.get("complete") else "")))
        if (record:=galleries.get((sample,"(1280, 720)",False))) and record[1].get("complete") and not record[1].get("failures"):observed_views.append(sample)
        page.append("| "+ " | ".join([sample+" "+title+" / "+feat,nat,window("(1280, 720)",False),window("(1280, 720)",True),"、".join(refs) or "未测"])+" |")
    page+=["","## 本机实际结果","",f"{len(observed_views)}/12 张有 1280 窗口全流程记录；{len(natural_wins)}/12 张有自然 N 模型通关。总计 {whole_runs} 场真实模型终局，其中 {lost_runs} 场失守，{retry_runs} 场已核验由真实失败重开。区域与机制受控专项另见总报告。","","## 每波自然粮 / 队伍 / 仓血 / 用时","",
           "spread＝收益与分区覆盖；forward＝前置和优先开地；sentry＝集火前哨入口；dualposts＝开局按两路分兵；unattended＝仅放一个边缘大嘴、不再扩军，用于失守对照。自然 N 不赠粮、不改敌血。各关的完整波队列、实际各类事件、分路、装备、路线进化、开箱耐久和特殊目标记录均可从表格打开。","",*notes]
    content="\n".join(page)+"\n"
    if args.print:print(content)
    else:
        out=ROOT/"design/garden-guard/主线地图重构-M3第二批-十二图实测证据索引.md"
        out.write_text(content,encoding="utf8");print(out)
if __name__=="__main__":main()
