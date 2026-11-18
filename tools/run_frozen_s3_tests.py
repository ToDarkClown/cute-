"""Run complete actual S3 from the pre-S4 archive; no references to active S4 rules."""
import json,os,shutil,subprocess,zipfile
from pathlib import Path
from run_s4_runtime import ROOT,GODOT
from check_assets import engine_errors
def main():
    root=ROOT/'tmp/frozen_s3_regression';game=root/'game';game.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(ROOT/'tools/tests/s3_runtime_fixture.zip') as z:
        assert z.testzip() is None
        for name in z.namelist():
            assert not name.startswith('/') and '..' not in Path(name).parts
        z.extractall(game)
    env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
        p=root/key.lower();p.mkdir(exist_ok=True);env[key]=str(p)
    def execute(cmd,name,timeout=300):
        p=subprocess.run(cmd,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout);output=p.stdout+p.stderr;(root/(name+'.log')).write_text(output,'utf8');fatal,_=engine_errors(output)
        assert not p.returncode and not fatal,(name,output[-3000:])
    execute([GODOT,'--headless','--path',str(game),'--editor','--import'],'import')
    receipts=[]
    for name,headless in [('s3_model',True),('s3_campaign',True),('s3_app',False)]:
        report=ROOT/'tmp/checks'/('frozen_'+name+'.json');report.unlink(missing_ok=True)
        cmd=[GODOT,'--path',str(game),'--script','res://tests/'+name+'_test.gd']+(['--headless'] if headless else [])+['--']+([str(report)] if headless else ['--preview','--report',str(report)])
        execute(cmd,name);data=json.loads(report.read_text('utf8'));assert not data['failures'],data['failures'];receipts.append({'suite':name,'assertions':data['assertions']});print(name,data['assertions'],'passed',flush=True)
    (ROOT/'design/garden-guard/validation/s4_frozen_s3_checks.json').write_text(json.dumps(receipts,indent=2)+'\n','utf8')
if __name__=='__main__':main()
