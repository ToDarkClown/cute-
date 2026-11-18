"""Real Godot rejects incorrect underground sources, slices, and timings in a copied project."""
import json,shutil
from pathlib import Path
from check_s4 import S4Checker
from run_s4_runtime import ROOT,GODOT
def main():
    root=ROOT/'tmp/s4_engine_fault_fixture';root.mkdir(parents=True,exist_ok=True)
    for folder in ['game','research/garden-guard','research/brown-bunny','research/shared-assets/fonts','design/garden-guard']:
        shutil.copytree(ROOT/folder,root/folder,dirs_exist_ok=True,ignore=shutil.ignore_patterns('.godot','*.pdf','validation','__pycache__'))
    (root/'tools/tests').mkdir(parents=True,exist_ok=True)
    for p in (ROOT/'tools').glob('*.json'):shutil.copyfile(p,root/'tools'/p.name)
    for p in (ROOT/'tools/tests').glob('*_runtime_fixture.zip'):shutil.copyfile(p,root/'tools/tests'/p.name)
    shutil.copyfile(ROOT/'tools/check_godot_assets.gd',root/'tools/check_godot_assets.gd')
    result=S4Checker(root).run(True,GODOT);assert result['ok'],json.dumps(result,ensure_ascii=False)
    assert result['stages']['godot']['animations']==61 and result['stages']['godot']['frames']==197
    p=root/'game/assets/animations/garden_guard/s4/burrow_mole.tres';original=p.read_text('utf8')
    cases={'underground wrong source':original.replace('/burrow.png','/idle.png'),'underground wrong slice':original.replace('128, 128)','128, 64)',1),'underground wrong speed':original.replace('"speed": 6.0','"speed": 99.0',1)}
    for name,broken in cases.items():
        assert broken!=original;p.write_text(broken,'utf8');r=S4Checker(root).run(True,GODOT);assert not r['ok'] and any(e['code']=='godot_resource' for e in r['errors']),(name,r);print('PASS: rejected '+name,flush=True)
    p.write_text(original,'utf8');print('PASS: accepted 61 clips/197 frames before injecting three faults',flush=True)
if __name__=='__main__':main()
