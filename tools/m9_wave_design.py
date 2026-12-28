"""M9 encounter direction. No model or roster-dependent tuning."""
from collections import Counter
from math import ceil
from random import Random
from m67_reference import original
from m67_waves import allowed, _spaced, shell_loadouts
from m45_effective import _fixed_entrance_capacity

# Encounter roles change cohort, port assignment and release timing, not enemy stats.
ROLES = {
 "row":("春垄连阵","成排编队进入直线，检验穿透与地面持续伤害。",("slime","armadillo","sprout_slime","slime","shell_slime")),
 "flank":("两翼接力","第一入口吸引火力，第二入口后发，留粮补另一岸。",("wind_hare","slime","armadillo","roller","slime")),
 "screen":("重壳掩护","重壳与远程编队错身；点掉后排比继续打壳更合算。",("shell_slime","slime","armadillo","herb_snail")),
 "bloom":("满垄丰收","轻型怪集中分批涌入主火力区，让已成型的范围阵容打满。",("slime","sprout_slime","slime","armadillo","slime")),
 "breath":("田间空隙","两段低压轻兵之间留真实空隙，用于回防、寻宝或恢复。",("slime","armadillo","slime","slime")),
 "relay":("援队接阵","先遣快怪接后排支援，观察单点集火与前排续航。",("wind_hare","armadillo","slime","shell_slime","slime")),
 "tunnel":("地面佯攻","地面主队与独立遁地先锋交错，守仓不能只靠前排拦截。",("slime","armadillo","roller","shell_slime","slime")),
 "bend":("回弯追逐","速度不同的两队在弯道接近，放在折返处的守卫可反复打到。",("armadillo","wind_hare","roller","slime","armadillo")),
 "embers":("远火穿插","耐打先锋先入场，再让烤栗与果壳穿插，考验后排与治疗。",("armadillo","slime","shell_slime","wind_hare")),
 "lesson":("田边来客","短小编队；留出观察守卫进化和重新布阵的时间。",("slime","armadillo","slime")),
}
def target(d):
 n=int(d['id'][1:]); k=d['goal']['kind']; old=len(d['wave']['waves']); b=d['brief']
 if n<3:return old
 if n==3:return 5
 lo,hi=next((a,z) for limit,a,z in [(10,5,6),(50,6,8),(100,7,9),(200,8,10),(300,9,12)] if n<=limit)
 rank={'relief':0,'normal':1,'tactical':1,'challenge':2,'manual_challenge':2,'boss':2}.get(b['difficulty'],1)
 geom=d['route']; complexity=int(len(geom['mouths'])>1)+int(max(geom['lengths'])>=35)+int(k in ('boss','escort','sluice','counterraid','dual'))
 score=(rank-1)+int(complexity>=2)+int(complexity>=3 and rank>=2)+((n//5+n)%3==1 and rank==1)
 if b['difficulty']=='relief' or (b.get('fun_realized') and rank<=1):score=0
 count=max(old,lo+max(0,min(hi-lo,score)))
 if k=='boss' and n in (250,300):count=max(count,13 if n==300 else 12)
 return count
def mapping(old,new,k,n):
 if n<=3:return {i:i for i in range(1,old+1)}
 slots={1:1,2:2}
 if k=='boss':slots[old-1]=new-1;slots[old]=new
 else:slots[old]=new
 lo=2;end=old-1 if k=='boss' else old
 for i in range(lo+1,end):
  slots[i]=lo+round((i-lo)*(slots[end]-lo)/(end-lo))
 assert list(sorted(slots.values()))==list(sorted(set(slots.values()))) and len(slots)==old
 return slots
def select_roles(d,count,slots):
 n=int(d['id'][1:]);special=d['goal']['kind'];r=d['route'];old=d['wave']['waves'];inv={v:k for k,v in slots.items()}
 missing=[i for i in range(1,count+1) if i not in inv]; result={}
 if n<3:return {}
 if n==3:return {3:'lesson',4:'bloom',5:'bend'}
 # A late earned formation showcase is inserted before the boss/finish; not every new wave is a crescendo.
 paid=[i for i in missing if i<count-(1 if special=='boss' else 0)]
 if paid:result[max(paid)]='bloom' if n%2 or max(r['lengths'])<25 else 'row'
 if len(missing)>=3 and n>10:
  cool=next((i for i in missing if i not in result and i/count>=.45),None)
  if cool:result[cool]='breath'
 slots_count=len(r['mouths']);region=d['brief']['region']; eligible=['row','bend','relay']
 if slots_count>1:eligible+=['flank','flank']
 if n>=11:eligible+=['screen']
 if n>=22 and special!='sluice':eligible+=['tunnel']
 if n>=14:eligible+=['embers']
 fav={'snow':'screen','summer':'flank','spring':'bend','autumn':'row','dark':'relay','ancient':'screen','forest':'relay'}.get(region,'row')
 if fav in eligible:eligible.append(fav)
 if special=='escort':eligible+=['relay','screen']
 if special in ('dual','sluice'):eligible+=['flank']
 if special=='outpost':eligible+=['screen' if n>=11 else 'bend']
 for i in missing:
  if i in result:continue
  pool=[a for a in eligible if a not in set(result.values())] or [a for a in eligible if a!=result.get(i-1)]
  result[i]=Random(5431*n+i*277+round(max(r['lengths']))).choice(pool)
 return result
def new_wave(d,wi,total,role,ref,pp):
 n=int(d['id'][1:]);kind=d['goal']['kind'];rows0=d['wave']['waves'];rng=Random(873711+23971*n+67*wi);legal=set(allowed(n,kind));name,purpose,base=ROLES[role]
 lanes=list(range(2 if kind=='sluice' else len(pp)))
 if n==3:count={3:9,4:13,5:11}[wi]
 else:
  # Measured counts of existing non-scripted waves set the scale; no universal design ceiling.
  loads=sorted(len(w['spawns']) for w in rows0);median=loads[len(loads)//2]
  delta={'bloom':5+int(n>80)*2+int(n>200)*2,'row':4,'flank':2,'relay':1,'breath':-3,'bend':1,'screen':1,'tunnel':2,'embers':2}[role]
  count=max(15,median+delta+int(len(lanes)>=3 and role in ('bloom','flank'))+int(d['brief']['difficulty'] in ('challenge','manual_challenge') and role!='breath'))
 choices=[a for a in base if a in legal] or ['slime']
 if n<4:choices=[a for a in choices if a in ('slime','armadillo')]
 front=(n+wi)%len(lanes); lanes=lanes[front:]+lanes[:front]
 special={'screen':['shell_thrower','shell_slime'],'embers':['shell_thrower','chestnut_slinger'],'tunnel':['burrow_mole','burrow_mole'],'relay':['clover_medic','wind_hare'],'row':['sprout_slime','shell_slime'],'flank':['roller','wind_hare'],'bend':['wind_hare','armadillo']}.get(role,[])
 shell_affixes=[{k:r[k] for k in ('throw_damage','throw_armor') if k in r} for w in rows0 for r in w['spawns'] if r['enemy']=='shell_thrower']
 if not shell_affixes and 'shell_thrower' in special:
  try:shell_affixes=shell_loadouts(original(n)['waves'],wi)
  except ValueError:pass
 special=[a for a in special if a in legal and (a!='shell_thrower' or shell_affixes)]
 targets={max(1,round(count*f)):special[j%len(special)] for j,f in enumerate([.24,.59]+([.76] if n>100 and role in ('embers','tunnel') else []))} if special else {}
 rows=[]
 for i in range(count):
  enemy=targets.get(i) or rng.choice(choices)
  if role=='screen' and i in (0,1) and 'shell_slime' in legal:enemy='shell_slime'
  if role in ('flank','tunnel'):lane=lanes[0] if i<count//3 else lanes[(i+int(len(lanes)>1))%len(lanes)]
  elif role in ('bloom','row','screen'):lane=lanes[(i//4)%len(lanes)] if i%5!=0 else lanes[i%len(lanes)]
  else:lane=lanes[i%len(lanes)]
  # Breath deliberately has a midwave gap, not a slow trickle on every wave.
  tick=(i//len(lanes))*(10 if role in ('relay','screen') else 7)
  if role=='breath' and i>=count//2:tick+=min(120,28*(count//2)//len(lanes))
  if role=='flank' and i>=count//3:tick+=26
  if role=='bloom':tick=(i//len(lanes))*4
  row={'enemy':enemy,'lane':lane,'at_tick':tick}
  if enemy=='shell_thrower':row.update(rng.choice(shell_affixes))
  if kind=='escort' and lane==0 and i==0:row['cart_hunter']=True
  rows.append(row)
 rows=_spaced(rows,pp,ref,n,wi,kind)
 w={'wave':wi,'name':name,'family':'m9_'+role,'spawns':rows,'effective_tail_tick':max(r['at_tick'] for r in rows),'source_order':list(range(len(rows))),'source_floor':0}
 cap=_fixed_entrance_capacity(w,pp,ref)
 if not cap['accepted']:raise ValueError((d['id'],wi,cap['witness']))
 w['capacity']=cap
 return w

