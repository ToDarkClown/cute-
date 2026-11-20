"""S3 frozen full model/campaign/native-view evidence owned by S5, not old reports."""
import json,os,subprocess,time,zipfile
from pathlib import Path
from run_s5_runtime import ROOT,GODOT
from check_assets import engine_errors
def main():
 root=ROOT/'tmp'/('s5_frozen_s3_'+str(time.time_ns()));game=root/'game';game.mkdir(parents=True)
 with zipfile.ZipFile(ROOT/'tools/tests/s3_runtime_fixture.zip') as z:
  assert z.testzip() is None
  for name in z.namelist():assert not name.startswith('/') and '..' not in Path(name).parts
  z.extractall(game)
 env=dict(os.environ)
 for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
  p=root/key.lower();p.mkdir();env[key]=str(p)
 def execute(cmd,name):
  with (root/(name+'.log')).open('w',encoding='utf8') as log:r=subprocess.run(cmd,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=600)
  out=(root/(name+'.log')).read_text('utf8');fatal,_=engine_errors(out);assert not r.returncode and not fatal,(name,out[-3000:])
 execute([GODOT,'--headless','--path',str(game),'--editor','--import'],'import');receipts=[]
 report_dir=Path(os.environ.get('GARDEN_GUARD_REPORT_DIR') or ROOT/'tmp/checks');report_dir.mkdir(parents=True,exist_ok=True)
 for name,headless in [('s3_model',True),('s3_campaign',True),('s3_app',False)]:
  report=report_dir/('s5_frozen_'+name+'.json');report.unlink(missing_ok=True)
  execute([GODOT,'--path',str(game),'--script','res://tests/'+name+'_test.gd']+(['--headless'] if headless else [])+['--']+([str(report)] if headless else ['--preview','--report',str(report)]),name)
  d=json.loads(report.read_text('utf8'));assert not d['failures'];receipts.append({'suite':name,'assertions':d['assertions']});print(name,d['assertions'],'passed',flush=True)
 (report_dir if os.environ.get('GARDEN_GUARD_REPORT_DIR') else ROOT/'design/garden-guard/validation').joinpath('s5_frozen_s3_checks.json').write_text(json.dumps(receipts,indent=2)+'\n','utf8')
if __name__=='__main__':main()
