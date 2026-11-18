"""Export S4 and bind every source and tested binary to a SHA-256 receipt."""
import json,os,subprocess
from pathlib import Path
from export_s3 import sources,sha,ROOT
from run_s4_runtime import GODOT
from check_assets import engine_errors
def main():
    native=ROOT/'tmp/s4_native';native.mkdir(parents=True,exist_ok=True);env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        p=ROOT/'tmp/s4_export'/key.lower();p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
    before=sources();result=subprocess.run([GODOT,'--headless','--path',str(ROOT/'game'),'--export-release','Windows S4',str(native/'GardenGuard.exe')],env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
    output=result.stdout+result.stderr;(ROOT/'tmp/s4_export.log').write_text(output,'utf8');fatal,_=engine_errors(output)
    assert result.returncode==0 and not fatal,output[-3000:]
    assert before==sources(),'source changed during export'
    receipt={'version':'GG1.2.0-s4','sources':before,'binaries':{n:sha(native/n) for n in ['GardenGuard.exe','GardenGuard.pck']}}
    (native/'export_receipt.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n','utf8');print('S4 export receipt saved.')
if __name__=='__main__':main()
