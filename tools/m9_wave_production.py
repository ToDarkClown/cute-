"""Produce or reproduce the M9 isolated 300-G overlay. No Godot, wallet or formal writes.
python -B -X utf8 tools/m9_wave_production.py --write ; omit --write to verify.
Only writes to M9-owned paths. Original data and all old receipts remain immutable.
"""
import argparse,csv,io,json,hashlib
from collections import Counter
from copy import deepcopy
from pathlib import Path
from m45_wave_capacity import paths
from m67_reference import original,reference_for
from m67_waves import _gate_schedule
from m9_wave_design import ROLES,target,mapping,select_roles,new_wave
ROOT=Path(__file__).resolve().parents[1]
OLD=ROOT/'game/tests/m67_frozen';OUT=ROOT/'game/tests/m9_waves';DOC=ROOT/'design/garden-guard/m9'
REV='m9.rhythm/1.0'; SCHEMA='m9.wave-overlay/1'
def sha(b):return hashlib.sha256(b).hexdigest()
def compact(obj):return (json.dumps(obj,ensure_ascii=False,separators=(',',':'),sort_keys=True)+'\n').encode('utf8')
def remap(obj,m):
 if isinstance(obj,list):return [remap(x,m) for x in obj]
 if isinstance(obj,dict):return {k:m[v] if k in ('wave','boss_wave','cleanup_wave') and type(v)==int and v in m else remap(v,m) for k,v in obj.items()}
 return obj
def project(d,ws,m,pp,ref):
 old=d['goal'].get('special',{}); sp=remap(old,m);k=d['goal']['kind']
 if k=='sluice':_gate_schedule(sp,ws,pp,ref)
 if k=='dual':
  sp['pressure']=[]
  for w in ws:
   counts=Counter(x['lane'] for x in w['spawns'])
   sp['pressure'].append('双路接战' if max(counts.values())-min(counts.values())<=2 else f'重点：{counts.most_common(1)[0][0]+1}号路')
 if k=='escort':
  authored={row['wave']:row for row in sp['wave_plan']}; plan=[]
  for w in ws:
   wi=w['wave']
   if wi in authored:row=deepcopy(authored[wi])
   else:
    prev=plan[-1];stop=sp['stations'][prev['station_index']]
    row=dict(wave=wi,station_num=prev['station_num'],station_index=stop['index'],mode='hold',from_progress=stop['progress'],to_progress=stop['progress'],wait_ticks=80,depart_delay_ticks=0,label='守住'+stop['name']+' · 为下一程开路')
    sp['events'].append(dict(kind='cart_hold',wave=wi,cell=stop['cell'],lane=sp['lane'],mode='hold',station_index=stop['index'],distance_px=stop['distance_px'],duration_ticks=80))
   plan.append(row)
  sp.update(wave_plan=plan,m9_extended_escort=True,m9_schedule_mode='variable_waves_four_drives',planning='四次实际移动，原站位与真实伏击不变；额外波次保护停靠站，下一段前可补防。')
  sp['events'].sort(key=lambda e:(e.get('wave',0),e.get('tick',0)))
 return sp
def make(gid):
 raw=(OLD/(gid+'.json')).read_bytes(); d=json.loads(raw); g=d['goal'];k=g['kind'];n=int(gid[1:]);src=d['wave']['waves'];count=target(d);m=mapping(len(src),count,k,n); roles=select_roles(d,count,m)
 pp=paths(d['route']);ref=reference_for(n,goal=k); inv={v:i for i,v in m.items()};ws=[];rhythm=[]
 for i in range(1,count+1):
  if i in inv:
   w=deepcopy(src[inv[i]-1]);w['wave']=i
   phase='开局布防' if i==1 else '二线站稳' if i==2 else '最终守护' if i==count else '原编队实战'
   if any(x.get('boss') for x in w['spawns']):phase='首领决战'
   elif k=='boss' and i==count:phase='决战后清尾'
   phase_id='original';purpose=phase+' · '+w['name']
  else:
   phase_id=roles[i];w=new_wave(d,i,count,phase_id,ref,pp);phase,purpose,_=ROLES[phase_id]
  ws.append(w)
  c=Counter(x['lane'] for x in w['spawns'])
  rhythm.append(dict(wave=i,role=phase_id,name=phase,purpose=purpose,old_wave=inv.get(i),showcase=phase_id in ('bloom','row'),direct=len(w['spawns']),lane_direct=dict(c),tail_tick=w['effective_tail_tick']))
 s=project(d,ws,m,pp,ref);wave=deepcopy(d['wave']);wave['waves']=ws
 if n>2:wave.update(revision=REV,scope='Retained native source waves plus fixed M9 tactical encounters; geometry and enemy definitions unchanged; nominal entrance QA, not player difficulty.')
 p=dict(schema=SCHEMA,revision=REV,id=gid,source_sha256=sha(raw),old_to_new=m,wave=wave,special=s,rhythm=rhythm)
 return p,d
def validate(p,d):
 k=d['goal']['kind'];n=int(d['id'][1:]);ws=p['wave']['waves'];old=d['wave']['waves'];m=p['old_to_new'];sp=p['special']; seen=set();new_sigs=set()
 assert p['id']==d['id'] and len(ws)>=len(old) and len(ws)==len(p['rhythm'])
 for ow in old:
  w=deepcopy(ws[m[ow['wave']]-1]);w['wave']=ow['wave'];assert w==ow,(d['id'],'original altered',ow['wave'])
 if n<3:assert p['wave']==d['wave']
 origsig={sha(compact(w['spawns'])) for w in old}
 for wi,w in enumerate(ws,1):
  rows=w['spawns']; cap=w['capacity']
  assert w['wave']==wi and cap['accepted'] and not cap['same_tick_pairs'] and not cap['severe_ticks']
  if n>=4:assert len(rows)>=15
  for r in rows:
   assert type(r['lane'])==int and 0<=r['lane']<len(d['route']['paths'])
   assert 'at_tick' in r and ('throw_damage' in r or r.get('boss') or r['enemy']!='shell_thrower')
  by_mouth=set()
  for r in rows:
   if 'ambush_progress' in r:continue
   key=(d['route']['expanded'][r['lane']][0] if isinstance(d['route']['expanded'][r['lane']][0],int) else tuple(d['route']['expanded'][r['lane']][0]),r['at_tick'])
   assert key not in by_mouth,(d['id'],wi,key);by_mouth.add(key)
  if wi not in m.values():
   sig=sha(compact(rows));assert sig not in origsig|new_sigs;new_sigs.add(sig)
  for name,branch in w.get('branches',{}).items():
   assert len(branch)>=15 and branch==[r for r in rows if r.get('counterraid_group')!=name] and len(branch)==len(rows)-2
 if k=='boss':
  assert sp['boss']==d['goal']['special']['boss'] and sp['boss_wave']==len(ws)-1 and sp['cleanup_wave']==len(ws)
  assert [w['wave'] for w in ws for r in w['spawns'] if r.get('boss')]==[sp['boss_wave']]
  assert [e['wave'] for e in sp['events'] if e['id']=='boss-arrival']==[sp['boss_wave']]
 if k=='escort':
  plans=sp['wave_plan'];assert len(plans)==len(ws) and sp['stations']==d['goal']['special']['stations']
  assert [r['station_index'] for r in plans if r['mode']=='drive']==[0,1,2,3] and plans[-1]['to_progress']==1.0
  for j,row in enumerate(plans):
   assert row['wave']==j+1 and (not j or plans[j-1]['to_progress']==row['from_progress'])
   if row['mode']=='hold':assert row['to_progress']==row['from_progress']
  actual=Counter((w['wave'],r['at_tick'],r['enemy'],round(r['ambush_progress'],5)) for w in ws for r in w['spawns'] if 'ambush_progress' in r)
  assert actual==Counter((x['wave'],x['at_tick'],x['enemy'],round(x['progress'],5)) for x in sp['ambushes'])
  assert all(x['at_tick']-x['warning_tick']==60 for x in sp['ambushes'])
 if k=='counterraid':
  cp=sp['events'][0];assert cp['wave']==2 and len(sp['markers'])==2 and len(ws[1]['branches'])==2
  assert sum(1 for w in ws for r in w['spawns'] if r.get('counterraid_group'))==4
 if k=='sluice':
  assert len(sp['schedule'])==len(ws) and len(sp['switch_audit'])>=1 and all(v['nominal_crossings_before']>=3 and v['nominal_crossings_after']>=3 for v in sp['switch_audit'])
 if k=='dual':assert len(sp['pressure'])==len(ws) and sp['home_cells']==d['goal']['special']['home_cells']
 return True
def emit(path,data,write):
 if write:
  path.parent.mkdir(parents=True,exist_ok=True)
  if not path.is_file() or path.read_bytes()!=data:path.write_bytes(data)
 elif not path.is_file() or path.read_bytes()!=data:raise ValueError(f'reproduction mismatch: {path}')
def main():
 a=argparse.ArgumentParser(description=__doc__);a.add_argument('--write',action='store_true');a.add_argument('--only',nargs='+');args=a.parse_args()
 gids=args.only or [f'G{n:03d}' for n in range(1,301)]
 if any(g not in [f'G{i:03d}' for i in range(1,301)] for g in gids):raise ValueError('invalid G id')
 index={}; oldwaves=newwaves=direct=old_direct=added=0;lo=999;hi=0;roles=Counter();kinds=Counter();rows=[]
 for gid in gids:
  p,d=make(gid);validate(p,d);data=compact(p);sp=p['special'];ws=p['wave']['waves'];m=p['old_to_new'];k=d['goal']['kind'];orig=d['wave']['waves'];n=int(gid[1:]);rh=p['rhythm']
  emit(OUT/(gid+'.json'),data,args.write)
  index[gid]=dict(source_sha256=p['source_sha256'],sha256=sha(data),old_waves=len(orig),waves=len(ws),kind=k)
  oldwaves+=len(orig);newwaves+=len(ws);old_direct+=sum(len(w['spawns']) for w in orig);direct+=sum(len(w['spawns']) for w in ws); roles.update(r['role'] for r in rh if r['old_wave'] is None);kinds[k]+=1
  if n>=4:lo=min(lo,*(len(w['spawns']) for w in ws));hi=max(hi,*(len(w['spawns']) for w in ws))
  src_special=original(n).get('mechanics',{}).get('orders',{})
  spec=({'escort':('/'.join('行' if v['mode']=='drive' else '守' for v in sp.get('wave_plan',[]))),'sluice':('波内换闸 '+','.join(str(v['wave']) for v in sp.get('switch_audit',[]))),'boss':('首领W%s，清尾W%s'%(sp.get('boss_wave'),sp.get('cleanup_wave'))),'counterraid':'W1后拆窝，W2移去相应2只；不补回','dual':'双筐分路扣血','outpost':'保前哨与守仓分别结算','harvest':('原订单：'+str(src_special) if src_special else '原生收获目标；不伪造订单')}).get(k,'常规守仓')
  band='1–2' if n<3 else '3' if n==3 else '4–10' if n<=10 else '11–50' if n<=50 else '51–100' if n<=100 else '101–200' if n<=200 else '201–300'
  rows.append([gid,band,d['brief']['region'],k,d['brief']['difficulty'],len(orig),len(ws),','.join(str(len(w['spawns'])) for w in ws),';'.join(f'{i}>{m[i]}' for i in sorted(m)),' / '.join(f"W{r['wave']}:{r['name']}" for r in rh if r['old_wave'] is None),','.join(str(r['wave']) for r in rh if r['showcase']),spec,p['source_sha256'],sha(data)])
 if not args.only:
  meta={'schema':'m9.wave-index/1','revision':REV,'source':'m67_frozen byte-for-byte','levels':index,'totals':dict(maps=len(index),old_waves=oldwaves,new_waves=newwaves,added_waves=newwaves-oldwaves,old_direct=old_direct,new_direct=direct,min_regular=lo,max_regular=hi,added_roles=roles,objective_maps=kinds),'scope':'offline fixed queue and objective projections, not natural win or actual growth'}
  emit(OUT/'index.json',compact(meta),args.write)
  columns=['关号','关段','区域','目标','难度节拍','旧波','新波','逐波直接来敌(拆窝前)','旧波>新波(完整队列保留)','新波目的','成型展示波(非付费保证)','机制节拍','原冻结字节SHA256','派生字节SHA256']
  buf=io.StringIO(newline='');out=csv.writer(buf);out.writerow(columns);out.writerows(rows);emit(DOC/'M9-300关波次与成长节奏对照表.csv',buf.getvalue().encode('utf-8-sig'),args.write)
  print(json.dumps(meta['totals'],ensure_ascii=False))
 else:print(' '.join(gids),newwaves,'waves',direct,'direct')
if __name__=='__main__':main()

