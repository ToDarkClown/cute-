"""Godot must reject S5 life identity, frame slices, timing, and looping faults."""
import json,shutil,time
from pathlib import Path
from check_s5 import S5Checker
from run_s5_runtime import ROOT,GODOT
from cute_ui_assets import ARCHIVE,POLICY,read_json
def main():
 root=ROOT/'tmp'/('s5_engine_fault_'+str(time.time_ns()));root.mkdir()
 for folder in ['game','research/garden-guard','research/brown-bunny','research/shared-assets/fonts','design/garden-guard']:
  shutil.copytree(ROOT/folder,root/folder,ignore=shutil.ignore_patterns('.godot','*.pdf','validation','__pycache__'))
 (root/'tools/tests').mkdir(parents=True)
 for p in (ROOT/'tools').glob('*.json'):shutil.copyfile(p,root/'tools'/p.name)
 journal_sources=[ARCHIVE+'02-ui-kit/ui-kit-manifest.json']
 journal_sources.extend(row['source'] for row in read_json(ROOT/POLICY)['assets'].values())
 for rel in journal_sources:
  dest=root/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,dest)
 for p in (ROOT/'tools/tests').glob('*_runtime_fixture.zip'):shutil.copyfile(p,root/'tools/tests'/p.name)
 shutil.copyfile(ROOT/'tools/check_godot_assets.gd',root/'tools/check_godot_assets.gd')
 extension=json.loads((ROOT/'tools/policy_garden_guard_s5_shop.json').read_text('utf8'))
 for rel in extension['evidence']:
  dest=root/rel
  if dest.exists():continue
  dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,dest)
 good=S5Checker(root).run(True,GODOT);assert good['ok'],json.dumps(good,ensure_ascii=False)
 inspected=good['stages']['godot']
 assert (inspected['animations'],inspected['frames'])==(331,1190)
 print('PASS: 331 clips / 1190 frames, including both thrower looks',flush=True)
 p=root/'game/assets/animations/garden_guard/s5/life/claude.tres';original=p.read_text('utf8')
 cases={'life wrong actor':original.replace('/life/claude/idle.png','/life/deepseek/idle.png'),'life wrong slice':original.replace('128, 128)','128, 64)',1),'life wrong fps':original.replace('"speed": 4.0','"speed": 99.0',1),'life wrong loop':original.replace('"loop": true','"loop": false',1)}
 for name,broken in cases.items():
  assert broken!=original;p.write_text(broken,'utf8');r=S5Checker(root).run(True,GODOT);assert not r['ok'] and any(e['code']=='godot_resource' for e in r['errors']),(name,r);print('PASS: rejected '+name,flush=True)
 p.write_text(original,'utf8')
 (ROOT/'design/garden-guard/validation/s5_engine_fault_checks.json').write_text(json.dumps({'ok':True,'baseline_animations':191,'baseline_frames':689,'accepted_animations':inspected['animations'],'accepted_frames':inspected['frames'],'rejected':list(cases)},indent=2)+'\n','utf8')
if __name__=='__main__':main()
