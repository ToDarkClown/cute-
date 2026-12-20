"""Observe shipped escort warning ticks and real picker; optional non-focusing GPU capture; never use production saves."""
import os,json,argparse
from pathlib import Path
from run_s7_campaign_curve_audit import ROOT,PROJECT,sha,check_empty
from studio_guard import desktop_lock
from run_s5_runtime import run
from s7_curve_shadow_gate import require_catalog_for_shadow
r=ROOT/'tmp/checks/campaign-curve-20261220'
def main():
 p=argparse.ArgumentParser()
 p.add_argument('--group');p.add_argument('--label',required=True);p.add_argument('--ids',required=True);p.add_argument('--lineup',required=True);p.add_argument('--pixels',action='store_true');a=p.parse_args()
 project=(r/a.group/'project') if a.group else PROJECT
 world=json.loads((project/'data/campaign_s7/world.json').read_text('utf-8-sig'))
 entries={e['id']:e for region in world['regions'] for c in region['chapters'] for e in c['levels']}
 ids=a.ids.split(',');files={k:project/entries[k]['path'][6:] for k in ids}
 require_catalog_for_shadow(project,ids,files,r,PROJECT)
 out=r/a.label;out.mkdir(exist_ok=True);data=[]
 for k in ids:
  f=files[k];q=r/a.lineup/'raw'/f'{k}-A-0.json'
  if not q.is_file():q=r/a.lineup/'raw'/f'{k}-C-0.json'
  assert json.loads(q.read_text('utf-8-sig'))['level_sha']==sha(f)
  data.append(dict(id=k,sha=sha(f),path=str(f),lineup=str(q),out=str(out)))
 inp=out/'input.json';inp.write_text(json.dumps(data,ensure_ascii=False,indent=2),'utf8');os.environ['GARDEN_GUARD_REPORT_DIR']=str(out)
 check_empty()
 if a.pixels:run('s7_curve_escort_warning_entry',visible=True,extra=[str(inp)],project=project,timeout=90)
 else:
  with desktop_lock():
   check_empty();run('s7_curve_escort_warning_entry',extra=[str(inp)],project=project,timeout=90)
 check_empty()
if __name__=='__main__':main()
