extends "res://tests/s7_ordinary_phase2_gate.gd"
## Runtime scene-independent pressure probe. Archive/settlement are tested by the existing
## gates, not replaced; this records actual AI movement, losses and intervals of late pressure.
var geometry: Array = []
var cadence: Dictionary = {}

func simulate_policy(id:String,policy:String)->Dictionary:
	geometry = []
	cadence = {}
	return super.simulate_policy(id,policy)

func observe_tick(m:RefCounted,before:Dictionary)->void:
	super.observe_tick(m,before)
	var b:Dictionary=m.state.battle
	if b.phase!="battle" or b.tick%4!=0:return
	if geometry.is_empty():
		for lane in b.route.paths.size():geometry.append(m.path_length(lane))
	var wave_key:=str(b.wave+1)
	if not cadence.has(wave_key):
		cadence[wave_key]={"samples":0,"quiet":0,"hot":0,"multi_lane":0,"hp_area":0.0,"late_max":0.0}
	var row:Dictionary=cadence[wave_key]
	row.samples+=1
	var occupation:Dictionary={}
	var mass:=0.0
	var close:=0
	for foe in b.enemies:
		if foe.hp<=0 or foe.target!=-1:continue
		var len:float=geometry[foe.lane]
		var progress:float=foe.distance/maxf(len,1)
		if progress<.60:continue
		mass+=float(foe.hp)*clampf((progress-.60)*2.5,0.0,1.0)
		if progress>=.72:close+=1
		occupation[foe.lane]=true
	row.hp_area+=mass*.2
	row.late_max=maxf(row.late_max,mass)
	if close>=3:row.hot+=1
	if occupation.size()>=2:row.multi_lane+=1
	if b.enemies.is_empty() and b.pending.is_empty() and b.get("seed_projectiles",[]).is_empty() and b.get("ember_shots",[]).is_empty():row.quiet+=1

func snapshot(row:Dictionary)->Dictionary:
	var base:=super.snapshot(row)
	var open:Dictionary=row.get("opening",{})
	base["time"]=row.get("seconds",0.0)
	base["cadence"]=cadence.duplicate(true)
	base["goal"]=row.get("goal",{}).get("kind",open.get("goal",""))
	base["goal_result"]=row.get("goal_result","")
	base["crop_income"]=row.get("food_sources",{}).get("harvest",0)
	base["grain_open"]=open.get("runtime_initial_food",0)
	base["grain_end"]=row.get("end_food",0)
	base["growth_spent"]=growth_receipt.get("spent",0)
	base["formations"]=row.get("roster",[])
	base["placements"]=row.get("actions",[]).filter(func(a):return a.action in ["place","move"]).map(func(a):return [a.wave,a.action,a.detail])
	return base
