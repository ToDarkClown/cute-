"""Narrow Q/A for individually reviewed real-game visible ambush edits. Doesn't alter gameplay or the numeric scoring rule."""
from pathlib import Path
import hashlib,json
EXPECT={'G128':[(2,84,'wind_hare',0,.437),(4,84,'wind_hare',0,.9)],'G242':[(2,78,'wind_hare',0,.445),(3,78,'slime',0,.69)],
        'G269':[(3,78,'slime',2,.68),(3,117,'shell_slime',2,.705)]}
def paired_response(root,k,sha):
    if k not in EXPECT:return False
    path=root/('phase2-g128-station-response' if k=='G128' else 'phase2-escort-response')/'raw';f=[path/f'{k}-C-{i}.json'for i in (0,1)]
    if not all(x.is_file()for x in f):return False
    a,b=[json.loads(x.read_bytes()) for x in f]
    if any(x['level_sha']!=sha or x['error'] or x['assist'] or x['phase']!='victory' or x['goal']!='escort' for x in(a,b)):return False
    if any(a[key]!=b[key] for key in ('seed','growth','goal_hp_max','initial_food','legal_roster','team_cap','equipped')):return False
    ac=a.get('ambush_counter',{});bc=b.get('ambush_counter',{})
    if ac.get('responded')is not False or bc.get('responded')is not True or not bc.get('public_actions'):return False
    return b['goal_hp'][0]-a['goal_hp'][0] >= (2 if k in ('G128','G242') else 1)
def same_hunters_or_checked_ambush(root,id,sha,before,after,wave,original,candidate):
    keys=('boss','ambush_progress','cart_hunter','counterraid_group')
    mark=lambda lst:sorted([s for s in lst if any(k in s for k in keys)],key=repr)
    if mark(original)==mark(candidate):return True
    if id not in EXPECT or before.get('goal')!='escort' or not paired_response(root,id,sha):return False
    if before['mechanics']!=after['mechanics'] or before['recipe']!=after['recipe'] or len(original)!=len(candidate):return False
    # Only add the exact known marker on already-flagged hunters; fixed 60-tick native cue.
    expected={(t,a,l,p)for w,t,a,l,p in EXPECT[id]if w==wave}
    actual=set()
    for a,b in zip(original,candidate,strict=True):
        if a==b:continue
        if 'ambush_progress'in a or not a.get('cart_hunter')or a['at_tick']<60 or set(b)!=set(a)|{'ambush_progress'}:return False
        if any(a[k]!=b[k]for k in a):return False
        actual.add((a['at_tick'],a['enemy'],a['lane'],b['ambush_progress']))
    return actual==expected
