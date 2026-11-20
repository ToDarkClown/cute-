"""Run actual frozen S4 in a separate project and separate saves; no manual play."""
import argparse,json,os,subprocess,time,zipfile
from pathlib import Path
from run_s5_runtime import ROOT,GODOT
from check_assets import engine_errors
def main(views_only=False):
 root=ROOT/'tmp'/('frozen_s4_'+str(time.time_ns()));game=root/'game';game.mkdir(parents=True)
 with zipfile.ZipFile(ROOT/'tools/tests/s4_runtime_fixture.zip') as z:
  assert z.testzip() is None
  for name in z.namelist():assert not name.startswith('/') and '..' not in Path(name).parts
  z.extractall(game)
 env=dict(os.environ)
 for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
  p=root/key.lower();p.mkdir();env[key]=str(p)
 def execute(cmd,name,timeout=600):
  r=subprocess.run(cmd,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout);out=r.stdout+r.stderr;(root/(name+'.log')).write_text(out,'utf8');fatal,_=engine_errors(out);assert not r.returncode and not fatal,(name,out[-4000:])
 execute([GODOT,'--headless','--path',str(game),'--editor','--import'],'import')
 receipts=[]
 report_dir=Path(os.environ.get('GARDEN_GUARD_REPORT_DIR') or ROOT/'tmp/checks');report_dir.mkdir(parents=True,exist_ok=True)
 if views_only:
  for name in ['s4_model_test','s4_campaign_test']:
   d=json.loads((ROOT/'tmp/checks'/('frozen_'+name+'.json')).read_text('utf8'));assert not d['failures'];receipts.append({'suite':name,'assertions':d['assertions']})
 for name in (['s4_app_test','s4_bugfix_test'] if views_only else ['s4_model_test','s4_campaign_test','s4_app_test','s4_bugfix_test']):
  report=report_dir/('frozen_'+name+'.json');report.unlink(missing_ok=True)
  execute([GODOT]+(['--headless'] if name in ['s4_model_test','s4_campaign_test'] else [])+['--path',str(game),'--script','res://tests/'+name+'.gd','--',str(report)],name)
  d=json.loads(report.read_text('utf8'));assert not d['failures'],d['failures'];receipts.append({'suite':name,'assertions':d['assertions']});print(name,d['assertions'],'passed',flush=True)
 p=(report_dir if os.environ.get('GARDEN_GUARD_REPORT_DIR') else ROOT/'design/garden-guard/validation')/'s5_frozen_s4_checks.json';p.write_text(json.dumps(receipts,indent=2)+'\n','utf8')
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--views-only',action='store_true');a=p.parse_args();main(a.views_only)
