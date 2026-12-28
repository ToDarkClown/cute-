"""M12 native four partner growth and F1 wardrobe gallery."""
import argparse,os,shutil,time
from pathlib import Path
import play_m3,run_s5_runtime as rt
from m12_asset_guard import verify
from m12_v2_asset_guard import verify as verify_v2
def main():
 p=argparse.ArgumentParser(description="M12 角色成长与生活服装画册（隔离展示）")
 p.add_argument("--capture",action="store_true")
 p.add_argument("--m12-art-v1",action="store_true",help="Review V1 only; default shows the approved revision.")
 a=p.parse_args()
 verify()
 if not a.m12_art_v1:verify_v2()
 if not play_m3.idle():raise RuntimeError("已有Godot进程，未启动")
 rt.GODOT=next((str(x) for x in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if x and Path(x).is_file()),None)
 if not rt.GODOT:raise RuntimeError("Godot 4.7.2 not found")
 d=rt.ROOT/"tmp/checks"/("m12-forms-native-"+str(time.time_ns()));d.mkdir(parents=True)
 os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
 try:rt.run("m12_forms_gallery",visible=True,extra=(["--capture"] if a.capture else [])+(["--m12-art-v1"] if a.m12_art_v1 else []),timeout=150 if a.capture else 1500)
 finally:
  if not play_m3.idle():raise RuntimeError("Godot did not exit; no automatic restart")
 print(d)
if __name__=="__main__":main()
