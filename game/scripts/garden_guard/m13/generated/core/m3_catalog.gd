extends "res://scripts/garden_guard/m13/generated/core/t10_wave_overlay.gd"
## Generated M13 runtime projection; source of truth: tests/m3_catalog.gd
## Single-sample overlay. Never writes to the campaign index, editor overrides, or disk.
const LayoutBuilder = preload("res://scripts/garden_guard/m13/generated/core/m3_layout.gd")
const WaveBuilder = preload("res://scripts/garden_guard/m13/generated/core/m3_waves.gd")
const SAMPLES := ["S0","S1","S2","S3","S3i","TN","TS","TW"]
const CurrentFloor=preload("res://scripts/garden_guard/m13/generated/core/m3_wave_floor.gd")
var wave_floor:=false
var floor_audit:Array=[]
var sample := ""
var band := "L"
var mix := "base"
var pattern := "standard"
var free_army := true
var layout:Dictionary = {}
var load_error := ""

func source_id()->String:
	return "G105" if sample=="S1" else "G134"

func level(id:String)->Dictionary:
	var original:Dictionary=super.level(id)
	if id!=source_id() or sample not in SAMPLES or original.is_empty():return original
	if layout.is_empty():
		layout=LayoutBuilder.build(original,sample)
		var errors:Array=layout.get("validation_errors",[])
		if layout.is_empty() or not errors.is_empty() or not layout.has("level"):
			load_error="地图 %s 无法载入：%s" % [sample,"；".join(errors)]
			return {}
		var result:Dictionary=layout.level
		# Use the R2 source tables as input; never write to their caches.
		if sample in LayoutBuilder.Technical:
			# A QA-only one-lane geometry case: use actual enemies, never create
			# a second, invisible lane from the borrowed G134 schedule.
			for wave:Dictionary in result.waves:
				wave.erase("pressure_focus")
				for spawn:Dictionary in wave.spawns:spawn.lane=0
		else:
			WaveBuilder.apply(result,sample,band,mix,pattern)
		result["m3_free_army"]=free_army
		result["m3_lane_labels"]=layout.lane_meta.map(func(lane):return str(lane.label))
		load_error=check_wave_overlay(result)
		if load_error.is_empty() and wave_floor and sample not in LayoutBuilder.Technical:
			var receipt:=CurrentFloor.apply(result,layout.paths)
			load_error=receipt.error;floor_audit=receipt.waves
	if not load_error.is_empty():return {}
	return layout.level

func check_wave_overlay(stage:Dictionary)->String:
	var target:Array=WaveBuilder.targets(sample,band)
	var lanes:int=layout.paths.size()
	if sample not in LayoutBuilder.Technical and target.size()!=stage.waves.size():return "关卡波数不匹配"
	for i in stage.waves.size():
		var rows:Array=stage.waves[i].spawns
		if rows.is_empty() or (not wave_floor and rows.size()>80) or int(rows[0].at_tick)!=0:return "怪潮开场数据无效 · 波 "+str(i+1)
		if not target.is_empty() and (rows.size()<int(target[i]) if wave_floor else rows.size()!=int(target[i])):return "怪潮数量不匹配 · 波 "+str(i+1)
		var last:=-1;var potential:=rows.size();var elites:=0
		for row:Dictionary in rows:
			var t:int=row.at_tick
			if t<last or t<0 or t>3600 or int(row.lane)<0 or int(row.lane)>=lanes:return "怪物路径或出场顺序无效 · 波 "+str(i+1)
			last=t
			if row.enemy=="sprout_slime":potential+=2
			if row.get("elite",false):elites+=1
			if row.has("throw_damage") or row.has("throw_armor") or row.enemy==Balance.SHELL_THROWER:
				if not Balance.valid_throw_spawn(stage,i+1,row):return "远投参数无效 · 波 "+str(i+1)
		if (not wave_floor and potential>56) or elites>1:return "怪潮超过安全边界 · 波 "+str(i+1)
	return ""
