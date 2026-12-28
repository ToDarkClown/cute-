extends RefCounted
## Generated M13 runtime projection; source of truth: tests/t10_r2_wave_design.gd
## R2 non-tutorial representative waves only. Read-only authored data, no saves.
const TARGETS := {
	"G017":[8,10,12,9,14],"G021":[9,12,9,14,15],
	"G134":[10,14,12,9,16,18],"G200":[10,13,12,10,17,18,15],
	"G201":[8,11,13,10,15,16,18],"G278":[11,15,16,11,18,20],
	"G300":[12,15,17,12,19,21,18]}
# Distances in 56px road cells; the cart's native speed, hitbox and HP are unchanged.
const CART := [[0,2],[3,2],[3,6],[7,6],[7,1],[11,1],[11,4],[14,4]]
const RIDGE := [[0,0],[9,0],[9,3],[13,3],[13,4],[14,4]]
const PADS := [[1,1],[2,3],[2,5],[4,5],[5,7],[6,5],[8,4],[6,2],[8,2],[10,2],[12,2],[10,5],[13,5],[12,0]]
const STATIONS := [
	[3,22,"驿口装车","东坡启程"],[7,35,"南坡草棚","沿坡追车"],
	[11,39,"河湾桥头","桥前夹击"],[16,24,"北坡茶摊","短歇换防"],
	[20,45,"岭顶粮栈","岔路合围"],[23,53,"下岭转运台","急弯伏兵"],
	[26,60,"终仓卸货","两口夺仓"]]
const GAP := [9,12,10,16,9,8,8]
# All ambush rows below are ordinary actors using native, visible 60-tick warning.
# An empty station is intentional: W4 leaves an opportunity to gather/relocate.
const AMBUSHES := {1:[[60,0.243]],2:[[62,0.390]],4:[[60,0.714],[72,0.744]],
	5:[[60,0.867],[70,0.882]],6:[[60,0.916],[68,0.92]]}

static func apply(l:Dictionary, density:bool, escort_map:bool)->void:
	if not TARGETS.has(l.id) or l.get("intro_course",false):return
	var convoy:bool=l.id=="G201" and escort_map
	if convoy:_map(l)
	if density:
		for i in l.waves.size():_populate(l,i,convoy)
	elif convoy:
		# Geometry-only A/B. Keep number, species and all special rows.
		for i in l.waves.size():
			var rows:Array=l.waves[i].spawns
			for j in rows.size():
				if i>=2 and j%2==1 and not rows[j].get("cart_hunter",false):rows[j].lane=1
	if density and l.goal=="dual":
		var labels:Array=[]
		for wave in l.waves:
			var up:int=wave.spawns.filter(func(s):return int(s.lane)%2==0).size()
			var diff:int=2*up-wave.spawns.size()
			labels.append("两筐同时承压" if absi(diff)<=1 else ("上方粮筐压力较高" if diff>0 else "下方粮筐压力较高"))
		l.mechanics.dual.pressure=labels

static func _station_index(i:int,waves:int)->int:
	return roundi(float(i)*6.0/maxi(1,waves-1))

static func _map(l:Dictionary)->void:
	l.recipe.variants[0].paths=[CART.duplicate(true),RIDGE.duplicate(true)]
	l.recipe.pad_cells=PADS.duplicate(true)
	l.recipe.facility_cells=[[3,5],[9,2]]
	l.recipe.highground_pad=7
	var desc:="车从南坡绕到北岭。桥头和岭顶会有伏兵；上方岔路通向终仓，后半程要留人守岔口。"
	l.strategy_hint=desc;l.note=desc;l.mechanics.briefing=desc
	var stops:Array=[]
	for i in l.waves.size():
		var station:Array=STATIONS[_station_index(i,l.waves.size())]
		stops.append({"progress":float(station[0])/26.0,"wait_ticks":station[1],"name":station[2]})
		l.waves[i].name=station[3]
	l.mechanics.escort.stops=stops

static func _populate(l:Dictionary,i:int,convoy:bool)->void:
	var w:Dictionary=l.waves[i]
	var rows:Array=w.spawns
	var original_count:=rows.size()
	var index:=_station_index(i,l.waves.size())
	var targets:Array=TARGETS[l.id]
	var target:int=maxi(original_count,targets[roundi(float(i)*(targets.size()-1)/maxi(1,l.waves.size()-1))])
	var extra:=target-original_count
	var lanes:int=l.recipe.variants[0].paths.size()
	var ambush:Array=AMBUSHES.get(index,[]) if convoy else []
	var gap:int=GAP[index]
	var original_end:int=rows[-1].at_tick
	var window:int=maxi(original_end,roundi(float(extra)*gap)+24)
	# Two/three compact formations around actual authored anchors. No HP multiplier,
	# no farms/choices consumed and no duplicated elites, ranged attacks or bosses.
	for j in extra:
		var actor:="armadillo" if (j+index)%4==1 else "slime"
		var packs:=3 if target>=15 or w.spawns.any(func(s):return s.get("boss",false)) else 2
		var per_pack:=ceili(float(extra)/packs)
		var packet:=floori(float(j)/per_pack)
		var t:=6+roundi(float(packet)*maxi(8,window-(per_pack-1)*gap-6)/maxi(1,packs-1))+(j%per_pack)*gap
		var lane:int=rows[mini(original_count-1,roundi(float(packet)*(original_count-1)/maxi(1,packs-1)))].lane
		if convoy:
			if index in [2,4,5,6] and (packet%2==1 or (index==6 and j%3==1)):lane=1
		elif lanes>1 and not w.has("pressure_focus") and i>0 and packet==packs-1 and target>=14:
			lane=(lane+1)%lanes
		var e:={"at_tick":t,"enemy":actor,"lane":lane,"r2_source":"density"}
		if j<ambush.size():
			e.merge({"at_tick":ambush[j][0],"lane":0,"cart_hunter":true,"ambush_progress":ambush[j][1]},true)
		rows.append(e)
	rows.sort_custom(func(a,b):return a.at_tick<b.at_tick)
	w.erase("resolved_threat")
