"""Independent readback of on-disk M9 spawns/geometry. Does not start any game.
No full-fighter or farmer simulation is implied by the 84px nominal qualification.
"""
from collections import Counter,defaultdict
import csv,hashlib,json,sys
from pathlib import Path
from m45_wave_capacity import paths
from m45_effective import _fixed_entrance_capacity
from m67_boss_spacing import witness as boss_capacity
from m67_reference import reference_for,original
from m9_wave_production import ROOT,DOC,OLD,OUT,sha,compact
def load(p):return json.loads(p.read_bytes())
def run():
 index=load(OUT/'index.json');keys=[f'G{i:03d}' for i in range(1,301)]
 assert list(index['levels'])==keys and sorted(f.stem for f in OUT.glob('G*.json'))==keys
 crops={a['id']:a['main_waves'] for a in load(ROOT/'game/data/content.json')['crops']}
 stats=Counter(); maps=[];bands=defaultdict(Counter);raw_hash=hashlib.sha256();new_hash=hashlib.sha256()
 minimum_after=10**8;specials=Counter();showcase_left=[];failures=[]
 for i,gid in enumerate(keys,1):
  src=(OLD/(gid+'.json')).read_bytes();old=json.loads(src);data=(OUT/(gid+'.json')).read_bytes();d=json.loads(data);entry=index['levels'][gid];sp=d['special'];k=old['goal']['kind'];waves=d['wave']['waves'];oldwaves=old['wave']['waves'];ref=reference_for(gid,goal=k);pp=paths(old['route']);m=d['old_to_new'];sid=d['source_sha256']
  assert sid==sha(src)==entry['source_sha256'] and sha(data)==entry['sha256']
  raw_hash.update(bytes.fromhex(sid));new_hash.update(bytes.fromhex(sha(data)))
  assert list(sorted(int(a) for a in m))==list(range(1,len(oldwaves)+1))
  level_min=10**8;level_max=0;by_lane=Counter();after=0;warns=0;halfwork=0;mapsigs=set();clears=[]
  for wi,w in enumerate(waves,1):
   rows=w['spawns'];rowtypes=Counter(r['enemy'] for r in rows);stats['direct']+=len(rows);stats['waves']+=1;level_max=max(level_max,len(rows))
   by_lane.update([r['lane'] for r in rows]); stats['shell_thrower_equipped']+=sum(1 for r in rows if r['enemy']=='shell_thrower' and not r.get('boss') and 1<=r['throw_damage']<=40)
   cap=boss_capacity(w,sp,ref,pp) if any(r.get('boss') for r in rows) else _fixed_entrance_capacity(w,pp,ref)
   assert cap['accepted'] and cap['same_tick_pairs']==cap['severe_ticks']==0,(gid,wi,cap)
   stats['nominal_pairs_same_tick']+=cap['same_tick_pairs'];stats['nominal_severe_ticks_84px']+=cap['severe_ticks']
   if (rr:=w.get('branches')):
    assert [(r['id'],r['enemy']) for r in sp['markers']]==[(r['id'],r['enemy']) for r in old['goal']['special']['markers']]
    assert wi==2 and len(rr)==2
    for aid,branch in rr.items():
     assert branch==[r for r in rows if r.get('counterraid_group')!=aid] and len(branch)==len(rows)-2
     b=_fixed_entrance_capacity({'spawns':branch,'source_order':list(range(len(branch)))},pp,ref)
     assert b['accepted'] and len(branch)>=15
     stats['raid_choice_rechecks']+=1;level_min=min(level_min,len(branch))
   level_min=min(level_min,len(rows))
   if k=='dual':
    assert set(r['lane'] for r in rows)=={0,1};stats['dual_two_sided_waves']+=1
   if k=='escort':
    assert all(not r.get('cart_hunter') or r['lane']==sp['lane'] for r in rows)
   if d['rhythm'][wi-1]['showcase']:clears.append(wi)
  if i>=4:assert level_min>=15;minimum_after=min(minimum_after,level_min)
  # All original waves retain every physical entrant, ordering, specials and dates;
  # read back the actual physical roster and tick array, not a declared count.
  for ow in oldwaves:
   nw=waves[m[str(ow['wave'])]-1]; assert nw['spawns']==ow['spawns'] and nw.get('branches')==ow.get('branches')
   assert str(ow['wave'])=='1' or m[str(ow['wave'])]>m[str(ow['wave']-1)]
   stats['original_queues_verified']+=1
  if i<3:assert d['wave']==old['wave'];stats['unchanged_tutorials']+=1
  if k=='boss':
   bw=sp['boss_wave'];boss=next(r for r in waves[bw-1]['spawns'] if r.get('boss'))
   assert sum(r.get('boss',False) for w in waves for r in w['spawns'])==1 and bw+1==sp['cleanup_wave']==len(waves)
   assert 33<=len(pp[boss['lane']])-1<=37 and sp['boss']==old['goal']['special']['boss']
   assert any(e['wave']==bw and e.get('tick')==boss['at_tick'] and e['lane']==boss['lane'] for e in sp['events'] if e.get('type')=='boss_entry')
   stats['bosses_true_speed_rechecks']+=1
  if k=='sluice':
   assert all(set(z['lane'] for z in w['spawns'])<={0,1} for w in waves)
   assert len(sp['events'])==len(waves)==len(sp['schedule'])
   assert all(d['wave']==j+1 and d['open']==sp['schedule'][j]['open'] for j,d in enumerate(sp['events']))
   for event in sp['switch_audit']:
    assert min(event['nominal_crossings_after'],event['nominal_crossings_before'])>=3
    stats['mid_wave_gate_switches']+=1
  if k=='escort':
   oldsp=old['goal']['special'];assert sp['stations']==oldsp['stations']
   assert sum(v['mode']=='drive' for v in sp['wave_plan'])==4 and len(sp['wave_plan'])==len(waves)
   # Qualified pre-existing spawn geometry and absence of new scripted ambushes.
   assert len(sp['ambushes'])==len(oldsp['ambushes'])
   for a in sp['ambushes']:
    r=waves[a['wave']-1]['spawns'][a['spawn_index']]
    assert r.get('cart_hunter') and r['at_tick']==a['at_tick'] and abs(r['ambush_progress']-a['progress'])<1e-6
    assert a['at_tick']-a['warning_tick']==60 and a['world_clearance_min_warn_window_px']>=168 and a['unintervened_hit_seconds']>=2 and a['defender_feet_between']
    warns+=1;stats['original_ambushes_remapped']+=1
  if k=='harvest':
   order=original(gid).get('mechanics',{}).get('orders',{})
   if order:
    # Constructive time-only witness: one plot, sequential crops, no early ripe bonus, no watering.
    halfwork=sum(crops[crop]*num for crop,num in order.items())
    assert halfwork<=len(waves) and not sp.get('orders'),(gid,order,len(waves))
    stats['orders_time_feasible_one_plot']+=1
   else:stats['native_two_harvest_goals']+=1
  if k=='outpost':
   o=old['goal']['outpost'];assert len(o['guard_feet'])>=2 and .35<=o['position_ratio']<=.65
   stats['original_outpost_coordinates']+=1
  b=next(limit for limit in (2,3,10,50,100,200,300) if i<=limit);bands[b][len(waves)]+=1;specials[k]+=1
  maps.append({'gid':gid,'kind':k,'new_waves':len(waves),'min_direct_after_legals':level_min,'max_direct':level_max,'earned_showcase_waves_intent_only':clears,'ambushes_3sec':warns,'order_crop_cycles_on_one_plot':halfwork,'actual_entry_clock_tail_ticks':[w['effective_tail_tick'] for w in waves],'coverage':'offline geometry / timings; not a combat or funding verdict'})
 return dict(scope='Independent offline readback only; no Godot, player difficulty, FPS, food affordability or subjective evidence.',model='20 Hz first 84 px same physical mouth; boss speed specific. Does not predict collisions after combat events.',totals=dict(stats),source_set_sha256=raw_hash.hexdigest(),overlay_set_sha256=new_hash.hexdigest(),index_sha256=sha((OUT/'index.json').read_bytes()),minimum_direct_after_legals_from_G004=minimum_after,by_stage={str(k):dict(r) for k,r in bands.items()},objectives=dict(specials),maps=maps)
if __name__=='__main__':
 o=run();b=compact(o);f=DOC/'m9-wave-contract-offline.json'
 if '--record' in sys.argv:f.write_bytes(b)
 elif f.exists() and b!=f.read_bytes():raise SystemExit('Current receipt differs, compare before replacing M9 evidence')
 print(json.dumps({k:v for k,v in o.items() if k not in ('maps','model','scope')},ensure_ascii=False))

