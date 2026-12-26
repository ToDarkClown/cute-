extends RefCounted
## Q08 uses the original G200 survivor and its native low_fog / Lantern Warden
## combat logic. In Trial v4, isolated Q boss maps may override boss HP within
## legal native bounds ([60, 1600], e.g. 590 -> 944) while keeping formal files untouched.

static func _valid_native(stage:Dictionary,expected_hp:int=-1)->bool:
	var mech:Dictionary=stage.get("mechanics",{})
	var boss:Dictionary=mech.get("boss",{})
	var hp:int=int(boss.get("hp",0))
	var hp_ok:bool=(hp==expected_hp) if expected_hp>0 else (hp>=60 and hp<=1600)
	return stage.get("id")=="G200" and stage.get("goal")=="survive" and "low_fog" in mech.get("rules",[]) and boss.get("id")=="lantern_warden" and hp_ok and int(boss.get("tactics_revision",0))==1 and stage.get("waves",[]).size()==7

static func source_boss(stage:Dictionary)->Dictionary:
	var boss:Dictionary={}
	for i in stage.get("waves",[]).size():
		for ev:Dictionary in stage.waves[i].spawns:
			if not ev.get("boss",false):continue
			if i!=5 or not boss.is_empty() or ev.get("enemy")!="shell_slime":return {}
			boss=ev
	return boss

static func prepare(stage:Dictionary,spec:Dictionary,_opt:Dictionary,special:Dictionary)->String:
	if not _valid_native(stage,590) or source_boss(stage).is_empty():
		return "Q08 native G200 lantern warden / low fog / seven-wave source required"
	if special.get("kind")!="boss" or special.get("boss_wave")!=6 or special.get("cleanup_wave")!=7 or special.get("rules")!=["low_fog"]:
		return "Q08 special diagram changed native encounter"
	var sp_boss:Dictionary=special.get("boss",{})
	var native_boss:Dictionary=stage.mechanics.boss
	var trial_hp:int=int(sp_boss.get("hp",0))
	if sp_boss.get("id")!=native_boss.get("id") or int(sp_boss.get("tactics_revision",0))!=int(native_boss.get("tactics_revision",0)) or trial_hp<60 or trial_hp>1600:
		return "Q08 invalid boss spec or trial hp bounds"
	if trial_hp!=int(native_boss.hp):
		# Isolated Trial v4 boss HP scaling (e.g. 590 -> 944). Formal catalog untouched.
		stage.mechanics.boss.hp=trial_hp
	if not spec.get("P",[]) is Array or spec.P.size()<2 or spec.P.size()>3:
		return "Q08 physical lane range"
	if not 0<=int(special.get("boss_lane",-1)) or int(special.boss_lane)>=spec.P.size():
		return "Q08 invalid boss lane"
	return ""

static func _cell(xy:Array)->int:return 15*int(xy[1])+int(xy[0])

static func finish(stage:Dictionary,layout:Dictionary,special:Dictionary)->String:
	var expected_hp:int=int(special.get("boss",{}).get("hp",590))
	if not _valid_native(stage,expected_hp):return "Q08 real boss model changed"
	var boss:=source_boss(stage)
	if boss.is_empty() or int(boss.lane)!=int(special.boss_lane):return "Q08 W6 mapped boss lane mismatch"
	var phase_event:Dictionary={}
	for ev:Dictionary in special.get("events",[]):
		if ev.get("type")=="boss_entry":phase_event=ev
	if phase_event.is_empty() or int(phase_event.wave)!=6 or int(phase_event.tick)!=int(boss.at_tick) or int(phase_event.lane)!=int(boss.lane):
		return "Q08 diagram / actual boss entry tick mismatch"
	var mouths:Dictionary={}
	for p:Array in layout.get("paths",[]):
		var id:=_cell(p[0])
		if mouths.has(id):return "Q08 logical lanes share a physical entrance"
		mouths[id]=true
	for mark:Dictionary in special.get("markers",[]):
		if mark.get("type")=="boss_entry" and int(mark.cell)!=_cell(layout.paths[int(boss.lane)][0]):
			return "Q08 boss visible marker does not match actual spawn portal"
		if mark.get("type")=="boss_cleanup" and int(mark.cell)!=_cell(layout.paths[0][-1]):
			return "Q08 cleanup marker does not match actual home terminal"
	if special.get("markers",[]).size()!=2:return "Q08 invalid markers"
	for path:Dictionary in special.get("paths",[]):
		var lane:=int(path.lane)
		if lane<0 or lane>=layout.paths.size():return "Q08 invalid diagram path"
		var actual:Array=preload("res://scripts/garden_guard/s5_routes.gd").expand(layout.paths[lane]).map(func(p):return _cell(p))
		if path.cells!=actual:return "Q08 signed path differs from native layout"
	if not layout.get("box_footprints",{}).values().any(func(f):return f.size()==4):return "Q08 real 2x2 treasure missing"
	return ""
