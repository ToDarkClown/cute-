extends "res://tests/s7_3_campaign_gate.gd"
## Measured empty-gap-only alternative to moving G013's real threats around.
## Data is in-memory only. If safe intervals or real gains aren't present, never nominate a candidate.
const SAMPLE := "G013"
var active_wave:=-1
var spawns:Array=[]
var idle_gaps:Dictionary={}
var observe_idle:=false

func observe_before_tick(m: RefCounted)->Dictionary:
	if not observe_idle:return {}
	var b:Dictionary=m.state.battle
	if active_wave!=int(b.wave):
		active_wave=b.wave;spawns=m.wave_queue()
	var cursor:int=b.spawn_cursor
	if cursor<=0 or cursor>=spawns.size():return {}
	if not b.enemies.is_empty() or not b.pending.is_empty():return {}
	for k in ["seed_projectiles","ember_shots","throw_projectiles"]:
		if not b.get(k,[]).is_empty():return {}
	if b.tick>=spawns[cursor].at_tick:return {}
	var key:="%d:%d"%[b.wave,cursor]
	idle_gaps[key]=int(idle_gaps.get(key,0))+1
	return {}

func idle_case(base:Dictionary, policy:String, sense_idle:bool)->Dictionary:
	candidates[SAMPLE]=base;growth_id="A";active_policy=policy;prior_by_id[SAMPLE]=0
	active_wave=-1;spawns=[];idle_gaps={};observe_idle=sense_idle
	var row:=simulate_policy(SAMPLE,policy)
	var waves:Array=row.get("waves",[])
	return {"policy":policy,"seed":row.opening.seed,"win":row.outcome=="victory","hp":row.hp,
		"live":waves.reduce(func(n,w):return maxi(n,w.peak_enemies),0),
		"late":waves.reduce(func(n,w):return maxf(n,w.peak_late_hp),0.0),
		"time":waves.reduce(func(n,w):return n+w.seconds,0.0),"gaps":idle_gaps.duplicate()}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	var m:=Model.new()
	var old:Dictionary=m.campaign.base_level(SAMPLE)
	if old.is_empty() or not Model.Campaign.validate(old).is_empty():quit(2);return
	var policies:=["mixed_healing","mixed_ranged"]
	natural_seed=true
	stage="G013 real idle opportunities"
	var refs:Array=[]
	var trials:Array=[]
	for p in policies:refs.append(idle_case(old,p,true))
	var z:=old.duplicate(true)
	var edits:= []
	for w in old.waves.size():
		var best_cursor:=-1
		var best_idle:=0
		for i in range(1,old.waves[w].spawns.size()):
			var k:="%d:%d"%[w,i]
			var keep:=mini(int(refs[0].gaps.get(k,0)),int(refs[1].gaps.get(k,0)))
			if keep>=12 and keep>best_idle:
				best_idle=keep;best_cursor=i
		if best_cursor<0:continue
		var rows:Array=z.waves[w].spawns
		var delta:=mini(20,mini(best_idle-5,rows[best_cursor].at_tick-rows[best_cursor-1].at_tick-2))
		if delta<5:continue
		for i in range(best_cursor,rows.size()):rows[i].at_tick-=delta
		edits.append({"wave":w+1,"index":best_cursor,"removed_ticks":delta,"no_hostile_ticks_both":best_idle})
	var safe:=false
	if not edits.is_empty():
		z.content_revision+=1
		check(Model.Campaign.validate(z).is_empty(),"candidate validity")
		if failures.is_empty():
			for p in policies:trials.append(idle_case(z,p,false))
			safe=true
			for i in refs.size():
				var a:Dictionary=refs[i]; var b:Dictionary=trials[i]
				safe=safe and b.win and b.hp>=a.hp and a.seed==b.seed and b.live<=a.live and b.late<=a.late+.05 and b.time<a.time-.1
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"id":SAMPLE,"checks":assertions,"failures":failures,"approved":safe,
		"before":refs,"after":trials,"exact_idle_edits":edits,"candidate":z if safe else {}},"  "))
	f.close()
	quit(0 if failures.is_empty() else 1)
