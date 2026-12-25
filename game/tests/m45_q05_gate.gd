extends RefCounted
## Q05 isolated adapter for the unmodified formal G124-r5 native mechanism.
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")

static func xy(k:int)->Array:
	return [k%15,floori(k/15.0)]

static func cells_from(items:Array)->Array:
	var out:Array=[]
	for k:Variant in items:
		if not k is int or int(k)<0 or int(k)>=120:return []
		out.append(xy(int(k)))
	return out

static func prepare(stage:Dictionary,spec:Dictionary,opt:Dictionary,special:Dictionary)->String:
	if stage.id!="G124" or not Gate.allowed_auto(stage) or stage.get("sluice_revision",0)!=Gate.AUTO_REVISION:return "Q05 requires true G124-r5 sluice source"
	if special.get("kind","")!="sluice" or special.get("policy","")!="two-inlet-four-lane-v1" or spec.get("P",[]).size()!=4:return "Q05 missing native four-trace gate topology"
	var k:Variant=special.get("fork_cell",-1)
	if not k is int or int(k)<0 or int(k)>=120:return "Q05 invalid real fork cell"
	var wet:Array=cells_from(special.get("wetland_cells",[]))
	if wet.size()!=2:return "Q05 missing actual wetland cells"
	var cfg:Array=special.get("schedule",[])
	if cfg.size()!=stage.waves.size():return "Q05 missing one schedule per actual wave"
	opt.wetland_cells=wet.duplicate(true)
	stage.recipe.sluice_fork=xy(int(k))
	stage.sluice_labels=special.get("labels",[]).duplicate(true)
	stage.sluice_waves=cfg.duplicate(true)
	stage.allow_gate_switch=false
	return ""

static func finish(stage:Dictionary,layout:Dictionary,special:Dictionary)->String:
	if not Gate.allowed_auto(stage):return "Q05 source mechanism white-list mismatch"
	stage.recipe.sluice_fork=xy(int(special.fork_cell))
	stage.recipe.wetland_cells=cells_from(special.wetland_cells)
	stage.sluice_waves=special.schedule.duplicate(true)
	stage.sluice_labels=special.labels.duplicate(true)
	if not Gate.valid_level(stage,layout.paths):return "Q05 formal two-inlet geometry / wetland / wave schedule refused"
	var labels:Array=[]
	for i in layout.lane_meta.size():
		labels.append(("北门" if i%2==0 else "南门")+" · "+str(stage.sluice_labels[floori(i/2.0)]))
		layout.lane_meta[i].label=labels[-1]
	stage.m3_lane_labels=labels
	layout.special=special.duplicate(true)
	return ""

## Controlled strongest all-lane shared-position single-defender *falsification*,
## never described as exhaustive optimal-player search. Natural crops and legal
## improvements allowed, location fixed, no added HP/resources/actors.
static func single_seat_qa(t,c:Dictionary)->Dictionary:
	var m=t.model_for("","N")
	var lay:Dictionary=m.m1_layout();var b:Dictionary=m.state.battle
	var best_score:=-1.0;var seat:=-1;var picked:=""
	for site:Dictionary in c.report.heat:
		var k:int=site.cell
		if not lay.cell_to_pad.has(k):continue
		var pad:int=lay.cell_to_pad[k]
		for actor:String in ["bigmouth","longneck","mushroom","deepseek","claude"]:
			var meta:Dictionary=site.by_actor.get(actor,{})
			if meta.is_empty() or not m.can_recruit(actor) or m.placement_error(actor,pad)!="":continue
			var stats:Dictionary=m.guardian_stats({"actor":actor,"pad":pad,"hp":1,"id":-1})
			var covers:Array=meta.cover
			var work:float=float(stats.get("damage",0))/maxf(1.0,float(stats.get("interval_ticks",24)))
			if actor=="mushroom":work*=1.9
			elif actor=="deepseek":work*=1.25
			var weak:float=float(covers.min());var mean:float=0.0
			for r in covers:mean+=float(r)/covers.size()
			var grade:=maxf(.05,work)*(.65*weak+.35*mean)
			if grade>best_score:best_score=grade;seat=k;picked=actor
	if seat<0:return {"scope":"single-seat screen","error":"no candidate for strongest shared seat"}
	var p=preload("res://tests/m32_test_policy.gd")
	var rows:Array=[];var purchases:=0
	for wi in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		var old_hp:int=b.hp;var moves:Array=[]
		p.tend(m,wi,"spread",moves)
		if wi==0:
			if not m.place(picked,lay.cell_to_pad[seat]):return {"scope":"single-seat screen","error":"legal seat placement rejected"}
			purchases+=1
		elif b.guardians.size()==1:
			var g:Dictionary=b.guardians[0]
			if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):moves.append(["evolve",m.tier(g.id)])
		if not m.start_wave():
			return {"scope":"single-seat screen","actor":picked,"seat":seat,"failed_to_start_wave":wi+1,"rows":rows,"terminal":b.phase}
		var ticks:=0;var peak:=0
		while b.phase=="battle" and ticks<4800:
			m.tick();ticks+=1;peak=maxi(peak,b.enemies.size())
		var after_battle_hp:int=b.hp
		var cards:Array=p.cards(t,m,"spread")
		b=m.state.battle
		rows.append({"wave":wi+1,"hp_before":old_hp,"after_battle":after_battle_hp,"hp_after_prep":b.hp,"phase":b.phase,"ticks":ticks,"peak":peak,"moves":moves,"cards":cards})
		if ticks>=4800:break
	var passed:bool=b.phase=="victory"
	t.verify(not passed,"actual strongest all-lane shared-seat nominee alone does not win all gate states")
	return {"scope":"one nominated shared seat; normal grain, real crops, cards and legal single-instance evolutions; no added guardians or skills; not exhaustive optimization",
		"actor":picked,"seat":seat,"score":best_score,"guard_purchases":purchases,"rows":rows,"terminal":b.phase,"all_states_win":passed}
