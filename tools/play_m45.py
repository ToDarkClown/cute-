"""Open one explicitly frozen or Trial v4 derived Q candidate. All sessions isolated."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import time

from m45_contract import BRIEFS, frozen_index, verify as verify_candidate
import play_m3
import play_m3_batch2 as batch
import run_s5_runtime as rt

FROZEN=rt.ROOT/"game/tests/m45_frozen"
DERIVED=rt.ROOT/"game/tests/m45_derived"
REVIEW=rt.ROOT/"tmp/checks/m45-reviewed"
IDS=set(BRIEFS)
DERIVED_FILES={"Q18-A-LONG":"Q18-A-long.json"}

def checked_file(parent, name):
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,120}\.json",name):
        raise ValueError("候选名含非法字符")
    p=parent/name
    if not p.is_file() or p.resolve().parent!=parent.resolve() or p.is_symlink():
        raise ValueError(f"没有可信的冻结候选：{name}")
    if p.stat().st_size>4*1024*1024:raise ValueError("候选超过4 MiB")
    return p

def choose(a):
    if a.candidate_file:
        p=Path(a.candidate_file)
        if not p.is_absolute():p=rt.ROOT/p
        if p.parent.resolve()!=REVIEW.resolve() or REVIEW.resolve()!=rt.ROOT.resolve()/"tmp/checks/m45-reviewed":
            raise ValueError("仅允许审核器导出到 tmp/checks/m45-reviewed 的单个 JSON")
        return checked_file(REVIEW,p.name)
    idx=frozen_index(FROZEN)
    available={q:info for q,info in idx["briefs"].items() if q in BRIEFS}
    if a.sample:
        key=a.sample.upper()
    else:
        print("当前选择 "+("V4" if a.v4 else "V5")+"；可输入 V5 或 V4 加空格与图号切换。")
        print("M4/M5 V5 隔离试玩 · 输入 Q18-A 等编号（默认加长护送） · 输入 V4 Q18-A 或 Q18-A-SHORT 对照原短路；V4 Q18-A-LONG 看旧长路")
        for q,info in sorted(available.items()):
            b=BRIEFS[q]
            print(f"  {q}   {b['title']}   {b['goal_kind']}    推荐 {info['recommended']}")
        if not available:raise ValueError("暂无已冻结地图")
        key=input("选图（原怪潮默认；可输入 Q14-C EXP 等试验怪潮；回车首图）：").strip().upper() or next(iter(sorted(available)))
        if key.endswith(" EXP1") or key.endswith(" EXP2"):
            a.q14_exp_history=int(key[-1]);a.wave_variant="exp";key=key[:-5].strip()
        elif key.endswith(" EXP"):a.wave_variant="exp";key=key[:-4].strip()
        elif key.endswith(" ORIG"):a.wave_variant="orig";key=key[:-5].strip()
        elif getattr(a,"_menu_return",False):a.wave_variant="orig"
    if key.startswith("V4 "):
        a.v4=True;key=key[3:].strip()
    elif key.startswith("V5 "):
        a.v4=False;key=key[3:].strip()
    if key=="Q18-A-SHORT":a.v4=True;key="Q18-A"
    if key in DERIVED_FILES:
        return checked_file(DERIVED,DERIVED_FILES[key])
    if key in available:key=available[key]["recommended"]
    if not re.fullmatch(r"Q[0-9]{2,}-[ABC]",key) or key.split("-",1)[0] not in available or key not in idx["files"]:raise ValueError("未知冻结版本")
    return checked_file(FROZEN,idx["files"][key])

def resolve_profile(a)->str:
    if a.original_range:return "original"
    if a.legacy_90_range:return "legacy_90"
    if a.range_only:return "range_only_60"
    return "trial_v4"

def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("sample",nargs="?",type=str.upper)
    p.add_argument("--candidate-file")
    p.add_argument("--v4",action="store_true",help="完整 V4 行为、几何、粮食、体量及奖励对照")
    g=p.add_mutually_exclusive_group()
    g.add_argument("--build",action="store_true")
    g.add_argument("--battle",action="store_true")
    g.add_argument("--check",choices=["world","field","gate","hunt","waves","tour","dense","guard-fx","guard-size","large-treasure","special","batch3","pressure18","pressure24"])
    rg=p.add_mutually_exclusive_group()
    rg.add_argument("--original-range",action="store_true",help="100%% 原版射程 + v3.1 规则对照")
    rg.add_argument("--legacy-90-range",action="store_true",help="交接前 90%% 射程 + v3.1 规则对照")
    rg.add_argument("--range-only",action="store_true",help="仅应用新 60%% 对敌射程，保留旧封禁/旧首领/旧七站对照")
    p.add_argument("--legacy-boss",action="store_true",help="在 Trial v4 下保留旧首领血量与移速做 A/B 对照")
    p.add_argument("--legacy-escort",action="store_true",help="在 Trial v4 下保留旧七站护送做 A/B 对照")
    p.add_argument("--wave-variant",choices=["orig","exp"],default="orig",help="选择原怪潮(orig)或差异化试验怪潮(exp)")
    p.add_argument("--q14-exp-history",type=int,choices=[1,2],help="Q14-C专用：复看V5旧版13远程压力样板（两版都真实失守）")
    p.add_argument("--roster-trial",action="store_true",help="在 --battle 下运行八守卫全分支阵容试验")
    p.add_argument("--field-evolution",action="store_true")
    p.add_argument("--outpost-policy",action="store_true",help="Q25正常粮保全前哨专项，仅测试")
    p.add_argument("--qualify",action="store_true",help="在--build/--battle同时实测所有皮肤、逐波真实无扰入场")
    a=p.parse_args(argv)
    while True:
        src=choose(a); data=src.read_bytes(); doc=json.loads(data)
        if doc.get("qid") not in BRIEFS or not all(isinstance(doc.get(x),dict) for x in ("route","scene","wave","brief","goal","report","seeds")):raise ValueError("不是M45冻结候选")
        if src.parent.resolve()!=DERIVED.resolve():
            verify_candidate(doc)
        # Older dimension-specific switches keep their archived V4 meaning.
        use_v5=not (a.v4 or a.original_range or a.legacy_90_range or a.range_only or a.legacy_boss or a.legacy_escort)
        profile="trial_v5" if use_v5 else resolve_profile(a)
        if a.q14_exp_history:
            if not use_v5 or doc["id"]!="Q14-C":raise ValueError("Q14旧实验回放仅限V5 Q14-C")
            a.wave_variant="exp"
        if a.outpost_policy and (not a.battle or doc["qid"]!="Q25"):
            raise ValueError("--outpost-policy 仅与 Q25 --battle 一起使用")
        if not play_m3.idle():raise RuntimeError("已有 Godot 实例，未新开窗口。")
        rt.GODOT=next((str(x) for x in (rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
        if not rt.GODOT:raise RuntimeError("未找到Godot，请设置GODOT_BIN")
        evidence=rt.ROOT/"tmp/checks"/f"m45-{doc['qid']}-{time.time_ns()}"
        evidence.mkdir()
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(evidence)
        script="m45_battle" if a.build or a.battle else "m45_play"
        extra=batch.FLAGSET+["--m32-opt","--m32-timing","--m3-wave-floor","--scenery=B2","--seed=13402","--qa-size","1280x720","--candidate-sha="+hashlib.sha256(data).hexdigest()]
        from m45_trial_v4 import write_trial_snapshot
        if use_v5:
            from m45_live_v5 import write_play_packet
            if a.q14_exp_history==1:from m45_trial_v5 import write_play_packet
            elif a.q14_exp_history==2:from m45_q14_wave_r2 import write_play_packet
            doc,_,candidate_sha,effective_sha=write_play_packet(doc,evidence,wave_variant=a.wave_variant)
            extra[-1]="--candidate-sha="+candidate_sha
            extra.extend(["--m45-v5","--effective-sha="+effective_sha])
        else:
            (evidence/"candidate.json").write_bytes(data)
            extra.append("--effective-sha="+write_trial_snapshot(doc,evidence,profile=profile,legacy_boss=a.legacy_boss,legacy_escort=a.legacy_escort,wave_variant=a.wave_variant))
        if profile=="original":extra.append("--original-range")
        elif profile=="legacy_90":extra.append("--legacy-90-range")
        if a.range_only:extra.append("--range-only")
        if a.legacy_boss:extra.append("--legacy-boss")
        if a.legacy_escort:extra.append("--legacy-escort")
        if a.wave_variant!="orig":extra.append("--wave-variant="+a.wave_variant)
        if a.roster_trial:extra.append("--roster-trial")
        if a.build:extra.append("--build")
        if a.qualify:extra.append("--qualify")
        if a.outpost_policy:extra.append("--outpost-policy")
        if a.check:extra+=["--probe","--check="+a.check]
        if a.field_evolution:extra.append("--m3c-field-evolution")
        print(f"{doc['qid']} · {doc['id']} · {doc['candidate_id']} · {profile}/wave={a.wave_variant} · B2/M3-C/15 · 仅本次隔离用户；证据 {evidence}",flush=True)
        try:rt.run(script,visible=script=="m45_play",extra=extra,timeout=210 if a.check or a.battle or a.build else 1500)
        finally:
            if not play_m3.idle():raise RuntimeError("进程未退出，未继续")
        out=json.loads((evidence/(script+".json")).read_bytes())
        if a.build or a.check or a.battle:
            if not out.get("complete") or out.get("failures"):raise ValueError("未通过，见本次报告")
        if not a.candidate_file and out.get("ready",{}).get("next_sample")=="MENU":a.sample=None;a._menu_return=True;a.q14_exp_history=None;continue
        break
if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m45')

if __name__=="__main__":main()
