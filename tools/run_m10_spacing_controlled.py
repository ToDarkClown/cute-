"""Caller: root-coordinated only, one isolated native process at a time.
python -B -X utf8 tools/run_m10_spacing_controlled.py --old-spacing
python -B -X utf8 tools/run_m10_spacing_controlled.py
"""
import argparse,os,shutil,time
from pathlib import Path
import run_m67_qa as qa
import m10_effective
from m67_qa_build import model_build
from check_assets import engine_errors
def main():
 p=argparse.ArgumentParser();p.add_argument('--old-spacing',action='store_true');a=p.parse_args()
 if not qa.play_m3.idle():raise RuntimeError("Godot already active")
 d=qa.ROOT/'tmp/checks'/('m67-m10-spacing-controlled-'+str(time.time_ns()));d.mkdir(parents=True)
 c,e,cs,es=m10_effective.write_packet('G143',d,'C',old_spacing=a.old_spacing)
 script='m10_spacing_controlled'
 start=model_build("tests/"+script+".gd")
 os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
 qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
 if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
 try:
  qa.rt.run(script,extra=qa.FLAGS+['--m8','--m9','--m10','--m10-spacing-probe','--candidate-sha='+cs,'--effective-sha='+es]+(['--m10-old-spacing'] if a.old_spacing else []),timeout=120)
 finally:
  end=model_build("tests/"+script+".gd");qa.write(d/"model-build.json",{"start":start,"finish":end})
  if start!=end or not qa.play_m3.idle():raise RuntimeError("changed source or non-exiting process")
 result=qa.read(d/(script+'.json'))
 assert not result['failures'],result['failures']
 assert not engine_errors((d/(script+'.engine.log')).read_text('utf8',errors='replace'))[0]
 for r in result['runs']:
  print(r['mode'],r['spacing'],r['push_observed'],r['pending'],[(x['severe_pair_frames'],x['episodes_8_ticks'],x['peak_severe_run']) for x in r['receipt']['waves'].values()])
 print(d)
if __name__=='__main__':main()

