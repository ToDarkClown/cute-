"""Static subset of S5CampaignCatalog.validate for edited encounters. Actual Catalog.validate still required."""
from copy import deepcopy
from collections import Counter
from probe_s7_campaign_cadence import WEIGHT
ELITE_TYPES={'slime','armadillo','shell_slime','roller','sprout_slime'}
def errors(z):
    problems=[];n=int(z['id'][1:])
    for w in z['waves']:
        ss=w['spawns'];wid=w['wave'];el=[s for s in ss if s.get('elite')]
        if len(el)>1:problems.append((wid,'more than one elite'))
        if n<30 and el:problems.append((wid,'introduces elite before G030'))
        if len(ss)>80 or len(ss)+2*sum(s['enemy']=='sprout_slime'for s in ss)>56:problems.append((wid,'wave count'))
        if ss[0]['at_tick']!=0 or list(s['at_tick']for s in ss)!=sorted(s['at_tick']for s in ss):problems.append((wid,'queue order'))
        for s in ss:
            if s.get('elite')and s['enemy']not in ELITE_TYPES:problems.append((wid,'illegal elite actor '+s['enemy']))
            if s['enemy']=='chestnut_slinger'and n<21:problems.append((wid,'early chestnut'))
            if s['enemy']=='shell_thrower' or s.get('throw_damage')is not None or s.get('throw_armor')is not None:
                if s['enemy']!='shell_thrower' or s.get('elite')or not(1<=s.get('throw_damage',0)<=40 and 0<=s.get('throw_armor',0)<=50):problems.append((wid,'invalid throw damage/actor'))
    return problems
def normalized(base,z,changes):
    z=deepcopy(z);changes=deepcopy(changes);delta=0
    for old,w in zip(base['waves'],z['waves'],strict=True):
        elites=[s for s in w['spawns']if s.get('elite')];wid=w['wave']
        orig={(s['lane'],s['at_tick'],s['enemy'])for s in old['spawns']if s.get('elite')}
        legal=[s for s in elites if s['enemy']in ELITE_TYPES and int(z['id'][1:])>=30]
        keep=max(legal,key=lambda s:((s['lane'],s['at_tick'],s['enemy'])in orig,WEIGHT[s['enemy']],-s['at_tick']),default=None)
        for s in elites:
            if s is keep:continue
            assert(s['lane'],s['at_tick'],s['enemy'])not in orig,'do not silently remove an existing formal elite'
            s.pop('elite');loss=.6*WEIGHT.get(s['enemy'],2);delta-=loss
            z['threat_budget'][wid-1]=round(z['threat_budget'][wid-1]-loss,3)
            if 'resolved_threat'in w:w['resolved_threat']=round(w['resolved_threat']-loss,3)
            matches=[c for c in changes if c.get('wave')==wid and isinstance(c.get('new'),dict) and tuple(c['new'].get(k)for k in ('lane','at_tick','enemy'))==tuple(s[k]for k in ('lane','at_tick','enemy'))]
            assert len(matches)==1,('cannot audit elite edit',z['id'],s,matches)
            matches[0]['new'].pop('elite',None)
    changes=[c for c in changes if c.get('kind') in('cohort_transfer','cohort_member')or c.get('old')!=c.get('new')]
    assert not errors(z),(z['id'],errors(z))
    return z,changes,delta
