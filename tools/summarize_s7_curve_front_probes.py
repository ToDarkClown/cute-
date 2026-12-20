from pathlib import Path
import json,csv,argparse
r=Path('tmp/checks/campaign-curve-20261220')
groups={'phase5-singlefront-batch':[105,140,238],'phase5-splitfront-batch':[113,130,230],'phase5-two-frontiers':[134,277,286]}
def read(lab,file):
 return json.loads((r/lab/'raw'/file).read_text(encoding='utf-8-sig'))
def hit_sum(d,keys,w):
 return sum(x['lost_hp'] for k,x in d['hit_attribution']['attacks'].items() if k.startswith(str(w)+'|') and any(y in k for y in keys))
def row(g,i):
 name='G%03d-C-0.json'%i; a=read('phase5-nine-fronts-control',name); src=read('baseline-v2',name); b=read(g+'-c0',name)
 assert all(a[k]==v for k,v in src.items() if k!='compute_ms')
 out={'stage':'G%03d'%i,'source_group':g,'guard_lost_before':a['guard_hp_lost'],'guard_lost_after':b['guard_hp_lost'],'deaths_before':a['guard_deaths'],'deaths_after':b['guard_deaths'],'leaks_before':a['leaks'],'leaks_after':b['leaks'],'goal_hp_before':str(a['goal_hp']),'goal_hp_after':str(b['goal_hp']),'result_before':a['phase'],'result_after':b['phase'],'ticks_before':a['combat_ticks'],'ticks_after':b['combat_ticks'],'time_change_pct':round((b['combat_ticks']/a['combat_ticks']-1)*100,1),'old_sha':a['level_sha'],'new_sha':b['level_sha']}
 for w in (1,2):
  for lab,d in [('before',a),('after',b)]:
   t=d['waves'][w-1]; s=d['fronts_actual'][str(w)]
   for k,x in {'peak_pct':round(t['peak_progress']*100),'deaths':t['deaths'],'leaks':t['leaks'],'true_fronts':s['two_distinct_fronts_over_35pct'],'concurrent_lanes':s['max_active_lanes'],'thrower_lost_hp':hit_sum(d,['shell_thrower','chestnut_slinger'],w),'roller_impact_lost_hp':hit_sum(d,['roller_impact'],w),'duration_ticks':t['ticks']}.items():out['w%d_%s_%s'%(w,k,lab)]=x
 return out
if __name__=='__main__':
 xs=[row(g,i) for g,ids in groups.items() for i in ids]
 dest=r/'phase5-nine-fronts-control';out=dest/'matched-nine-opening-pressure.csv'
 with out.open('w',encoding='utf-8-sig',newline='') as f:
  wr=csv.DictWriter(f,list(xs[0]));wr.writeheader();wr.writerows(xs)
 for d in xs:
  print(d['stage'],d['deaths_before'],d['deaths_after'],d['goal_hp_before'],d['goal_hp_after'],d['time_change_pct'],d['w1_true_fronts_before'],d['w1_true_fronts_after'],d['w2_true_fronts_before'],d['w2_true_fronts_after'])
