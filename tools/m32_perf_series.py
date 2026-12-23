"""Bounded series. Each run uses its own Godot process and isolation; first error stops."""
import argparse,subprocess,sys,json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
# Deliberately rotate queue and optimization order between rounds; alternate roster too.
ORDER={1:"ABDC",2:"CDAB",3:"BDCA"}
def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument("round",type=int,choices=[1,2,3]);p.add_argument("--rosters",nargs="+",choices=["18","24","17","low"],default=["18","24"])
 p.add_argument("--cells",default="ABCD");a=p.parse_args()
 for i,cell in enumerate(ORDER[a.round]):
  if cell not in a.cells:continue
  for roster in (a.rosters[::-1] if (i+a.round)%2 else a.rosters):
   matches=sorted((ROOT/"tmp/checks").glob(f"m32-perf-{cell}{roster}-r{a.round}-*/late-pressure.json"))
   if any(json.loads(f.read_text("utf8")).get("measurement_version")==2 and (f.parent/"m3_play.json").is_file() and json.loads((f.parent/"m3_play.json").read_text("utf8")).get("complete") and not json.loads((f.parent/"m3_play.json").read_text("utf8")).get("failures") for f in matches):continue
   subprocess.run([sys.executable,"-B","-X","utf8",str(ROOT/"tools/m32_perf_run.py"),roster,cell,str(a.round)],check=True)
if __name__=="__main__":main()
