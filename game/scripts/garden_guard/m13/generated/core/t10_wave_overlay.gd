extends "res://scripts/garden_guard/s5_campaign_catalog.gd"
## Generated M13 runtime projection; source of truth: tests/t10_wave_overlay.gd
## Trial-session catalog only. No editor overrides, disk writes or changes to formal history.
## Each recipe references a finite slice from one original wave, never duplicates a unit.
const PLAN := {
	"G017":[[0,0,3,"北埂试探","patrol"],[0,3,-1,"南埂绕行","rush"],[1,0,-1,"围住投筐手","rush"],[2,0,-1,"收菜与开箱","patrol"],[3,0,-1,"两埂合击","concentrated"]],
	"G134":[[0,0,5,"先守两埂","patrol"],[0,5,-1,"紧跟前排","swarm"],[1,7,-1,"护住投手","support"],[2,0,-1,"收成后的突围","offset"],[1,0,7,"成团过埂","swarm"],[3,0,-1,"两路压仓","armor"]],
	"G200":[[0,0,2,"探雾","patrol"],[0,2,-1,"绕壳","rush"],[1,0,3,"打散医队","support"],[1,3,-1,"收成整队","patrol"],[3,0,4,"前锋会合","swarm"],[2,0,-1,"雾中首领","boss"],[3,4,-1,"拦下护投队","armor"]],
	"G201":[[0,0,2,"田口装车","escort"],[0,2,-1,"送过短坡","escort"],[1,0,3,"桥头追兵","escort"],[1,3,-1,"歇脚换守","escort"],[2,0,2,"拦下追车队","escort"],[2,2,4,"后排护车","escort"],[2,4,-1,"护车卸货","escort"]],
	"G278":[[0,0,-1,"分守两筐","patrol"],[1,0,-1,"重壳过埂","armor"],[2,0,-1,"两岸错锋","offset"],[3,0,7,"收菜换位","armor"],[3,7,-1,"集中截击","concentrated"],[4,0,-1,"双筐决战","concentrated"]],
	"G300":[[0,0,5,"三埂引流","patrol"],[0,5,-1,"换守快客","rush"],[1,0,-1,"拆散医队","support"],[2,0,-1,"换位护后排","offset"],[4,0,7,"拦下重壳","armor"],[3,0,-1,"古根唤伴","boss"],[4,7,-1,"两翼收尾","swarm"]]}
const IDS := ["G017","G021","G134","G200","G201","G278","G300"]
const CHOICE := {"G017":[1],"G021":[1],"G134":[1,3],"G200":[1,3,4],"G201":[1,3,4],"G278":[1,2,4],"G300":[1,3,4]}
const STOPS := [[.16,15,"田口装车"],[.333,19,"装载站"],[.46,15,"木桥东"],[.58,15,"田间歇脚处"],[.667,20,"中转站"],[.82,15,"仓前弯道"],[1.0,21,"终点卸货"]]
var wave_trial := false
var pressure := "base"
var r2_density := false
var r2_escort_map := false
var variants := {}

func level(id:String)->Dictionary:
	var original:Dictionary=super.level(id)
	if id not in IDS or original.is_empty() or (not wave_trial and pressure=="base" and not r2_density and not (r2_escort_map and id=="G201")):return original
	var key:=[id,wave_trial,pressure,r2_density,r2_escort_map]
	if not variants.has(key):
		var overlay:=build(original,wave_trial,pressure)
		preload("res://scripts/garden_guard/m13/generated/core/t10_r2_wave_design.gd").apply(overlay,r2_density,r2_escort_map)
		variants[key]=overlay
	return variants[key]

static func build(original:Dictionary,extend:bool,mode:String)->Dictionary:
	var l:Dictionary=original.duplicate(true)
	if l.id not in IDS:return l
	if extend and PLAN.has(l.id):
		var waves:Array=[]
		for part in PLAN[l.id]:
			var source:Dictionary=original.waves[part[0]]
			var wave:Dictionary=source.duplicate(true)
			var group:Array=wave.spawns.slice(part[1],wave.spawns.size() if part[2]<0 else part[2])
			var start:int=group[0].at_tick
			# Preserve the native deploy queue, lanes, boss and all throw/cart attributes.
			var scale:float=.86 if group.size()>4 else .74
			if l.id=="G134" and waves.size() in [1,3,4]:scale=.55
			for s in group:s.at_tick=roundi((s.at_tick-start)*scale)
			wave.merge({"name":part[3],"formation":part[4],"wave":waves.size()+1,"spawns":group},true)
			wave.erase("resolved_threat") # old sum belongs to the unsplit source
			waves.append(wave)
		l.waves=waves
		if l.id=="G201":
			l.mechanics.escort.stops=[]
			for p in STOPS:l.mechanics.escort.stops.append({"progress":p[0],"wait_ticks":p[1],"name":p[2]})
	if mode in ["replace","add"]:_pressure(l,mode,original)
	if l.goal=="dual" and (extend or mode!="base"):
		var labels:Array=[]
		for w in l.waves:
			var sides:=[0,0]
			for s in w.spawns:sides[int(s.lane)%2]+=1
			labels.append("两侧来敌相近" if absi(sides[0]-sides[1])<=1 else ("上方粮筐压力较高" if sides[0]>sides[1] else "下方粮筐压力较高"))
		l.mechanics.dual.pressure=labels
	return l

static func _pressure(l:Dictionary,mode:String,original:Dictionary)->void:
	# Keep W1, a recovery wave, and each boss's own entrance unchanged. No conditional
	# encounters based on the actual hand. Ranged partners take separated openings.
	var shell:Dictionary={"enemy":"shell_thrower","throw_damage":10}
	for w in original.waves:
		var i:int=w.spawns.find_custom(func(s):return s.enemy=="shell_thrower")
		if i<0:continue
		shell=w.spawns[i].duplicate(true)
		break
	shell.erase("at_tick");shell.erase("lane");shell.erase("cart_hunter")
	var short:bool=l.waves.size()<5
	var shell_index:int=l.waves.size()-1 if l.id=="G201" else (2 if l.id!="G021" else 3)
	if l.id=="G201" and short:shell_index=1
	var ember_index:int=1 if l.id in ["G021","G134","G278","G300"] or short else l.waves.size()-3
	if l.id=="G021":ember_index=4 # retains the W2 first encounter by itself
	_insert(l,shell_index,shell,mode,0)
	if l.id!="G017":
		_insert(l,ember_index,{"enemy":"chestnut_slinger"},mode,1)
		if l.waves.size()>=5 and l.id!="G021":
			_insert(l,l.waves.size()-1,{"enemy":"chestnut_slinger"},mode,1)
	if int(str(l.id).substr(1))>=100 and l.waves.size()>=5:
		_insert(l,l.waves.size()-1,shell,mode,0)

static func _insert(l:Dictionary,index:int,def:Dictionary,mode:String,side:int)->void:
	var w:Dictionary=l.waves[clampi(index,0,l.waves.size()-1)]
	if w.spawns.any(func(s):return s.get("boss",false)):
		# Short original boss tables can put a commander in exactly the planned
		# pressure slot. Move that experiment to a real nonboss queue, not the boss.
		for j in range(l.waves.size()-1,0,-1):
			var alt:Dictionary=l.waves[j]
			if not alt.spawns.any(func(s):return s.get("boss",false)):
				w=alt
				break
		if w.spawns.any(func(s):return s.get("boss",false)):return
	var eligible:Array=[]
	for i in w.spawns.size():
		var s:Dictionary=w.spawns[i]
		if s.enemy in ["shell_thrower","chestnut_slinger"] or s.get("cart_hunter",false) or s.get("elite",false) or s.has("ambush_progress"):continue
		eligible.append(i)
	if eligible.is_empty():return
	var existing:Array=w.spawns.filter(func(s):return s.enemy==def.enemy)
	# Prefer a companion lane, then the spawn furthest from existing same-lane ranged.
	# In direct-add mode use the same position as the replace control, but retain its unit.
	var best:int=eligible[0]
	var best_score:float=-INF
	for i in eligible:
		var s=w.spawns[i]
		var d:float=160.
		for other in existing:
			if other.lane==s.lane:d=minf(d,absf(s.at_tick-other.at_tick))
		var score:float=d+minf(30.,s.at_tick)*.2+float(int(s.lane)%2==side)*.1
		if score>best_score:best=i;best_score=score
	var src=w.spawns[best]
	var replacement:Dictionary=def.duplicate(true)
	replacement.lane=src.lane
	replacement.at_tick=src.at_tick
	if mode=="replace":w.spawns[best]=replacement
	else:
		replacement.at_tick+=8
		for other in existing:
			if other.lane==replacement.lane and absi(other.at_tick-replacement.at_tick)<42:replacement.at_tick=maxi(replacement.at_tick,other.at_tick+42)
		w.spawns.append(replacement)
		w.spawns.sort_custom(func(a,b):return a.at_tick<b.at_tick)
	w.erase("resolved_threat")
