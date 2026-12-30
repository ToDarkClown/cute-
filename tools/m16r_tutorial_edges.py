"""Optional M16R native edge: uses strictly verified prior disposable M15 banks and single-process lock."""
import argparse
import json
from pathlib import Path
import m15_player_qa as formal
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('case',choices=('begin','resume'));p.add_argument('--from-run');p.add_argument('--timeout',type=int,default=240);a=p.parse_args()
    if a.case=='resume':
        if not a.from_run:p.error('supply the basename printed by the successful begin run')
        old=formal.prior('resume',a.from_run)
        rec=json.loads((old[0]/'native.json').read_bytes())
        if not rec.get('complete') or 'mid_cold' not in rec.get('ready',{}):p.error('not a successful M16R G002 interruption')
    elif a.from_run:p.error('begin always starts in fresh empty QA directories')
    formal.SCRIPT='res://tests/m16r_course_edges.gd'
    raise SystemExit(formal.run('course' if a.case=='begin' else 'resume',a.from_run,a.timeout))
