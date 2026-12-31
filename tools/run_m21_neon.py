"""M21 visible six-scene neon comparators: M20 formal default host, never real accounts."""
import argparse, json, os, sys, uuid
from pathlib import Path
import run_s5_runtime as runtime
from run_m20_battle import idle
from m20_source_gate import verify_live
def main():
 a=argparse.ArgumentParser();a.add_argument('arms',nargs='+',choices=['before','after','cross']);args=a.parse_args()
 for arm in args.arms:
  if not idle():raise RuntimeError('Godot is open: no launch')
  if 'GODOT_BIN' not in os.environ and Path('D:/godot/Godot_v4.7.2-stable_win64_console.exe').is_file():runtime.GODOT='D:/godot/Godot_v4.7.2-stable_win64_console.exe'
  out=runtime.ROOT/'design/garden-guard/m21/evidence/neon'/('native-'+arm+'-'+uuid.uuid4().hex[:8]);out.mkdir(parents=True)
  old=dict(os.environ)
  try:
   for key in list(os.environ):
    if key.startswith(('GG_M','M8_','M9_','M10_','M11_','M12_','M13_','M14_','M15_','M67_','M45_','GARDEN_GUARD_REPORT')):os.environ.pop(key)
   os.environ['GARDEN_GUARD_REPORT_DIR']=str(out);print(out,flush=True)
   runtime.run('m21_neon_probe',True,(arm,),165)
  finally:
   os.environ.clear();os.environ.update(old)
   if not idle():raise RuntimeError('Godot did not exit: stop')
  d=json.loads((out/'m21_neon_probe.json').read_bytes())
  assert d['complete'] and not d['failures']
  assert verify_live(d['opening']['source_witness'])
  if arm=='cross':
   assert verify_live(d['probe']['provenance']) and {r['mode'] for r in d['probe']['cross']}=={'pet','garden'}
   (out/'verified.json').write_text(json.dumps({'formal_native_source_checks':2,'scope':'isolated real purchase, try-on, own child windows','exit_confirmed':True,'screenshots':len(list(out.glob('*.png')))},indent=2),'utf-8');continue
  assert len(d['probe']['zones'])==6
  idx=json.loads((runtime.ROOT/'game/data/m14/index.json').read_bytes())['maps']
  assert {idx[row['gid']]['region'] for row in d['probe']['zones']}=={'spring','summer','autumn','forest','snow','ancient'}
  for row in d['probe']['zones']:assert verify_live(row['source']) and len(row['actual'])==8
  (out/'verified.json').write_text(json.dumps({'formal_native_source_checks':7,'wardrobe_cases':48,'snapshots':len(list(out.glob('*.png'))),'assertions':len(d['checks']),'exit_confirmed':True,'scope':'developer-run controlled wardrobe, not owner or independent QA'},indent=2),encoding='utf-8')
if __name__=='__main__':main()

