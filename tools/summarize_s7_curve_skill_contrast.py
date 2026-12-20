from pathlib import Path
import json,csv
from statistics import median
from collections import Counter
r=Path('tmp/checks/campaign-curve-20261220')
case=r/'mechanism-active-skills';rows=[];witness={}
for k in [108,140,157,230,130,238]:
 name=f'G{k:03}'
 for arm in range(3):
  p=case/'raw'/f'{name}-C-{arm}.json';d=json.loads(p.read_text('utf8'))
  ref=json.loads((r/'baseline-v2/raw'/f'{name}-C-0.json').read_text('utf8'))
  if arm==0:
   diff=[f for f in ref if f!='compute_ms' and ref[f]!=d.get(f)];assert not diff,(name,diff);witness[name]='exact official base gameplay fields, except compute_ms'
  info=d['active_skill_comparison'];casts=info['actual_casts'];assert len(casts)==d['skill_casts']
  row=dict(stage=name,policy=info['policy'],phase=d['phase'],warehouse=d['hp'],objective=str(d['goal_hp']),leaks=d['leaks'],guard_deaths=d['guard_deaths'],guard_hp_lost=d['guard_hp_lost'],peak_fraction=round(d['peak_progress'],4),late_threat_ticks=d['danger_ticks'],combat_ticks=d['combat_ticks'],total_casts=len(casts),offensive_casts=sum(x['spell']=='whistle_focus'for x in casts),effective_hp_hits=sum(len(x['hostiles'])for x in casts),direct_enemy_hp_damage=sum(x['actual_hp_damage']for x in casts),direct_enemy_deaths=sum(x['actual_kills']for x in casts),direct_friendly_heal=sum(x['direct_friendly_healing']for x in casts),delayed_friendly_heal=sum(x['healed']for x in info['periodic_heals']),hostile_knockback_px=sum(x['push_px']for x in casts),grain_spent_on_skills=sum(x['food_before']-x['food_after']for x in casts),paid_guard_placements=d['operations'].get('place',0),remaining_grain=d['end_food'],first_wave_lineup=json.dumps(d['waves'][0]['lineup'],ensure_ascii=False),last_wave_lineup=json.dumps(d['waves'][-1]['lineup'],ensure_ascii=False))
  rows.append(row)
with (case/'six-stages-actual-skill-effect.csv').open('w',newline='',encoding='utf-8-sig') as f:
 w=csv.DictWriter(f,fieldnames=rows[0].keys());w.writeheader();w.writerows(rows)
(case/'same-source-paired.json').write_text(json.dumps({'verified_same_base':witness,'n':len(rows),'scope':'test-only causal sensitivity; alternative spending resulting from electing not to cast remains legal, not a pure mathematical damage subtraction','unchanged_source_suite':'s7_campaign_curve_audit.gd; C policy0 on all three arms'},indent=2),'utf8')
for k in [108,140,157,230,130,238]:
 a=[x for x in rows if x['stage']==f'G{k}'];print(k,[(x['objective'],x['guard_deaths'],x['total_casts'],x['direct_enemy_hp_damage'],x['direct_enemy_deaths'],x['combat_ticks'])for x in a])
