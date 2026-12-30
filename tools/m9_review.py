"""Read-only audit projection. Never attaches historical M67 QA to the M9 runtime."""
from pathlib import Path
import json
from m67_review import ROOT,FROZEN,candidate_row,ref,checked_path
from m9_effective import WAVES,prepare
from m67_qa_build import model_build

def _read(p):return json.loads(p.read_bytes())

def matching_receipts(g,signature,profile,early_dual):
    checks=ROOT/"tmp/checks"
    root=(checks/"m67-qa").resolve()
    current=model_build("tests/m9_qa_runner.gd")
    found=[];seen=set();stale=0
    for p in checks.glob("m9-*/index.json"):
        try: index=_read(p)
        except (ValueError,OSError):continue
        if index.get("schema")!="m9.qa-index/1":continue
        for f in index.get("folders",[]):
            path=Path(f).resolve()
            if path.parent!=root or path.name in seen or not path.name.startswith("m9-batch-"):continue
            seen.add(path.name)
            receipt=path/"m9_qa_runner.json"
            try:
                model=_read(path/"model-build.json")
                content=_read(receipt)
            except (ValueError,OSError):continue
            if content.get("schema")!="m9.qa-engine/1" or not content.get("complete"):continue
            for row in content.get("results",[]):
                if row.get("level")!=g or row.get("profile")!=profile or row.get("early_dual")!=early_dual:continue
                if row.get("effective_id")!=signature or model.get("start")!=current or model.get("finish")!=current:
                    stale+=1;continue
                result=row.get("result",{})
                found.append({"fixture":row.get("policy"),"kind":"normal_model" if result else "qualification_or_load","technical_pass":row.get("technical_pass"),"outcome":result.get("outcome"),"hp":result.get("hp"),"e1_first_wave":result.get("e1_first_wave"),"e2_first_wave":result.get("e2_first_wave"),"e2_completed_battle_waves":row.get("e2_completed_battle_waves"),"gate_failures":row.get("gate_failures",[]),"receipt":receipt.relative_to(ROOT).as_posix()})
    return {"matching":found,"historical_mismatched":stale,"scope":"AI model outcomes only; no player win-rate or human QA implication"}

def item(g,profile="C",early_dual=False):
    ref(g)
    if profile not in ("A","C","D") or type(early_dual) is not bool:raise ValueError("Unknown M9 arm")
    old=_read(checked_path(FROZEN,g+".json"))
    c,e=prepare(old,profile,early_dual=early_dual)
    return {"schema":"m9.reviewer/1","data":c,"candidate":candidate_row(c),"profile":profile,"early_dual":early_dual,
            "old_wave_count":len(old["wave"]["waves"]),"effective_id":e["effective_id"],"native":e["native"],"m9":e["m9"],
            "receipts":matching_receipts(g,e["effective_id"],profile,early_dual),
            "command":"python -B -X utf8 tools/play_m9.py --legacy-test "+g+" --profile "+profile+(" --early-dual" if early_dual else ""),
            "scope":"Frozen M9 comparison only; historical M67 review decisions remain independent."}
