"""Optional formal, serial campaign sweep: one bounded batch per invocation, no saves or game export."""
import argparse, json, os, sys
from pathlib import Path
import check_s7_ranged_schedule as qa
import plan_s7_ranged_pressure as a
from run_s5_runtime import run
from run_s7_3a_campaign import revision

ROOT=qa.EVID/'sweep'
WIDTH=12
def frozen():
    root=ROOT/'catalog'
    rows=a.levels(a.load(a.WORLD))
    econ=a.load(a.GAME/'data/economy_v3.json')['campaign']
    manifest={'levels':[],'progression_payouts':[]}
    ids=[]
    for row in rows:
        id=row['id'];ids.append(id);src=a.disk(row['path']);level=a.load(src)
        name=id.lower()+'.json'
        reward=econ.get(id,level.get('economy',{}))
        manifest['levels'].append({'id':id,'path':name,'candidate_prior_income_after_g100':0})
        manifest['progression_payouts'].append(reward['first']+reward.get('chapter_end',0))
        if not root.exists():root.mkdir(parents=True,exist_ok=True)
        data=src.read_bytes()
        target=root/name
        if target.exists() and target.read_bytes()!=data:raise SystemExit(id+': stale partial sweep, do not combine it with the new version')
        if not target.exists():target.write_bytes(data)
    stamp={'world':a.digest(a.WORLD.read_bytes()),'combat':revision()}
    sp=root/'version.json'
    if sp.exists() and a.load(sp)!=stamp:raise SystemExit('Combat/catalog version changed; old reports cannot be combined with this run.')
    sp.write_bytes(a.dump(stamp));(root/'manifest.json').write_bytes(a.dump(manifest))
    return root,ids

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('batch',type=int,help='Batch from 1 through 25, e.g. 1=G001-012, 25=G289-300')
    parser.add_argument('--alternate',action='store_true',help='Only retry losses from this batch with an alternate normal-growth roster.')
    args=parser.parse_args()
    if not 1<=args.batch<=25:parser.error('expected 1..25')
    # Ensure the accepted active schedule and all historical hashes agree before starting.
    qa.audit_installed()
    folder,ids=frozen()
    batch=ids[(args.batch-1)*WIDTH:args.batch*WIDTH]
    prefix=f'part-{args.batch:02}'
    policies='mixed_story'
    if args.alternate:
        old=a.load(ROOT/prefix/'s7_3b_campaign_gate.json')
        if not old.get('complete') or old.get('failures'):raise SystemExit('Baseline missing or invalid.')
        batch=[x['level'] for x in old['traces'] if x['outcome']!='victory']
        prefix+='-alternate';policies='mixed_front_support,mixed_focus_control,mixed_boss'
        if not batch:print('No loss to retry.');return
    target=ROOT/prefix
    qa.guard()
    os.environ['GARDEN_GUARD_REPORT_DIR']=str(target)
    run('s7_3b_campaign_gate',extra=[str(folder),','.join(batch),'C',policies,'--first-win','--formal-catalog','--sequential-growth','--natural-seed'],timeout=160)
    qa.guard()
    result=a.load(target/'s7_3b_campaign_gate.json')
    wins={t['level'] for t in result['traces'] if t['outcome']=='victory'}
    print(prefix,'wins',len(wins),'/',len(batch),'losses',sorted(set(batch)-wins))

if __name__=='__main__':main()

