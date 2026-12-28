extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m67_special.gd
## Signed G-candidate mechanism adapter. Only loaded when M67 session isolation
## and snapshot identity are present; original Q validation stays enabled.
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
const Rules=preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Q06=preload("res://scripts/garden_guard/m13/generated/core/m45_q06.gd")
const Q07=preload("res://scripts/garden_guard/m13/generated/core/m45_q07.gd")
const Words=preload("res://scripts/garden_guard/m13/generated/core/m45_goal_words.gd")
const Effective=preload("res://scripts/garden_guard/m13/generated/core/m45_effective.gd")
static func xy(k:int)->Array:return [k%15,k/15]
static func template(stage:Dictionary,c:Dictionary,e:Dictionary)->String:
	if c.id!=stage.id or e.get("m67",{}).get("identity")!=c.id:return "M67 unsigned stage"
	var kind:String=c.goal.kind
	var native_goal:String=str(stage.get("goal",""))
	var sp:Dictionary=e.goal.special
	var old:Dictionary=stage.get("mechanics",{}).duplicate(true)
	var waves:Array=c.wave.waves
	var original_waves:Array=stage.waves
	stage.waves=[]
	for w:Dictionary in waves:
		var i:=int(w.wave)-1
		var native:Dictionary=original_waves[mini(i,original_waves.size()-1)].duplicate(true)
		native.name=str(w.get("name","第%d波"%int(w.wave)))
		if "--m9" in OS.get_cmdline_user_args() and not e.get("m9",{}).is_empty():
			native.wave=int(w.wave)
		native.spawns=w.spawns.duplicate(true)
		native.erase("pressure_focus")
		native.erase("resolved_threat")
		stage.waves.append(native)
	var authored_outpost:Dictionary=stage.get("frontline_outpost",{}).duplicate(true)
	stage.erase("frontline_outpost")
	stage.erase("counterraid")
	stage.erase("sluice_revision")
	stage.erase("sluice_waves")
	stage.erase("sluice_labels")
	stage.allow_gate_switch=false
	stage.goal="dual" if kind=="dual" else "escort" if kind=="escort" else "harvest" if kind=="harvest" else "survive"
	stage.erase("mechanics")
	var m:Dictionary={"version":1,"briefing":str(c.brief.get("intent","守住萝卜仓")),"rules":[]}
	if kind=="outpost":
		# Keep native authored HP/melee/period and the valid non-wallet quote.
		# The 1,000 coin isolated payment is independently settled in M45.
		if authored_outpost.is_empty():
			var source:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_s7/s7_3/region-01/g010.json"))
			if not source is Dictionary or not source.has("frontline_outpost"):return "M67 outpost source absent"
			authored_outpost=source.frontline_outpost.duplicate(true)
		stage.frontline_outpost=authored_outpost
		if not c.goal.get("outpost",{}).is_empty():
			stage.frontline_outpost.lane=int(c.goal.outpost.lane)
	elif kind=="dual":
		m.dual=old.get("dual",{"names":["上筐","下筐"],"pressure":[]})
	elif kind=="harvest":
		# Five first-generation harvest stages use the native two-harvest goal;
		# an empty fabricated order list would change their success predicate.
		if old.has("orders") or sp.has("orders"):
			var orders:Variant=old.get("orders",sp.get("orders",{}))
			if not orders is Dictionary or orders.is_empty():return "M67 订单配置无效"
			m.orders=orders.duplicate(true)
		elif native_goal!="harvest":return "M67 缺少真实收获目标"
	elif kind=="escort":
		m.escort={"lane":0,"hp":14,"speed":58,"stops":[]}
	elif kind=="boss":
		var b:Dictionary=sp.get("boss",{})
		if Rules.boss_definition(str(b.get("id",""))).is_empty():return "M67 未登记首领"
		m.boss={"id":b.id,"hp":int(b.hp)}
		if Rules.BOSS_TACTICS.has(b.id):m.boss.tactics_revision=1
		m.rules=sp.get("rules",[]).duplicate(true)
		m.briefing=Rules.boss_spec(m.boss).get("description",m.briefing)
	elif kind=="sluice":
		stage.sluice_revision=Gate.AUTO_REVISION
		if "wetland" not in stage.enabled_terrain:stage.enabled_terrain.append("wetland")
		m.rules=["rain_channels"]
	elif kind=="counterraid":
		var targets:Array=[]
		var wave:=-1
		for t:Dictionary in e.native.counterraid:
			var i:=targets.size()
			targets.append({"id":t.id,"enemy":t.enemy,"lane":int(t.lane),"count":2,
				"name":Words.nest_name(i),"route":Words.entrance_name(i),"threat":Raid.enemy_label(t.enemy)})
			if wave>=0 and wave!=int(t.wave):return "M67 窝点波次不同"
			wave=int(t.wave)
		if targets.size()!=2:return "M67 窝点数量错误"
		stage.trial_counterraid={"version":1,"wave":wave,"look":"winter" if c.brief.region=="snow" else "spring","onboard":true,"targets":targets}
		stage.counterraid=stage.trial_counterraid.duplicate(true)
	# Ordinary terrain and goal are orthogonal to the selected visual region.
	if m.size()>3 or not m.rules.is_empty():stage.mechanics=m
	return ""

static func prepare(stage:Dictionary,spec:Dictionary,opt:Dictionary,special:Dictionary)->String:
	match str(special.get("kind","")):
		"dual":return Q06.prepare(stage,spec,opt,special)
		"escort":return Q07.prepare(stage,spec,opt,special)
		"sluice":
			if spec.P.size()!=4 or special.get("wetland_cells",[]).size()!=2:return "M67 水闸签名几何无效"
			opt.wetland_cells=special.wetland_cells.map(func(k):return xy(int(k)))
			stage.recipe.sluice_fork=xy(int(special.fork_cell))
			stage.sluice_waves=special.schedule.duplicate(true)
			stage.sluice_labels=special.labels.duplicate(true)
		"counterraid":
			if spec.P.size()!=2 or special.markers.size()!=2:return "M67 窝点真实入口无效"
			for i in 2:
				var p:Array=spec.P[i][0]
				if special.markers[i].cell!=int(p[0])+15*int(p[1]):return "M67 巢穴不在入口"
	return ""

static func finish(stage:Dictionary,layout:Dictionary,special:Dictionary)->String:
	match str(special.get("kind","")):
		"dual":return Q06.finish(stage,layout,special)
		"escort":
			if stage.mechanics.escort.get("schedule_mode","")!="seven_waves_four_segments":return "M67 需四段护送"
			if "--m9" in OS.get_cmdline_user_args():
				var cfg:Dictionary=stage.mechanics.escort
				if not cfg.get("m9_extended_escort",false) or not Effective.approx_value(cfg.wave_plan,special.wave_plan):return "M9 护送签名波次未接入"
			var a:Array=special.get("ambushes",[])
			for w in stage.waves.size():
				for r:Dictionary in stage.waves[w].spawns:
					if not r.has("ambush_progress"):continue
					if not a.any(func(v):return int(v.wave)==w+1 and int(v.at_tick)==int(r.at_tick) and int(v.warning_tick)==int(r.at_tick)-60 and absf(float(v.progress)-float(r.ambush_progress))<.000001):
						return "M67 伏击缺少3秒预警"
			layout.escort_stations=special.stations.duplicate(true)
			layout.escort_wave_plan=special.wave_plan.duplicate(true)
		"sluice":
			var l:Array=layout.paths
			if l.size()!=4 or l[0][0]==l[1][0] or l[0][0]!=l[2][0] or l[1][0]!=l[3][0]:return "M67 水闸两口四路不符"
			for i in layout.lane_meta.size():
				layout.lane_meta[i].label=("北门" if i%2==0 else "南门")+" · "+str(stage.sluice_labels[i/2])
			stage.m3_lane_labels=layout.lane_meta.map(func(row):return row.label)
		"counterraid":
			var w:Dictionary=stage.waves[int(stage.counterraid.wave)-1]
			if w.spawns.size()<17:return "M67 拆窝后不足15"
			layout.q04_nests=special.markers.duplicate(true)
		"boss":
			var n:=0
			for w in stage.waves.size():
				for r:Dictionary in stage.waves[w].spawns:
					if not r.get("boss",false):continue
					n+=1
					if w+1!=int(special.boss_wave) or layout.lane_meta[int(r.lane)].length not in range(33,38):return "M67 首领实际路长或波次无效"
			if n!=1:return "M67 首领唯一性"
	return ""
