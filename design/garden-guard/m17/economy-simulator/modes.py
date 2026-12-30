"""M17 旁路经济旁证。只读正式源，只写本 M17 目录；python -B modes.py。无 Godot 或存档访问。"""
from pathlib import Path
import ast, bisect, collections, csv, hashlib, itertools, json, math, random, statistics, sys
sys.dont_write_bytecode=True
BASE=Path(__file__).resolve().parents[1]
ROOT=BASE.parents[2]
sys.path.insert(0,str(ROOT/'tools'))
from audit_fruit_v4 import Audit,Sampler
def read(p): return json.loads((ROOT/p).read_text(encoding='utf-8-sig'))
def txt(p): return (ROOT/p).read_text(encoding='utf-8-sig')
def dump(p,value):
 p=BASE/p;p.parent.mkdir(parents=True,exist_ok=True)
 p.write_text(json.dumps(value,ensure_ascii=False,indent=2,allow_nan=False)+'\n',encoding='utf-8')
def csvout(p,rows):
 p=BASE/p;p.parent.mkdir(parents=True,exist_ok=True)
 with p.open('w',encoding='utf-8-sig',newline='') as f:
  w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
def quantile(xs,q):
 n=(len(xs)-1)*q;i=int(n)
 return round(xs[i]+(xs[min(i+1,len(xs)-1)]-xs[i])*(n-i),2)
def stats(xs):
 x=sorted(xs);return dict(p10=quantile(x,.10),p50=quantile(x,.50),p90=quantile(x,.90),mean=round(statistics.mean(x),2),sd=round(statistics.pstdev(x),2),min=x[0],max=x[-1])
E=read('game/data/economy_v3.json');FV=read('game/data/fruit_v4.json');AUDIT=Audit(FV)
BAL=read('game/data/s5_balance_v2.json')
CATALOG=[v['id'] for g in ('guardians','enemies') for v in BAL[g] if not v.get('spawn_only')]
BASE_SEED=20261229; N=512; SKILLN=512
NAMES={'play_slots':'摇杆老虎机','play_fruit':'跑灯水果机','play_pack':'撕卡包','play_pea':'接种子','play_bubble':'田园泡泡龙','play_marble':'连珠小径','play_ball':'弹球消砖','play_pinball':'花园弹珠台','play_sky':'萝卜空战'}
samples=next(ast.literal_eval(n.value) for n in ast.parse(txt('tools/simulate_economy_v3.py')).body if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='SAMPLES' for t in n.targets))
samples['play_pea']=[(90,100,0),(90,260,0),(90,500,0)]
WEIGHTS={'novice':[.70,.27,.03],'ordinary':[.25,.60,.15],'expert':[.05,.35,.60]}
def seed(label):return int.from_bytes(hashlib.sha256((str(BASE_SEED)+'|'+label).encode()).digest()[:8],'big')
def skill(id,prof):
 rng=random.Random(seed(id+prof)); cfg=E['arcade'][id];a,b=map(int,cfg['coefficient']);vals=[];rounds=[]
 for trial in range(SKILLN):
  time=0;value=0;stage=0;r=0
  while True:
   sec,points,nclear=rng.choices(samples[id],weights=WEIGHTS[prof])[0]
   sec=sec if id=='play_pea' else max(1,round(sec*rng.triangular(.87,1.17,1)))
   credit=max(0,round(points*rng.triangular(.72,1.28,1)))
   overhead=rng.randint(3,9)
   if time+sec+overhead>3600:break
   time+=sec+overhead;r+=1;count=max(1,nclear)
   for k in range(count):
    c=(credit*(k+1)//count)-(credit*k//count);ds=sec*(k+1)//count-sec*k//count
    if nclear:stage+=1
    raw=c*a//b + (int(cfg['clear']) if nclear else 0) + (int(cfg.get('boss',0)) if nclear and stage%5==0 else 0)
    value+=min(raw,int(E['arcade_rate'])*ds//60)
  vals.append(value);rounds.append(r)
 return {**stats(vals),'mean_completed_sessions':round(statistics.mean(rounds),2)}
reels=E['cabinets']['reels'];counts=collections.Counter(sum(all(grid[i]==grid[line[0]] for i in line) for line in reels['lines']) for grid in itertools.product(range(3),repeat=9))
coeff,rates,_=AUDIT.exact();poolEV,_=AUDIT.pool_return(rates['jackpot'])
def exactfruit(bets):return (sum(float(c)*b for c,b in zip(coeff,bets))+poolEV)/sum(bets)
def pack_ev(pack):
 p=[w/sum(pack['weights']) for w in pack['weights']];pay=pack['pay'];q=(1-p[-1])**5
 floor=p[0]**5*(pay[1]-pay[0]);force=(1-q)*q**pack['pity']/(1-q**pack['pity'])
 mean=sum(v*r for v,r in zip(pay,p));replace=(mean-p[-1]*pay[-1])/(1-p[-1])+floor/(5*q)
 return (5*mean+floor+force*(pay[-1]-replace))/pack['price']
def pack_round(rng,pack,seen,missed,pages,fresh):
 stars=rng.choices(range(1,6),weights=pack['weights'],k=5)
 if max(stars)==1:stars[rng.randrange(5)]=2
 if missed+1>=pack['pity'] and 5 not in stars:stars[rng.randrange(5)]=5
 refund=0;n=len(CATALOG);bonus=0
 for id,s in zip(rng.sample(range(n),5),stars):
  base=pack['pay'][s-1];new=fresh and (id,s) not in seen
  if new:seen.add((id,s))
  refund+=(base*3+1)//2 if new else base
 if fresh:
  for s in set(stars):
   for k,start in enumerate(range(0,n,int(E['card_rules']['page_size']))):
    key=(s,k)
    if key not in pages and all((id,s) in seen for id in range(start,min(n,start+int(E['card_rules']['page_size'])))):
     bonus+=int(E['card_page_per_star'])*s;pages.add(key)
 return refund,bonus,0 if 5 in stars else missed+1
def cabinet(id,bank=6000,bet=100,style='normal',fresh=False,layout='one',duration=3600,n=N):
 label='|'.join(map(str,(id,bank,bet,style,fresh,layout,duration)));rng=random.Random(seed(label));sampler=Sampler(AUDIT,rng.randrange)
 period=18 if id=='play_pack' else 8
 stake=E['packs'][style]['price'] if id=='play_pack' else bet*(8 if layout=='eight' and id=='play_fruit' else 1)
 stake=int(stake);bets=[bet]*8 if layout=='eight' else [bet]+[0]*7;amounts=[];lens=[];allfees=[];allpaid=[];pagecash=[];stops=0
 cum=list(itertools.accumulate(counts.get(i,0) for i in range(9)))
 for _ in range(n):
  money=bank;r=0;seen=set();pages=set();miss=0;payfee=0;paidtotal=0;pbonus=0;pool=FV['jackpot']['seed']
  for t in range(duration//period):
   if money<stake:break
   if id=='play_fruit':
    _,base,events,nxt=sampler.round(pool)
    paid=sampler.gross([base],1,bets) if base is not None else 0
    paid+=sum(pool if k=='jackpot' else sampler.gross(path,fac,bets) for k,path,fac in events);pool=nxt
   elif id=='play_slots':
    mult=reels['payout_numerators'][bisect.bisect_right(cum,rng.randrange(cum[-1]))];paid=stake*mult//reels['payout_denominator']
   else:
    paid,extra,miss=pack_round(rng,E['packs'][style],seen,miss,pages,fresh);paid+=extra;pbonus+=extra
   money=min(1000000000,money-stake+paid);payfee+=stake;paidtotal+=paid;r+=1
  stops+=int(money<stake);amounts.append(money-bank);lens.append(r);allfees.append(payfee);allpaid.append(paidtotal);pagecash.append(pbonus)
 return dict(mode=id,wallet_start=bank,stake=stake,layout=layout,period_seconds=period,duration_seconds=duration,style=style if id=='play_pack' else None,collection=('fresh_and_view_pages' if fresh else 'all_duplicate_no_page') if id=='play_pack' else None,n=n,net=stats(amounts),unaffordable_next=round(stops/n,5),mean_rounds=round(statistics.mean(lens),2),mean_paid=round(statistics.mean(allpaid),2),mean_outlay=round(statistics.mean(allfees),2),mean_page=round(statistics.mean(pagecash),2),seed=seed(label))
def run():
 out=[];case=[];inputs=[]
 for id in E['arcade']:
  profiles={p:skill(id,p) for p in WEIGHTS};center=profiles['ordinary']
  a,b=map(int,E['arcade'][id]['coefficient']);row=dict(id=id,name=NAMES[id],kind='skill',entry_fee=0,repeatable=True,daily_limit=None,case='一小时普通情景；不计首过里程碑，未完成局不兑现',net_per_hour_p10=center['p10'],net_per_hour_p50=center['p50'],net_per_hour_p90=center['p90'],profiles=profiles,coefficient=[a,b],clear=int(E['arcade'][id]['clear']),boss=int(E['arcade'][id].get('boss',0)),cap_per_active_minute=900,session_samples=samples[id],upfront_cost=0,source='game/scripts/garden_guard/economy/arcade_registry.gd:22–68')
  out.append(row)
 for id in ('play_slots','play_fruit','play_pack'):
  configs=([(6000,100,'normal',False,'one'),(100000,100,'normal',False,'one')] if id!='play_pack' else [(6000,100,'normal',False,'one'),(6000,100,'normal',True,'one'),(100000,100,'normal',False,'one'),(100000,100,'premium',False,'one'),(100000,100,'deluxe',False,'one')])
  if id=='play_fruit':configs.extend([(6000,100,'normal',False,'eight'),(10000000,9900,'normal',False,'eight')])
  if id=='play_slots':configs.append((10000000,99900,'normal',False,'one'))
  a=[]
  for bank,bet,style,fresh,layout in configs:
   for duration in (600,3600):
    v=cabinet(id,bank,bet,style,fresh,layout,duration);case.append(v);a.append(v)
  center=next(v for v in a if v['duration_seconds']==3600)
  out.append(dict(id=id,name=NAMES[id],kind='virtual_coin_random',entry_fee=0,daily_limit=None,upfront_cost=center['stake'],repeatable=True,case='6000起步/最低单注或普通包满册/资金不足即停/每次8s或18s；不含花园',net_per_hour_p10=center['net']['p10'],net_per_hour_p50=center['net']['p50'],net_per_hour_p90=center['net']['p90'],profiles={},theoretical_return=exactfruit([100]+[0]*7) if id=='play_fruit' else (sum(counts[i]*reels['payout_numerators'][i] for i in counts)/sum(counts.values())/2 if id=='play_slots' else pack_ev(E['packs']['normal'])),model_mean_hour=center['net']['mean'],stop_probability=center['unaffordable_next'],source={'play_slots':'s5_slot_rules.gd:96–108 + economy_v3.cabinets.reels','play_fruit':'s6_fruit_rules.gd + fruit_v4.json + tools/audit_fruit_v4.py','play_pack':'s5_card_collection.gd:230–328 + candidate_base.gd:3426–3496'}[id]))
 yard=dict(direct_gold_per_hour=0,offline_per_hour=0,offline_advances_crops=False,eligible_small_modes=['desktop','garden','pet'],ineligible_modes=['main','typing','closed'],base_plots=1,max_plots=4,additional_plot_costs=list(map(int,E['plots'])),initial_ripe_daidon='daikon',initial_ripe_coin=160,base_daikon_seconds=180,base_daikon_coin=160,base_leaf_seconds=120,base_leaf_coin=100,base_edamame_seconds=240,base_edamame_coin=210,automation_per_plot_per_hour=[0,2,4,6],auto_credit_cap_by_rank=[0,6,8,10],auto_opening_credit=1,storage_units=[1,2,3,4],auto_max_steady_per_hour_at_4x260=6240,manual_daikon_per_hour_unwatered_one_plot=3200,water_once_seconds=15,growth=read('game/data/s7_1c_growth.json')['garden'],max_unit=260,setup='新档仅一块成熟白萝卜；新畦另需购买。自动额度不能代替已播种、实际时间或可到账空间。',source='s5_companion.gd:63–72,744–946')
 modes={'schema':'m17.modes/v1','units':'虚拟永久金币；一小时墙钟。情景随机来自明确假设而非玩家胜率；分数、材料、徽章不折现。','seed':BASE_SEED,'minigames':out,'yard':yard,'pet':dict(direct_gold_per_hour=0,offline_per_hour=0,shared_yard_timer=True,setup='摸头/喂食不产币；开启生活模式的田地按上述唯一时钟结算。'),'typing':dict(direct_gold_per_hour=0,offline_per_hour=0,shared_yard_timer=False),'cabinet_scenarios':case}
 dump('data/modes.json',modes);dump('evidence/modes-cabinet-paths.json',case);dump('evidence/modes-skill-assumptions.json',dict(N=SKILLN,weights=WEIGHTS,samples=samples,seed=BASE_SEED,scope='信用为假设，非玩家实测；相同卡点内均匀分配信用与有效时间，未覆盖关内极端集中得分。',rounds=out[:6],fruit_rtp_single=[exactfruit([100 if j==i else 0 for j in range(8)]) for i in range(8)],fruit_rtp_eight_min=exactfruit([100]*8),fruit_rtp_eight_max=exactfruit([9900]*8),reels_counts=dict(counts),packs_rtp_repeat={k:pack_ev(v) for k,v in E['packs'].items()}))
 csvout('data/minigames.csv',[dict(id=r['id'],名称=r['name'],样本=r['case'],每小时净P10=r['net_per_hour_p10'],每小时净P50=r['net_per_hour_p50'],每小时净P90=r['net_per_hour_p90'],资金门槛=r['upfront_cost'],入场门票=0,来源=r['source']) for r in out])
 return modes
if __name__=='__main__':
 m=run();print([(v['id'],v['net_per_hour_p10'],v['net_per_hour_p50'],v['net_per_hour_p90']) for v in m['minigames']])
 import runpy
 runpy.run_path(str(Path(__file__).with_name('modes_reports.py')),run_name='__m17_modes_reports__')
