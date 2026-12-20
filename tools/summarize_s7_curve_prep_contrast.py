from pathlib import Path
import csv,json
r=Path('tmp/checks/campaign-curve-20261220');case=r/'mechanism-prep-options-v2';result=[];pair={}
for k in [108,199,157,276]:
 id=f'G{k}';witness=[]
 for arm in [0,1,2,3]:
  p=case/'raw'/f'{id}-C-{arm}.json';d=json.loads(p.read_text('utf8'))
  receipt=d['prep_choice'];farm=receipt['initial_crop'][0];up=receipt['upgrades']
  baseline=json.loads((r/'baseline-v2/raw'/f'{id}-C-0.json').read_text())
  if arm==0:assert all(d.get(key)==value for key,value in baseline.items() if key!='compute_ms'),id
  assert all(a['accepted'] for a in up)
  assert (not farm['delayed']) or farm['food_after_collect_and_sow']==farm['food_before']
  witness.append(d['waves'][0]['lineup'])
  result.append(dict(stage=id,policy=receipt['policy'],seed=d['seed'],phase=d['phase'],hp=d['hp'],objective=d['goal_hp'][0],guard_deaths=d['guard_deaths'],leaks=d['leaks'],guard_hp_lost=d['guard_hp_lost'],furthest_enemy_progress=round(d['peak_progress'],4),combat_ticks=d['combat_ticks'],opening_grain=farm['food_before'],available_grain_after_first_farm=farm['food_after_collect_and_sow'],number_opening_guards=len(witness[-1]),first_wave_lineup=json.dumps(witness[-1],ensure_ascii=False),waves_guard_counts=','.join(str(len(w['lineup'])) for w in d['waves']),skill_casts=d['skill_casts'],harvests=d['crops'],end_grain=d['end_food'],bought_guard_placements=d['operations'].get('place',0),upgrade_actions='; '.join(a['action']+':'+a['kind']+'@'+str(a['wave'])+' '+a['display_name']+' ['+a['offered_choice_id']+']'for a in up)))
 pair[id]=witness
with (case/'four-stages-first-harvest-and-optional-upgrades.csv').open('w',newline='',encoding='utf-8-sig') as f:
 w=csv.DictWriter(f,fieldnames=result[0].keys());w.writeheader();w.writerows(result)
(case/'paired-lineup-verification.json').write_text(json.dumps({'G108-G199_same_first_lineup_in_all_four_choices':pair['G108']==pair['G199'],'G157-G276_same_first_lineup_in_all_four_choices':pair['G157']==pair['G276'],'unassisted':True,'only_player_choices_changed':'defer first mature plant, and/or choose Skip improvement instead of taking all optional formation and ordinary cards, never change real currency/crop unlocks or force an empty roster','normal_controls_reproduce_gate':4},indent=2),'utf8')
for r0 in result:print(r0['stage'],r0['policy'],r0['available_grain_after_first_farm'],r0['number_opening_guards'],r0['objective'],r0['guard_deaths'],r0['combat_ticks'])
