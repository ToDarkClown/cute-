extends RefCounted
## Pure boundary vectors plus an actual isolated Q initial-harvest transaction.
## No food grants, injuring a guard, fake kills, forced draft or formal data writes.
const G:=preload("res://tests/m45_v5_growth.gd")
const R:=preload("res://tests/rework_route_catalog.gd")

static func run(t, candidate: Dictionary) -> Dictionary:
	var rows: Array=[]
	var m=t.model_for(candidate.qid,"N")
	t.verify(m!=null and m.v5_growth_active(),"V5 growth probe actually enabled")
	if m==null or not m.v5_growth_active(): return {"error":"v5_not_enabled"}
	var b: Dictionary=m.state.battle
	var h0: Dictionary={}
	for i: int in b.plots.size():
		if not m.mature(i): continue
		var initial:int=b.food
		var quote:int=m.plot_harvest_food(i)
		var again:int=m.plot_harvest_food(i)
		t.verify(again==quote and b.food==initial and b.get("v5_harvest_receipts",[]).is_empty(),"two previews do not settle money or fractions")
		m.farm(i)
		t.verify(int(b.food)-initial==quote and b.v5_harvest_receipts.size()==1,"headless real harvest matches its quote exactly")
		h0=b.v5_harvest_receipts[0].duplicate(true)
		t.verify(h0.old==[1,1] and h0.fraction==[1,1],"opening harvest is not buffed")
		var food1:int=b.food
		var trace=b.v5_harvest_receipts.duplicate(true)
		m.farm(-1,true)
		t.verify(food1==int(b.food) and trace==b.v5_harvest_receipts,"rejected input cannot duplicate harvest")
		break
	t.verify(not h0.is_empty(),"real initial harvest tested")
	var q:=G.harvest(7,5,Vector2i(3,5),Vector2i(0,1))
	t.verify(q.amount==6 and q.bonus==2 and q.ratio==[4,5],"only restore half the old crop loss, pay both bonus units")
	var rem:=Vector2i(0,1)
	var sum_:=0
	for old:Vector2i in [Vector2i(3,5),Vector2i(1,2),Vector2i(1,1),Vector2i(3,5)]:
		q=G.harvest(3,3,old,rem)
		sum_+=int(q.amount)
		rem=Vector2i(q.v5_num,q.v5_den)
	t.verify(sum_==10 and rem==Vector2i(1,20),"all four crops conserve exact total 10 + 1/20 through denominator changes")
	t.verify(G.ordinary_hp(20,0)==20 and G.ordinary_hp(20,1)==22 and G.ordinary_hp(1,3)==1,"normal HP opening/next wave/low HP nearest integer")
	var high:int=b.route.get("highground_pad",-1)
	var plain:int=0 if high!=0 else 1
	for id:String in R.ROUTES:
		var actor:String=R.ROUTES[id].actor
		var sample:Dictionary=m.stats(actor)
		var stages:Array=[]
		for tier:int in 3:
			var d:=G.stats_at(sample.duplicate(),actor,id,tier,0)
			var high_stat:Dictionary=sample.duplicate()
			high_stat.radius+=32
			var elevated:=G.stats_at(high_stat,actor,id,tier,32)
			t.verify(int(elevated.radius)==int(d.radius)+32,id+" add an applicable geometric bonus after rounding; tier "+str(tier))
			if high>=0:
				var on_plain:Dictionary=m.v5_stage_stats({"actor":actor,"id":-1,"pad":plain},tier)
				var on_high:Dictionary=m.v5_stage_stats({"actor":actor,"id":-1,"pad":high},tier)
				var real_bonus:=32 if actor in ["mushroom","longneck","deepseek","claude"] and "highground" in m.level().enabled_terrain else 0
				t.verify(int(on_high.radius)-int(on_plain.radius)==real_bonus,id+" actual terrain eligibility; tier "+str(tier))
			t.verify(sample.hp==d.hp,id+" no max HP rewrite")
			var power0:int=maxi(1,int(sample.damage)-2) if id=="mushroom_mat" else int(sample.damage)
			var expected_p:float=[1.0,1.4,1.9][tier]
			if actor=="healer":
				t.verify(d.heal==roundi(sample.heal*expected_p) and d.damage==sample.damage,id+" healing, no attack introduced")
			elif actor!="bell":
				t.verify(d.damage==roundi(power0*expected_p),id+" power cumulative vs stage 0")
			else:
				t.verify(d.damage==sample.damage,id+" pure buff stays pure")
			if actor=="bigmouth":
				t.verify(int(d.radius)==int(sample.radius)+[0,4,8][tier],id+" restricted melee reach")
			else:
				t.verify(d.radius==roundi(float(sample.radius)*float([1,1.12,1.25][tier])),id+" cumulative reach")
			stages.append({"tier":tier,"radius":d.radius,"power":d.heal if actor=="healer" else d.damage})
		rows.append({"route":id,"actor":actor,"tiers":stages})
		var actual:Dictionary=m.guardian_stats({"actor":actor,"pad":plain,"id":-1})
		t.verify(actual.radius==sample.radius,actor+" real recruit preview has baseline radius")
	var summoned:=summon_boundary(t,candidate)
	return {"model_id":candidate.id,"real_first_harvest":h0,"observed_stage_vectors":rows,"controlled_summon":summoned,
		"fraction_switch_total":sum_,"fraction_switch_remainder":[rem.x,rem.y],
		"scope":"real opening crop; arithmetic vectors are not victory or natural branch-trigger evidence"}

static func summon_boundary(t, candidate: Dictionary) -> Dictionary:
	# Q08/Q30 use lantern_warden (shell), not a summoner. Exercise the native
	# summon cast in a SEPARATE disposable fixture, never call this a map win,
	# natural encounter, player action or an addition to that map's queue.
	var m=t.model_for(candidate.qid,"N")
	if m==null: return {"error":"no_model"}
	var b:Dictionary=m.state.battle
	b.wave=1 # controlled W2 boundary; do not edit any unit HP, wallets or terrain
	var spec:Dictionary=preload("res://scripts/garden_guard/s7_2_mechanics.gd").boss_spec({"id":"root_caller","tactics_revision":1})
	var emitter:Dictionary={"id":-701,"lane":0,"distance":140.0,"target":-1,"boss":{"id":"root_caller","skill":"summon","phase":1,"summoned":0}}
	m.combat.observation={}
	m.combat.cast_boss(b,emitter,spec,[])
	var children:Array=[]
	for e:Dictionary in b.enemies:
		if int(e.get("summoned_by",0))!=int(emitter.id): continue
		var d:Dictionary=m.definition(e.actor,false)
		var native:=ceili(float(d.hp)*float(e.resolved_factor))
		var expected:=G.ordinary_hp(native,1)
		t.verify(int(e.v5_native_hp)==native and int(e.hp)==expected and int(e.max_hp)==expected,"real summon HP not double-multiplied for "+str(e.actor))
		children.append({"actor":e.actor,"native":native,"actual":int(e.hp),"max":int(e.max_hp)})
	t.verify(children.size()==spec.batches[0].size(),"real root_caller cast produced its configured batch")
	return {"fixture":"isolated native cast at W2; NOT a natural Q-map encounter","children":children}
