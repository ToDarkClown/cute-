"""Offline, deterministic M16/M18-compatible private-game economy research; no game imports."""
from pathlib import Path
import json,csv,math,random,statistics,hashlib
M=Path(__file__).resolve().parent.parent
cards=json.loads((M/'data/growth.json').read_text(encoding='utf-8-sig'))['cards']
MASK=(1<<32)-1
class SourceRNG:
 def __init__(self,seed):self.x=seed
 def index(self,n):
  lim=MASK-MASK%n
  while True:
   x=self.x;t=((x^(x<<13))^(x>>17))&MASK;self.x=(t^(t<<5))&MASK
   if self.x<=lim:return self.x%n
def summarize(vals):
 s=sorted(vals);return dict(mean=round(statistics.mean(s),2),p10=s[math.ceil(len(s)*.1)-1],p50=s[math.ceil(len(s)*.5)-1],p90=s[math.ceil(len(s)*.9)-1])
def run(style,seeds):
 p=cards['packs'][style];cap=p['pity'];price=p['price'];pay=p['pay'];weights=p['weights'];stars=tuple(i for i,w in enumerate(weights) for _ in range(w));n=len(cards['pool_ids']);assert n==15
 keys=('packs','gross','net','peak_required','specific5_packs','specific5_net','first_any_packs','first_any_net');out={k:[] for k in keys};cp={k:[] for k in [1,10,50,100,250,500]}; card_space=range(n)
 for seed in seeds:
  index=SourceRNG(seed).index;remaining=n*5;seen=[0]*5;miss=0;expenditure=0;peak=0;turn=0;pages=set()
  while remaining:
   st=[stars[index(len(stars))] for _ in range(5)]
   if not any(st):st[index(5)]=1
   if miss+1==cap and 4 not in st:st[index(5)]=4
   miss=0 if 4 in st else miss+1;assert miss<cap
   pool=list(card_space); peak=max(peak,expenditure+price);expenditure+=price;turn+=1
   for a in st:
    actor=pool.pop(index(len(pool)));b=1<<actor;fresh=not seen[a]&b
    expenditure-=((pay[a]*3+1)//2 if fresh else pay[a])
    if fresh:seen[a]|=b;remaining-=1
   for a in set(st):
    for half,mask in [(0,511),(1,32256)]:
     if seen[a]&mask==mask and (a,half) not in pages:
      expenditure-=cards['page_gold_per_star']*(a+1);pages.add((a,half))
   if len(out['specific5_packs'])==len(out['packs']) and seen[4]&1:out['specific5_packs'].append(turn);out['specific5_net'].append(expenditure)
   if len(out['first_any_packs'])==len(out['packs']) and any(s&1 for s in seen):out['first_any_packs'].append(turn);out['first_any_net'].append(expenditure)
   if turn in cp:cp[turn].append(75-remaining)
  for c in cp:
   if turn<c:cp[c].append(75)
  assert len(pages)==10
  out['packs'].append(turn);out['gross'].append(turn*price);out['net'].append(expenditure);out['peak_required'].append(peak)
 p5=weights[-1]/sum(weights);q=(1-p5)**5;reset=1-q-5*p5/n;a,b=1,1-(5*p5+q)/n
 for _ in range(cap-1): a,b=1+q*a,reset+q*b
 E=a/(1-b); rate5=5*p5 + q**cap /sum(q**i for i in range(cap))
 # Expected final counts after floor; pity index uniformly replaces a non-5 pack slot.
 pstar=[w/sum(weights) for w in weights]; floor=pstar[0]**5;forced=q**cap/sum(q**i for i in range(cap))
 ex=[5*x for x in pstar];ex[0]-=floor;ex[1]+=floor
 for i in range(4):ex[i]-=forced*(pstar[i]/(1-p5)+(1 if i==1 else -1 if i==0 else 0)*(pstar[0]/(1-p5))**5/5)
 ex[4]+=forced
 assert abs(sum(ex)-5)<1e-8 and abs(rate5-ex[4])<1e-8
 return {'n':len(seeds),'sampling':'nearest rank; conditional on opening every completed page; unlimited imaginary financing, peak=minimum outside bankroll for this trajectory; no injected rewards','measures':{k:summarize(v) for k,v in out.items()},'unique_by_pack':{k:summarize(v) for k,v in cp.items()},'specific5_expected_packs_from_fresh_pity':E,'specific5_expected_gross':E*price,'specific_any_expected_packs':3,'effective_slot_probability':[x/5 for x in ex],'mature_repeat_rtp':sum(x*y for x,y in zip(ex,pay))/price,'uniform5_hit_mean_recurrence':n/rate5}
if __name__=='__main__':
 seed=20261229; r=random.Random(seed);N=1024;seeds=[r.randrange(1,2**32) for _ in range(N)]
 rs={s:run(s,seeds) for s in cards['packs']}
 for k,x in rs.items():print(k,x['measures']['packs'],x['measures']['net'])
 result={'schema':'m17-cards-exact-rules/1','seed':seed,'n_per_style':N,'rng':'direct port of s5_arcade_deluxe.random + s5_slot_rules.random_index. Uniform slot analytical quantities assume unbiased independent draws; MC samples use native RNG formula. P50/P90 are estimated, not exact population quantiles.','model':rs}
 (M/'evidence/card-collector.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

