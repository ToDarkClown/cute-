"""Export immutable, tested S5 source bytes and bind runtime hashes."""
import opentracks_release as music
import json,os,subprocess
from export_s3 import ROOT,sources,sha
from run_s5_runtime import GODOT
from check_assets import engine_errors
def runtime_binaries(folder, snapshot):
 names=['GardenGuard.exe','GardenGuard.pck']
 if 'native/windows/typing_capture.dll' in snapshot:
  names.append('typing_capture.dll')
 return {name:sha(folder/name) for name in names}
def main():
 native=ROOT/'tmp/s5_native';native.mkdir(parents=True,exist_ok=True);env=dict(os.environ)
 for key in ['APPDATA','LOCALAPPDATA']:
  p=ROOT/'tmp/s5_export'/key.lower();p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
 music.require_inputs()
 before=sources();r=subprocess.run([GODOT,'--headless','--path',str(ROOT/'game'),'--export-release','Windows S5',str(native/'GardenGuard.exe')],env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=240)
 out=r.stdout+r.stderr;(ROOT/'tmp/s5_export.log').write_text(out,'utf8');fatal,_=engine_errors(out);assert r.returncode==0 and not fatal,out[-4000:];assert before==sources(),'Source changed during export'
 music.check_pack(native/'GardenGuard.pck')
 receipt={'version':'GG1.3.0-s5','sources':before,'binaries':runtime_binaries(native,before)}
 (native/'export_receipt.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n','utf8');print('S5 runtime exported with exact source and binary hashes.')
if __name__=='__main__':main()
