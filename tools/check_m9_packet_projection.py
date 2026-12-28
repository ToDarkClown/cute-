"""Read-only M67 base binder contract with M9 wave overlays. This is not an M9 game launch.
Can verify a future M9 runtime separately; never passes an actual model run off as a packet projection.
"""
import json,sys
from copy import deepcopy
from collections import Counter
from m67_effective import prepare
from m9_wave_production import OLD,OUT,DOC,sha,compact
def audit():
 result=Counter();failed=[];rows=[]
 for i in range(1,301):
  gid=f'G{i:03d}';base=json.loads((OLD/(gid+'.json')).read_bytes());p=json.loads((OUT/(gid+'.json')).read_bytes());c=deepcopy(base);c['wave']=p['wave']
  if p['special']:c['goal']['special']=p['special']
  try:
   bc,eff=prepare(c,'C');en=eff['native'];sp=eff['goal']['special'];assert eff['id']==gid==eff['m67']['identity'] and eff['profile']=='m67'
   assert en['wave_spawns']==[w['spawns'] for w in p['wave']['waves']]
   _,base_effective=prepare(base,'C');baseline=base_effective['native']
   assert all(en[a]==baseline[a] for a in ('free_cells','pad_cells','actors','treasure_cells','seals','entrances'))
   assert eff['trial_v5']['wave_counts']==[len(w['spawns']) for w in p['wave']['waves']]
   assert 'M9' not in eff.get('profile','M67').upper()
   if c['goal']['kind']=='boss':
    assert eff['trial_v4']['boss']['boss_wave']==len(p['wave']['waves'])-1 and sp['boss_wave']==eff['trial_v4']['boss']['boss_wave'] and eff['m67']['boss_pattern']
   if c['goal']['kind']=='counterraid':assert len(en['counterraid'])==2 and all(r['wave']==2 and r['count']==2 for r in en['counterraid'])
   if c['goal']['kind']=='escort':assert len(eff['trial_v4']['escort']['wave_plan'])==len(p['wave']['waves']) and en['ambushes']==p['special']['ambushes']
   assert bc['scene']==base['scene'] and bc['route']==base['route']
   rows.append(dict(gid=gid,waves=len(en['wave_spawns']),signature=eff['effective_id'],scope='M67 projection with M9 data, not final M9 runtime/QA'));result['passed']+=1
  except Exception as err:
   failed.append((gid,type(err).__name__,str(err)));result['failed']+=1
 doc=dict(schema='m9.base-projection-readback/1',scope='Python M67 base binder exercised on M9 wave overlays. Not the final M9 growth, engine, actual play or QA run.',totals=dict(result),failures=failed,levels=rows)
 if '--record' in sys.argv:(DOC/'m9-m67-base-projection-offline.json').write_bytes(compact(doc))
 print(dict(result),'failures',failed[:6]);return bool(failed)
if __name__=='__main__':raise SystemExit(audit())

