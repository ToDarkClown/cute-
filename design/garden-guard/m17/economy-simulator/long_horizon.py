"""Sensitivity: continue to 500 active hours after G300; small paired study, not an acquisition target."""
import json,statistics,time
from run import A,BASE,DATA,Catalog,trace,quant,writejson,hashfile
c=Catalog();out=[];N=12
for k in ('0','B'):
 for pid,p in A['personas'].items():
  obs=[];end=[]
  for j in range(N):
   nodes,s=trace(c,pid,p,A['plans'][k],A['seed']+10007*j+ord(pid)*673,500,A['max_active_hours'])
   obs.append(s);end.append(nodes.get('post',{}))
  summary={'plan':k,'persona':pid,'n':N,'post_active_hours':500}
  for x in ['core1_hours','core_hours','full_talent_hours','g300_hours']:
   vals=[s[x] for s in obs if s[x] is not None]
   summary[x]={'n':len(vals),**{q:round(quant(vals,u),2) if vals else None for q,u in [('p10',.1),('p50',.5),('p90',.9)]}}
  for x in ['income','spend','balance','sku_count','card_unique','talent_pct','collection_pct','level','background_hours']:
   vals=[s[x] for s in end if s];summary['post_'+x]=round(statistics.median(vals),2) if vals else None
  out.append(summary);print('extended',k,pid,summary['full_talent_hours'],flush=True)
result={'schema':'m17-long-horizon/1','scope':'Counterfactual continuation, same seeds (first 12), time shares held stable far past level 300. 500 more ACTIVE hours; not a recommended grind or a human retention claim. Noncompletion is censored, not impossible. No new postgame income systems.','seed':A['seed'],'n':N,'cohorts':out}
writejson(DATA/'simulation-longterm.json',result)
