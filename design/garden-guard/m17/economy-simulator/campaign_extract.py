"""M17 read-only analysis. Python 3.10+ stdlib; run from any cwd. No Godot/save/network.
Snapshots record real traces separately from hypothetical player time. NOT an economy patch.
"""
from __future__ import annotations
from pathlib import Path
from statistics import median,mean
from collections import Counter,defaultdict
import csv,gzip,hashlib,json,math
OUT=Path(__file__).resolve().parents[1]; ROOT=OUT.parents[2]
DATA=OUT/'data'; EVI=OUT/'evidence'; GAME=ROOT/'game/data'
def js(p):return json.loads(p.read_bytes())
def put(p,d):p.parent.mkdir(parents=True,exist_ok=True);p.write_text(json.dumps(d,ensure_ascii=False,indent=2)+'\n','utf-8')
def sha(b):return hashlib.sha256(b).hexdigest()
def rel(p):return p.relative_to(ROOT).as_posix()
def quant(a,p):
 a=sorted(a);k=(len(a)-1)*p;i=int(k);return a[i]+(a[min(i+1,len(a)-1)]-a[i])*(k-i)
def csvout(p,rows):
 with p.open('w',newline='',encoding='utf-8-sig') as f:
  w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader()
  for row in rows:w.writerow({k:json.dumps(v,ensure_ascii=False,separators=(',',':')) if isinstance(v,(list,dict)) else v for k,v in row.items()})
def coin(gid,candidate,profile,kind,tiers):
 uid=f'M11/{profile}/{gid}/{candidate}/{gid}/{kind}'
 h=sha(('cache-coin-v1|'+uid).encode());t=int(h[:7],16)%10000;v=int(h[7:14],16);end=0
 for weight,lo,hi in tiers:
  end+=weight
  if t<end:return lo+v%(hi-lo+1),uid
 raise ValueError(uid)
def binjson(node):
 path=ROOT/'game'/node['path'][6:];raw=path.read_bytes()
 assert len(raw)==node['bytes'] and sha(raw)==node['sha256'],path
 return json.loads(gzip.decompress(raw))
def duration_rows():
 """Refresh from project receipts if present, else use the identical included compact facts."""
 path=ROOT/'tmp/checks/m12-final-serial-20261228/normal_summary/normal.json'
 current=ROOT/'design/garden-guard/m16/revision/evidence/copyqa'
 cache=EVI/'campaign-clock-receipts.json'
 if not path.is_file():return js(cache)
 runs=[];recs=[path]
 for x in js(path)['battles']:
  # G003 frozen wave schedule has changed. Do not borrow its old fighting times.
  if x['level']=='G003':continue
  for w in x['raw_result']['waves']:
   runs.append(dict(source='M12 model',gid=x['level'],policy=f"{x['policy']}/{x['roster']}",wave=w['wave'],ticks=w['ticks'],phase=w['phase'],candidate=x['raw_result'].get('id',x['level'])))
 for p in sorted(current.glob('*/m16r-field.json')):
  recs.append(p);r=js(p)['run']
  for w in r['result']['waves']:runs.append(dict(source='M16 formal model',gid=r['map'],policy=r['result']['profile'],wave=w['wave'],ticks=w['ticks'],phase=w['phase'],candidate=r['map']))
 d={'scope':'G003 four-wave excluded from old samples; loss waves and held-out current G227 never used to fit. ticks=actual model ticks, not measured human elapsed time.','sources':{rel(p):sha(p.read_bytes()) for p in recs},'observations':runs}
 put(cache,d);return d
def calibrate(observations,by_gid):
 bins=defaultdict(set)
 for x in observations:
  if x['source']!='M12 model' or x['phase'] not in ('prep','victory','goal'):continue
  gid=x['gid'];i=x['wave']-1
  if not 0<=i<len(by_gid[gid]['tail_ticks']):continue
  bins[gid,i].add(x['ticks'])
 facts=[(g,w,median(t),max(by_gid[g]['lengths']),by_gid[g]['tail_ticks'][w]) for (g,w),t in sorted(bins.items())]
 coeff=[max(0,actual-tail)/length for g,w,actual,length,tail in facts]
 p10,p50,p90=[quant(coeff,k) for k in [.1,.5,.9]]
 residual=[];ape=[]
 for g,w,actual,length,tail in facts:
  no_g=[max(0,a-e)/l for h,i,a,l,e in facts if h!=g];pred=tail+median(no_g)*length;residual.append((pred-actual)*.05);ape.append(abs(pred-actual)/max(1,actual))
 return {'p10':p10,'p50':p50,'p90':p90,'distinct_levels':len(set(g for g,*_ in facts)),'distinct_wave_cells':len(facts),'leave_one_map_out_median_absolute_error_seconds':median(abs(x) for x in residual),'leave_one_map_out_median_abs_pct':100*median(ape),'leave_one_map_out_p90_abs_pct':100*quant(ape,.9)}
def main():
 DATA.mkdir(parents=True,exist_ok=True);EVI.mkdir(parents=True,exist_ok=True)
 index_path=GAME/'m14/index.json';index=js(index_path);econ_path=GAME/'economy_v3.json';econ=js(econ_path)
 theme_path=GAME/'m14/runtime/m12_theme_index.json';theme=js(theme_path)['levels']
 policy_path=GAME/'m14/runtime/m45_v5_reward_rules.json';policy=js(policy_path)
 assert sum(t[0] for t in policy['treasure']['tiers'])==policy['treasure']['ticket_count']==10000
 world_path=GAME/'campaign_s7/world.json';world=js(world_path);auth={e['id']:ROOT/'game'/e['path'][6:] for z in world['regions'] for c in z['chapters'] for e in c['levels']}
 obs=duration_rows();levels=[];waves_table=[];items=[];inp=[index_path,econ_path,theme_path,policy_path,world_path];full_hashes={};ticksec=econ['battle_step_seconds']
 assert len(index['maps'])==300 and ticksec==.05
 for num in range(1,301):
  gid=f'G{num:03}';ix=index['maps'][gid];m=binjson(ix['map']);p=binjson(ix['packet']);th=theme[gid];authp=auth[gid]
  src=econ_path if gid in econ['campaign'] else authp
  a=econ['campaign'][gid] if gid in econ['campaign'] else js(authp)['economy']
  inp.append(src);assert ix['candidate_id']==m['candidate_id']==p['candidate_id']==th['candidate_id']
  sp=p['native']['wave_spawns'];tails=[max(s['at_tick'] for s in v) for v in sp];counts=list(map(len,sp));wcount=len(counts)
  assert wcount==ix['waves'] and sum(counts)==ix['direct_before_choices'] and len(m['route']['lengths'])>0
  treasures=[]
  for key,cell in m['goal']['boxes'].items():
   cells=m['goal']['box_footprints'][key];base={'box':12,'hay':24,'vault':40}[key];v,uid=coin(gid,m['candidate_id'],p['m11']['profile_tag'],key,policy['treasure']['tiers'])
   t=dict(id=f'{gid}/{key}',kind=key,coins=v,cells=cells,hp=max(50,2*base) if len(cells)==4 else base,reward_uid=uid)
   assert cell in cells and len(cells) in (1,4)
   treasures.append(t);items.append({'gid':gid,**t})
  outpost=p['trial_v4'].get('outpost') or {}; assert bool(outpost)==(m['goal']['kind']=='outpost')
  reward=policy['outpost']['survive_and_win'] if outpost else 0
  assert int(outpost.get('reward_coins',0))==reward and (gid not in ['G001','G002','G003'] or not treasures)
  levels.append(dict(level=num,gid=gid,name=th['name'],region=th['region'],kind=m['goal']['kind'],waves=wcount,first_gold=a['first'],repeat_gold=a['replay'],chapter_gold=a['chapter_end'],fail_gold=0,treasure_gold=sum(t['coins'] for t in treasures),outpost_gold=reward,special_gold=0,treasure_count=len(treasures),treasures=treasures,large_treasures=sum(len(t['cells'])==4 for t in treasures),wave_counts=counts,direct_before_choices=sum(counts),lengths=m['route']['lengths'],tail_ticks=tails,authored_gold_source=rel(src),packet_sha256=ix['packet']['sha256'],map_sha256=ix['map']['sha256']))
  for i,q in enumerate(sp):
   waves_table.append(dict(gid=gid,wave=i+1,queue_n_before_choices=len(q),first_tick=min(v['at_tick'] for v in q),last_tick=tails[i],schedule_unit='tick @ 20 Hz; ordered rows before legal special choices',actual_queue=[[v['at_tick'],v['lane'],v['enemy'],{k:val for k,val in v.items() if k not in ('at_tick','lane','enemy')}] for v in q]))
  full_hashes[gid]={k:ix[k]['sha256'] for k in ('map','packet')}
 assert len(waves_table)==2651 and sum(x['direct_before_choices'] for x in levels)==52413
 assert levels[2]['wave_counts']==[5,5,5,7] and levels[142]['first_gold']+next(t['coins'] for t in levels[142]['treasures'] if t['kind']=='box')==4748
 by_gid={x['gid']:x for x in levels};cal=calibrate(obs['observations'],by_gid)
 # Scenario input, not human observations. Share of simulated COMBAT time: 25% at 1x, 10% at 1.5x, 40% at 2x, 25% at 3x.
 mix=sum(sh/speed for sh,speed in [(0.25,1),(.10,1.5),(.40,2),(.25,3)])
 cum_A=cum_B=cum_C=cum_D=0;cumulative_minutes=0
 for row in levels:
  L=max(row['lengths']); W=row['waves'];n=row['level'];tails=row['tail_ticks']
  rowsum=sum(tails); combat=sum(t+cal['p50']*L for t in tails)*ticksec
  combat_low=sum(t+cal['p10']*L for t in tails)*ticksec;combat_high=sum(t+cal['p90']*L for t in tails)*ticksec
  prep=22+W*11+(25 if n<=3 else 0)+(10 if row['kind'] not in ('warehouse','multilane') else 0)
  row['schedule_s']=round(rowsum*ticksec,2);row['combat_s']=round(combat,2);row['prep_s']=round(prep,2)
  for k,scale in [('1x',1),('2x',.5),('3x',1/3),('mixed',mix)]:row['minutes_'+k]=round((combat*scale+prep)/60,4)
  row['minutes_mixed_low']=round((combat_low*mix+10+W*5)/60,4);row['minutes_mixed_high']=round((combat_high*mix+40+W*20+(45 if n<=3 else 0))/60,4)
  for k,gold,dt in [('A',row['first_gold']+row['chapter_gold'],0),('B',row['first_gold']+row['chapter_gold']+.50*row['treasure_gold']+.75*row['outpost_gold'],5*row['treasure_count']+5*bool(row['outpost_gold'])),('C',row['first_gold']+row['chapter_gold']+row['treasure_gold'],12*row['treasure_count']),('D',row['first_gold']+row['chapter_gold']+row['treasure_gold']+row['outpost_gold'],12*row['treasure_count']+10*bool(row['outpost_gold']))]:
   minutes=row['minutes_mixed']+dt/60
   row['gold_'+k]=round(gold,2);row['minutes_'+k]=round(minutes,4);row['gold_per_min_'+k]=round(gold/minutes,2);row['gold_per_hour_'+k]=round(60*gold/minutes,2)
  row['replay_gold_per_hour_mixed']=round(row['repeat_gold']*60/row['minutes_mixed'],2)
  cum_A+=row['gold_A'];cum_B+=row['gold_B'];cum_C+=row['gold_C'];cum_D+=row['gold_D'];cumulative_minutes+=row['minutes_B']
  row.update(cumulative_A=cum_A,cumulative_B=cum_B,cumulative_C=cum_C,cumulative_D=cum_D,cumulative_typical_minutes=round(cumulative_minutes,3))
 # independent current G227 check; retain failed G134 as failure, never use as win duration.
 checks=[]
 for source in ['M16 formal model']:
  for g in ['G134','G227']:
   w=[v for v in obs['observations'] if v['source']==source and v['gid']==g]
   if not w:continue
   row=by_gid[g];actual=sum(a['ticks'] for a in w)*ticksec;pred=row['combat_s'] if w[-1]['phase']!='defeat' else None
   checks.append(dict(gid=g,observed_combat_s=actual,waves=len(w),end=w[-1]['phase'],predicted_complete_combat_s=pred,relative_error_if_win=((pred/actual-1) if pred else None)))
 totals={k:sum(d[k] for d in levels) for k in ['waves','first_gold','chapter_gold','repeat_gold','outpost_gold','treasure_gold','treasure_count','large_treasures','direct_before_choices','special_gold','gold_A','gold_B','gold_C','gold_D','minutes_A','minutes_B','minutes_C','minutes_D','minutes_1x','minutes_2x','minutes_3x','minutes_mixed','minutes_mixed_low','minutes_mixed_high']}
 meta={'schema':'m17.campaign/1','opening':econ['opening'],'cap':10**9,'observation':'authoritative 300 current formal records; clock is a conditional-model estimate, not human telemetry; totals exclude human failures, optional repeats, shop and optional achievements','calibration':cal,'current_holdout':checks,'mixed_combat_wall_factor':mix,'totals':totals,'levels':levels}
 put(DATA/'campaign.json',meta);csvout(DATA/'campaign_levels.csv',levels);csvout(DATA/'campaign_waves.csv',waves_table);csvout(DATA/'campaign_treasures.csv',items)
 wallet_audit(levels,items,policy)
 sig_paths=['game/scripts/garden_guard/economy/rules.gd','game/scripts/garden_guard/economy/wallet.gd','game/scripts/garden_guard/s5_model.gd','game/scripts/garden_guard/m14/economy_model.gd','game/scripts/garden_guard/m14/reward_book.gd','game/scripts/garden_guard/m14/generated/core/m45_session.gd','game/scripts/garden_guard/m14/generated/core/m45_treasure_reward.gd','game/scripts/garden_guard/s4_app_base.gd','design/garden-guard/m16/revision/evidence/G003-four-waves/native.json','design/garden-guard/m15/evidence/runtime/natural-money-course.json']
 inp.extend(ROOT/f for f in sig_paths)
 put(EVI/'campaign-source-signatures.json',{'inputs':{rel(x):sha(x.read_bytes()) for x in sorted(set(inp))},'map_packet_sha256':full_hashes,'calibration':cal,'current_holdout':checks,'scope':'none of the real player bank, formal datasets, gameplay or test runners was modified'})
 write_report(meta,items,obs)
 print(json.dumps({'totals':totals,'calibration':cal,'current_holdout':checks},ensure_ascii=False))

def wallet_audit(levels,items,policy):
 def row(item,where,direction,rule,eligible,once,bound,edge,expect,actual):
  return dict(item=item,direction=direction,source=where,runtime_formula=rule,condition=eligible,repeatability=once,minimum_maximum=bound,expected_or_exact=expect,cap_failure_duplicate=edge,formal_wallet=actual)
 act='game/scripts/garden_guard/';earned=act+'s5_model.gd:1505-1545; '+act+'economy/rules.gd:173-179; '+act+'m14/economy_model.gd:75-117,157-193'
 tx='单钱包上限10亿；超额挂应收，结算失败回滚，战局交易水位与持久化权益去重。'
 rows=[
 row('新档开局','game/data/economy_v3.json#opening; '+act+'economy/wallet.gd','初始','opening','全新玩家','仅建档','6000','不计入300关所得',6000,'是；初始余额'),
 row('主线首胜',earned,'收入','first，仅首次成功','未通关且胜利','逐关一次',f"{min(x['first_gold'] for x in levels)}–{max(x['first_gold'] for x in levels)}",tx,sum(x['first_gold'] for x in levels),'是'),
 row('章末首胜',earned,'收入','chapter_end，与首胜累加','章末且未通关地图胜利','逐章末一次',f"0–{max(x['chapter_gold'] for x in levels)}",tx,sum(x['chapter_gold'] for x in levels),'是'),
 row('重玩',earned,'收入','replay，与first/chapter互斥','已通关后再胜利','新局可重复；每局只付一次',f"{min(x['repeat_gold'] for x in levels)}–{max(x['repeat_gold'] for x in levels)}",tx,sum(x['repeat_gold'] for x in levels),'是；合计按各图重复一次'),
 row('失败/连续失败',act+'s5_model.gd:1695-1702; '+act+'m14/economy_model.gd:91-112','不发','0','实际失守','不可刷失败收益','0–0','已打碎未胜利的物件不建立永久权益。',0,'否'),
 row('无伤/满仓/连胜表现',earned,'不发','报价无该项','不因满仓等表现发永久钱','无','0–0','不将分数、仓库余血、备粮记入永久钱。',0,'否'),
 row('保护前哨',act+'m14/generated/core/m45_session.gd:72-78; '+act+'m14/economy_model.gd:53-63,83-96','收入','存活且胜利1000','同一关首次保护且通关','逐关一次，可补领','0–1000',tx,sum(x['outpost_gold'] for x in levels),'是；历史simulated标记不等于正式接入后的去向'),
 row('其他特殊目标',earned,'无独立项','跟随实际通关报价','拆窝/闸/双筐/护送/首领等','无独立钱包条目','0–0','不可再叠一份特殊奖',0,'胜利走实际报价'),
 row('天赋/种田/进化',earned,'无独立项','局内粮不折永久币','仅间接影响过关与用时','无直接收入','0–0','4+4为粮、不是金币；天赋购买另列。',0,'不直接入账')]
 for label,kind,n in [('一格木箱','box',1),('一格草堆','hay',1),('一格铜扣宝箱','vault',1),('四格宝物（全种类）','all',4)]:
  sub=[x for x in items if (kind=='all' or x['kind']==kind) and len(x['cells'])==n]
  if not sub:continue
  rows.append(row(label,act+'m14/generated/core/m45_session.gd:64-70; '+act+'m14/generated/core/m45_treasure_reward.gd:12-34; '+act+'m14/economy_model.gd:96-114','收入','按固定UID取两次散列段：档位/金额','实际击碎且胜利，之前从未领该物件','不可重掷；可重玩补遗漏','理论100–9999；当前实表%d–%d'%(min(x['coins'] for x in sub),max(x['coins'] for x in sub)),tx,sum(x['coins'] for x in sub),'是；一格和四格统计互斥'))
 assert (sum(x['first_gold'] for x in levels),sum(x['chapter_gold'] for x in levels),sum(x['repeat_gold'] for x in levels),len(items),sum(x['coins'] for x in items),sum(x['outpost_gold'] for x in levels))==(1371650,200500,330815,891,355991,29000)
 assert len({x['reward_uid'] for x in items})==len(items) and len({(x['gid'],x['kind']) for x in items})==891
 assert sum(x['expected_or_exact'] for x in rows[-4:])==355991
 csvout(DATA/'campaign_wallet_flows.csv',rows)


def write_report(meta,items,obs):
 L=meta['levels'];T=meta['totals'];c=meta['calibration']; E=meta['current_holdout']
 def money(n):return f'{n:,.0f}' if int(n)==n else f'{n:,.1f}'
 def sumk(r,k):return sum(a[k] for a in r)
 def rpm(r,k='B'):return sumk(r,'gold_'+k)*60/sumk(r,'minutes_'+k)
 def line(x):return '| '+' | '.join(str(a) for a in x)+' |'
 def table(h,rs):return '\n'.join([line(h),line(['---']*len(h))]+[line(x) for x in rs])
 out=[];P=out.append
 P('# M17｜300关主线收益与时间分析\n\n当前正式主场景 campaign.tscn → M14 角色与结算宿主，GardenGuard 唯一钱包。300图、2,651波、52,413条选择前直接队列；G003四波5、5、5、7。分类均取运行地图，不是按老章节推断。')
 P('## 先看结论')
 P(f"1. 从G001顺推到G300，不打箱也不计保护前哨，胜利收入 **{money(T['gold_A'])}**。全搜、全保，最多 **{money(T['gold_D'])}**。不含新档6000、天赋/购物支出或其他模式，金额以满额前的应得权利计。未领的宝物/前哨可在重玩补齐；重玩只发重玩价，不再叠首通与章节。")
 P(f"2. 混合倍速、无失败、按下述备战预算，顺手打箱一轮约 **{T['minutes_B']/60:.1f}小时**。这是行为假设，不是玩家平均值。只通关的混速敏感区间 **{T['minutes_mixed_low']/60:.1f}–{T['minutes_mixed_high']/60:.1f}小时**；主动停顿或反复失败没有有限上界。")
 s1,s2,s3=L[:100],L[100:200],L[200:]
 P(f"3. 早/中/后各百关，B总额÷总时间为 {rpm(s1):,.0f} / {rpm(s2):,.0f} / {rpm(s3):,.0f} 金/小时；别把逐关时薪简单平均。G001重打约 {L[0]['replay_gold_per_hour_mixed']:,.0f} 金/小时，能应急但低于各百关顺推。失守时主线直接收入为0，反馈应指向可以负担的成长或补领，不应强迫回刷。")
 P('## 1. 实际结算链与边界')
 P('s5_model.gd:1508–1545 → economy/rules.gd:173–179 → Wallet.credit → m14/economy_model.gd:75–116,157–193 → reward_book.gd:47–72。前100关优先读 economy_v3.campaign；101–300关取当前关的 economy。胜利才结算，败局接口 s5_model.gd:1695–1702 恒0。满仓、击杀、富粮、连败不另发钱。每次重胜可取一次重玩奖励；前哨存活且赢只取一次；其他特殊目标影响胜负/时长，不虚构额外金币。')
 P(f"300关基础首胜{money(T['first_gold'])}、章节{money(T['chapter_gold'])}、重玩全线各一次{money(T['repeat_gold'])}。{T['treasure_count']}件宝物合{money(T['treasure_gold'])}；{T['large_treasures']}件占四格，每件一份耐久和金币，击碎开放四格，不能按格数乘四。{int(T['outpost_gold']/1000)}个前哨合{money(T['outpost_gold'])}。钱包满10亿，超额挂应收，消费后可依发放顺序恢复；无第二钱包，不可重复领。")
 P('固定候选reward_namespace/mission/key散列：95%取100–600、4%取601–1000、0.9%取1001–5000、0.1%取5001–9999。这是生成分布；**同一正式关同一物件始终同额**。击碎后失败不落袋。4+4粮、开地粮、天赋金币支付与当局奖励分开。')
 P('## 2. 四种玩法：未花销毛流入')
 rows=[]
 for k,note in [('A','只通关，不计保护和宝物'),('B','宝物50%、前哨75%获得〔假设〕'),('C','全宝物，不计前哨'),('D','全宝物且全保前哨')]:
  val=T['gold_'+k];mins=T['minutes_'+k];rows.append([k,note,money(val),f'{mins/60:.2f}',f'{val/mins:.1f}',f'{val*60/mins:,.0f}'])
 P(table(['玩法','取数方式','300关毛金币','混速小时','金/分钟','金/小时'],rows))
 P('B的两种获得比例分别应用于对应收入，不互相相乘。半枚金币只是期望值。B计每个在图物件5秒额外观察/调整、前哨图5秒；C/D每件12秒、D每前哨另10秒。守卫也会在战斗中顺带打箱，这些只计为假设的有效额外时间。A定义为只推首胜的基准，不表示前哨在所有实际局必定失败。')
 P(table(['已过关','A累计','B累计期望','C累计','D累计','B累计小时'],[[L[i-1]['gid'],*(money(L[i-1]['cumulative_'+k]) for k in 'ABCD'),f"{L[i-1]['cumulative_typical_minutes']/60:.2f}"] for i in (3,10,30,50,100,150,200,250,300)]))
 P('## 3. 校准与误差')
 P('逐关读取每只敌人的入口、at_tick和每条路线长度。最后出怪不等于战斗结束。以20 tick/s换算；同一历史关/波按不同结束tick去重取中位，再取 max(实际结束−末发,0)/最长路步数 作为清场成本。用中位系数与现行路长、每波末发估计战斗量。最长路是近似，不是每只怪的实际路程。拆窝等可减少合法队列，本表记录**选择前**排程，不称52,413只全部上场。')
 P(f"拟合历史 {c['distinct_levels']}图、{c['distinct_wave_cells']}个不同关/波。P10/中位/P90清场系数 {c['p10']:.2f}/{c['p50']:.2f}/{c['p90']:.2f} tick/路步。按整个关卡轮流留出，逐波绝对误差中位 {c['leave_one_map_out_median_absolute_error_seconds']:.1f}秒，相对误差中位 {c['leave_one_map_out_median_abs_pct']:.1f}%、P90 {c['leave_one_map_out_p90_abs_pct']:.1f}%。地图、阵容、拆窝、护送、首领机制有异；模型小数不能当作实测或直接定价。")
 P('新版实际记录不用于拟合：'+'；'.join(f"{z['gid']}记录{z['waves']}波实际战斗{z['observed_combat_s']:.2f}秒，"+(f"估{z['predicted_complete_combat_s']:.2f}秒，偏高{z['relative_error_if_win']:.1%}" if z['predicted_complete_combat_s'] else '真实失守，未冒充通关时长') for z in E)+'。G227旧版数据也在拟合集，留出的是新版运行而非从未见过的地图。')
 P('原生窗口历史证据：m16/revision/evidence/G003-four-waves/native.json（正式场景、程序驱动真实UI并加速步进，新四波）；m15/evidence/runtime/natural-money-course.json 有6000→7600→9200，买1500扎根后7700，赢G003后9300的交易链。前者佐证新四波，后者只校准金币；不能用旧G003波次或程序运行耗时代表新玩家用时。本轮未启动Godot，无玩家停顿、失败频率或长期遥测。')
 P('备战假设：每关22秒开局与结算，每波11秒部署、收菜、选牌；前三关另25秒，非普通单仓/多路的特殊图另10秒。混速是游戏战斗时间的25%用1×、10%用1.5×、40%用2×、25%用3×，实际战斗时间系数0.60，备战不按倍速缩短。早晚边界改用P10/P90系数与每关10+5×波 / 40+20×波（前三关另45）秒准备，不是统计置信区间。')
 P(table(['速度','A小时','A金/小时','B小时','D小时'],[[k,f"{T['minutes_'+k]/60:.2f}",f"{T['gold_A']*60/T['minutes_'+k]:,.0f}",f"{(T['minutes_'+k]+T['minutes_B']-T['minutes_A'])/60:.2f}",f"{(T['minutes_'+k]+T['minutes_D']-T['minutes_A'])/60:.2f}"] for k in ['1x','2x','3x','mixed']]))
 P('重试敏感性：每推进一关额外失败0.25/0.5次，每次平均走完A时间的60%，则B估计另加 '+' / '.join(f"{v*T['minutes_A']*.60/60:.1f}小时" for v in (.25,.5))+'；不带来新的胜利金币。该组频率未由玩家遥测得到。')


 P('## 4. 分段与取舍')
 P(table(['关段','平均B分钟/关','B毛额','B金/小时','裸重打金/小时','含章末奖关数'],[[seg[0]['gid']+'–'+seg[-1]['gid'],f"{sumk(seg,'minutes_B')/len(seg):.1f}",money(sumk(seg,'gold_B')),f'{rpm(seg):,.0f}',f"{sumk(seg,'repeat_gold')*60/sumk(seg,'minutes_mixed'):,.0f}",sum(x['chapter_gold']>0 for x in seg)] for seg in (L[:10],L[10:50],L[50:100],L[100:150],L[150:200],L[200:250],L[250:])]))
 P('G001–003各1600首胜且无箱，第一轮消费不要求理解宝箱。G004起每图3件宝物；G010出现章末奖。前十关B毛额'+money(L[9]['cumulative_B'])+'，另计初始6000；已有买扎根、装扮、攒币的选择。宜把价格和作用放在收益旁，而非另发新币种。')
 P('耗时不均，不宜按关号简单定价。下列效率异常是值得人工核对的候选，不是已判定缺陷。')
 long=sorted(L[199:],key=lambda x:x['gold_per_hour_B'])[:3];fast=sorted(L,key=lambda x:-x['replay_gold_per_hour_mixed'])[:3]
 P(table(['比较','地图','机制','B分钟','B金/小时','清空后的重玩金/小时'],[[tag,r['gid']+' '+r['name'],r['kind'],f"{r['minutes_B']:.1f}",f"{r['gold_per_hour_B']:,.0f}",f"{r['replay_gold_per_hour_mixed']:,.0f}"] for tag,entries in [('后百关慢收益',long),('全线重打高效率',fast)] for r in entries]))
 P('前哨另得1000，但若代价是从可赢变为失守，损失不止1000。已能稳定赢的图上，维持A速通同等时薪的额外时间预算=1000/(A金/分钟)，29图中位 **'+f"{median(1000/r['gold_per_min_A'] for r in L if r['outpost_gold']):.1f}分钟**。保护是一次性悬赏，不是永久叠加重玩奖。")
 P('打箱同时释放部署空间，四格的价值不限于金币。全部宝物相当于裸首通/章末的'+f"{T['treasure_gold']/T['gold_A']:.1%}"+'；最高额的地图如下，不能靠重刷复现奖励。')
 P(table(['地图','首胜基础','物件固定金额','全箱','裸重玩'],[[r['gid']+' '+r['name'],r['first_gold'],' / '.join(t['kind']+':'+str(t['coins']) for t in r['treasures']),r['treasure_gold'],r['repeat_gold']] for r in sorted(L,key=lambda x:-x['treasure_gold'])[:5]]))
 P('先做收益清晰化：分列本关通关、已寻宝物、保护悬赏，标注已领/可补。连续失守可提示既有的成长或换阵，不按失败次数发永久钱。G001速刷时薪接近最高重玩图，却明显低于自然推进；如实测倒挂，再针对异常关校正，不凭脚本削弱首通。')
 P('## 5. 复核入口\n- data/campaign_levels.csv、data/campaign.json：300图真实机制、路线、波数、收益和四情景时长/累计。\n- data/campaign_waves.csv：2,651波的原始出怪时点、入口及敌种；data/campaign_treasures.csv：891件逐件占格、耐久、唯一性与固定金币。\n- data/campaign_wallet_flows.csv：首/重胜、章节、宝物、前哨、败局等的来源、触发、公式、重复性与上限。\n- evidence/campaign-clock-receipts.json 记录战斗原始tick与输入签名；evidence/campaign-source-signatures.json 含300关各自地图与队列包的SHA、规则源与窗口回执签名。\n- 仓库根运行 python -B -X utf8 design/garden-guard/m17/economy-simulator/campaign_extract.py；只读正式资源、只写M17、不启动游戏。')
 (OUT/'M17-300关主线收益与时间分析.md').write_text('\n\n'.join(out)+'\n','utf-8')

if __name__=='__main__':main()

