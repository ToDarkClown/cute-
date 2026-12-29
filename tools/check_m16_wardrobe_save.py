"""Three *separate* formal save processes for the M16 wardrobe policy.
Run only in a scheduled test slot. Every case gets four new disposable dirs.
Copy only the bank bytes generated and verified earlier by this same run.
Never touches a personal save or writes a synthetic purchase into gameplay QA.
"""
import hashlib
import json
import os
from pathlib import Path
import shutil
import uuid

import play_m14 as launcher
from studio_guard import desktop_lock, native_engine, run_guarded
from check_assets import engine_errors

ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/'game'
BASE=ROOT/'tmp/checks'

def hash_(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def bank_hashes(directory):
    return {name:hash_(launcher.clean(directory/name)) for name in ("state.a","state.b") if (directory/name).is_file()}

def detail(record, name):
    rows=[item["detail"] for item in record["cases"] if item["case"]==name and item["ok"]]
    if len(rows)!=1:raise RuntimeError("missing dedicated receipt: "+name)
    return rows[0]

def run():
    if not launcher.idle():raise RuntimeError("游戏进程仍在运行，放弃此次测试。")
    home=launcher.clean(BASE/("m16-wardrobe-cold-"+uuid.uuid4().hex))
    home.mkdir()
    source=None
    receipts=[]
    saved_profile=None
    for stage in ("seed","upgrade","reopen"):
        case=home/stage
        case.mkdir()
        env=launcher.isolated(case)
        for key in list(env):
            if key.startswith(("GG_M15_","GG_M14_","GG_M16_")):env.pop(key)
        folder=launcher.clean(Path(env["APPDATA"])/"GardenGuard/players/slot-main")
        first={}
        if source is not None:
            previous,wanted=source
            if bank_hashes(previous)!=wanted:raise RuntimeError("preceding bank hash changed")
            folder.mkdir(parents=True)
            for name in wanted:
                shutil.copyfile(launcher.clean(previous/name),launcher.clean(folder/name))
            first=bank_hashes(folder)
            if first!=wanted:raise RuntimeError("new independent test sandbox has altered bank bytes")
        receipt=case/"result.json"
        log=case/"engine.log"
        cmd=[native_engine(launcher.engine()),"--headless","--accessibility","disabled","--path",str(GAME),"--script","res://tests/m14_save_probe.gd","--",str(receipt),"wardrobe-"+stage,"--test-user","--m15-formal-qa"]
        if stage!="seed":cmd.append("--m16-wardrobe")
        with desktop_lock():
            if not launcher.idle():raise RuntimeError("Godot is busy; do not open another instance")
            code=run_guarded(cmd,env=env,logfile=log,timeout=45,cwd=GAME)
        if not launcher.idle():raise RuntimeError("test Godot did not exit; do not continue")
        if not receipt.is_file():raise RuntimeError("missing receipt: "+str(log))
        v=json.loads(receipt.read_bytes())
        errors,notes=engine_errors(log.read_text("utf8",errors="replace"))
        if code!=0 or not v["done"] or v["failures"] or errors:raise RuntimeError(str({"code":code,"errors":errors,"receipt":v,"case":str(case)}))
        if Path(v["root"]).resolve()!=folder.resolve():raise RuntimeError("wrong isolated formal bank")
        actual=bank_hashes(folder)
        if not actual:raise RuntimeError("missing actual bank")
        if stage=="seed":
            saved_profile=detail(v,"seed paid history and both legitimate outfits")
        elif stage=="upgrade":
            before=saved_profile;after=detail(v,"profile for cold equivalence")
            price=detail(v,"real new ear cuff transaction takes single exact debit")
            if after["coins"]!=before["coins"]-price or after["cosmetics"]["owned"]!=before["cosmetics"]["owned"]+["m16_folded_leaf_cuff"]:
                raise RuntimeError("old wallet receipt or ownership differs")
            saved_profile=after
        else:
            if detail(v,"profile for cold equivalence")!=saved_profile or actual!=first:
                raise RuntimeError("cold read changed complete profile/account bank")
        receipts.append({"phase":stage,"actual_pid":v["native_pid"],"bank_hashes_before":first,"bank_hashes_after":actual,"dirs":{k:env[k] for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")},"receipt":v,"notes":notes})
        source=(folder,actual)
    (home/"summary.json").write_text(json.dumps({"scope":"synthetic legacy purchase then M16 real debit and independent cold restart; NOT natural G004 play","cases":receipts},ensure_ascii=False,indent=2),"utf8")
    print(home)
if __name__=="__main__":run()
