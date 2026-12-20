"""Confirm the exact promoted level through the real player menu, not a campaign override."""
from pathlib import Path
import argparse,json,os
from run_s7_campaign_curve_audit import ROOT,PROJECT,sha,check_empty
from run_s5_runtime import run
from studio_guard import desktop_lock
def main():
    p=argparse.ArgumentParser();p.add_argument('--ids',required=True);p.add_argument('--label',required=True);args=p.parse_args()
    w=json.loads((PROJECT/'data/campaign_s7/world.json').read_text('utf-8-sig'))
    index={e['id']:e for r in w['regions'] for c in r['chapters'] for e in c['levels']}
    rows=[]
    for id in args.ids.split(','):
        path=PROJECT/index[id]['path'][6:];rows.append({'id':id,'path':str(path),'sha':sha(path)})
    out=ROOT/'tmp/checks/campaign-curve-20261220'/args.label;out.mkdir(parents=True,exist_ok=True);inp=out/'player-entry-input.json'
    inp.write_text(json.dumps(rows,ensure_ascii=False),encoding='utf8');os.environ['GARDEN_GUARD_REPORT_DIR']=str(out)
    with desktop_lock():
        check_empty();run('s7_curve_player_entry_smoke',extra=[str(inp)],timeout=90);check_empty()
if __name__=='__main__':main()
