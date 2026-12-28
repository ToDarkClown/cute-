extends "res://scripts/garden_guard/m13/generated/core/m3_catalog.gd"
## Generated M13 runtime projection; source of truth: tests/m32_catalog.gd
## Isolated P-map catalog. The source, post-R2 and final tables are separate
## objects: no quota, spawn tick or recipe is written into the shipped cache.
const Maps = preload("res://scripts/garden_guard/m13/generated/core/m32_layout.gd")
const Cadres = preload("res://scripts/garden_guard/m13/generated/core/m32_waves.gd")
const R2 = preload("res://scripts/garden_guard/m13/generated/core/t10_r2_wave_design.gd")
const Overlay = preload("res://scripts/garden_guard/m13/generated/core/t10_wave_overlay.gd")
const Gate = preload("res://scripts/garden_guard/s7_sluice.gd")
const Scout = preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
var scenery:="B1"
var row_spec:Dictionary={}
var authored_counts:Array=[]
var r2_counts:Array=[]
var population_audit:Array=[]
var _building:=false

func source_id()->String:
	return Maps.progress_for(sample)

func level(id:String)->Dictionary:
	if sample not in Maps.Samples or id!=source_id():return super.level(id)
	if not load_error.is_empty():return {}
	if not layout.is_empty():return layout.get("level",{})
	if _building:
		load_error="P 图出现递归加载："+sample
		return {}
	_building=true
	var result:=_compile(id)
	_building=false
	if result.is_empty() and load_error.is_empty():load_error="样板没有生成："+sample
	return result

func _compile(id:String)->Dictionary:
	row_spec=Maps.row(sample)
	var raw:Dictionary=shipped_level(id).duplicate(true)
	if raw.is_empty():load_error="缺底本："+id;return {}
	authored_counts=raw.waves.map(func(w):return w.spawns.size())
	if id in Overlay.IDS:
		raw=Overlay.build(raw,wave_trial,pressure)
		R2.apply(raw,r2_density,r2_escort_map)
	r2_counts=raw.waves.map(func(w):return w.spawns.size())
	layout=Maps.build(raw,sample,true,scenery,wave_floor)
	if not layout.get("validation_errors",[]).is_empty() or not layout.has("level"):
		load_error="布局无效："+sample+" "+str(layout.get("validation_errors",[]))
		return {}
	if layout.get("scenery","")!=scenery:
		load_error="景群版本错配：请求 "+scenery+"，实际 "+str(layout.get("scenery","未声明"))
		return {}
	var stage:Dictionary=layout.level
	stage.m3_free_army=true
	stage.m3_lane_labels=layout.lane_meta.map(func(lane):return str(lane.label))
	if sample=="P03":
		stage.frontline_outpost.lane=0
		# Keep the shipped early-scout spec/decoder, and the B1 historical elbow.
		# Current B2 sets the real scout distance before the first battle checkpoint.
		stage.frontline_outpost.position_ratio=(6.5 if scenery=="B2" else 5.0)/38.0
		if scenery=="B2" and wave_floor:layout.trial_outpost_progress=19.5/38.0
	if sample=="P06":
		stage.recipe.sluice_fork=[5,4]
		stage.recipe.wetland_cells=[[6,6],[7,6]]
	if sample=="P11":
		stage.mechanics.briefing="运菜车走七站。开战前沿下一站布防，留伙伴照应追兵。"
	if sample=="P10":
		for wave:Dictionary in stage.waves:
			if str(wave.name).contains("换位"):wave.name=str(wave.name).replace("换位","布防")
	var status:=Cadres.apply(stage,sample,band,row_spec,wave_floor)
	load_error=str(status.error)
	population_audit=status.audit
	if not load_error.is_empty():return {}
	if wave_floor and scenery=="B2":
		var receipt:=CurrentFloor.apply(stage,layout.paths)
		load_error=receipt.error;floor_audit=receipt.waves
		if not load_error.is_empty():return {}
		for i in floor_audit.size():
			var a:Dictionary=population_audit[i]
			a["floor"]=floor_audit[i];a.planned=floor_audit[i].planned;a.potential+=floor_audit[i].added
			for r:Dictionary in stage.waves[i].spawns:
				if r.get("m3_floor_added",false):a.quota[int(r.lane)]+=1;a.enemies[r.enemy]=int(a.enemies.get(r.enemy,0))+1
	if sample=="P04":load_error=CounterRaid.check_level(stage)
	if sample=="P03" and (not Scout.authored_valid(stage) or int(stage.frontline_outpost.hp)!=42):load_error="P03 前哨配置无效"
	if sample=="P06" and not Gate.valid_level(stage,layout.paths):load_error="P06 原版水闸白名单/支路/湿地/波表验证未通过"
	if sample=="P08" and stage.mechanics.get("orders",{})!={"leafy":2,"daikon":1}:load_error="P08 订单错误"
	if sample=="P10":
		if stage.goal!="dual" or layout.paths[0][-1]!=[9,2] or layout.paths[1][-1]!=[4,5]:load_error="P10 双筐目标错位"
		var tips:Array=[]
		for a:Dictionary in population_audit:
			var d:int=int(a.quota[0])-int(a.quota[1])
			tips.append("两筐同时承压" if absi(d)<=1 else ("上方粮筐压力较高" if d>0 else "下方粮筐压力较高"))
		stage.mechanics.dual.pressure=tips
	if sample=="P11":
		var escort:Dictionary=stage.mechanics.get("escort",{})
		if int(escort.get("hp",0))!=14 or int(escort.get("speed",0))!=58 or escort.get("stops",[]).size()!=7:load_error="P11 护送参数错误"
		else:
			for i in 7:
				if not is_equal_approx(float(escort.stops[i].progress),float(R2.STATIONS[i][0])/26.0) or int(escort.stops[i].wait_ticks)!=int(R2.STATIONS[i][1]):load_error="P11 第%d站不符"%(i+1)
	if sample=="P12":
		if not "low_fog" in stage.mechanics.rules or stage.mechanics.boss.id!="lantern_warden":load_error="P12 首领或低雾丢失"
		for i in stage.waves.size():
			if stage.waves[i].spawns.filter(func(s):return s.get("boss",false)).size()!=(1 if i==5 else 0):load_error="P12 首领出现波次或数量错误"
	return {} if not load_error.is_empty() else stage
