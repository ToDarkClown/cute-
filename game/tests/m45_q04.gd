extends RefCounted
## Q04 adapter. Reuses G051's exact official two-squad spec and transactions.
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
static func prepare(stage:Dictionary,spec:Dictionary,opt:Dictionary,special:Dictionary)->String:
	if not special.get("kind","")=="counterraid":return "Q04 requires counterraid"
	var conf:Dictionary=stage.get("counterraid",{})
	if conf.get("wave",0)!=2 or conf.get("look","")!="winter" or conf.get("targets",[]).size()!=2:return "Q04 missing shipped G051 counterraid"
	var markers:Array=special.get("markers",[])
	var reserves:Array=special.get("reserved_cells",[])
	var at_mouth:bool=special.get("policy","")=="entrance-nests-v2"
	if markers.size()!=2 or reserves.size()!=(0 if at_mouth else 8):return "invalid generated nest footprints"
	var total:Array=[]
	for i in 2:
		var mt:Dictionary=markers[i]
		var k:int=int(mt.get("cell",-1))
		if k<0 or k>=120 or (not at_mouth and (k>=105 or k%15==14)):return "nest anchor outside board"
		if mt.get("id","")!=Raid.SIDES[i] or mt.get("type","")!="counterraid_nest" or mt.get("lane",-1)!=i:return "Q04 nest identity/lane"
		if at_mouth:
			var p:Array=spec.P[i][0]
			if k!=int(p[1])*15+int(p[0]) or mt.get("footprint",[])!=[k] or mt.get("approach_steps",-1)!=0 or mt.get("enemy","")!=["shell_thrower","burrow_mole"][i]:return "invalid physical entry / raid squad"
		else:
			if mt.get("footprint",[])!=[k,k+1,k+15,k+16] or mt.get("point",[]).size()!=2:return "Q04 non-square nest footprint"
			total.append_array(mt.footprint)
	total.sort()
	if total!=reserves:return "Q04 reserved footprint mismatch"
	spec.free+=reserves.size()
	opt.reserved_cells=opt.reserved_cells.filter(func(k):return k not in reserves)
	# Do not edit stage.counterraid: the official installer compares the full spec
	# against the original source level, and must continue to pass unchanged.
	return ""

static func finish(stage:Dictionary,layout:Dictionary,special:Dictionary)->String:
	var at_mouth:bool=special.get("policy","")=="entrance-nests-v2"
	# The raw formal installer still requires its unmodified target definition.
	# Validate the current effective waves with the corresponding native pair.
	var checked:=stage.duplicate(false)
	if at_mouth:
		checked.counterraid=stage.counterraid.duplicate(true)
		checked.counterraid.targets[1].enemy="burrow_mole"
	var err:=Raid.check_level(checked)
	if not err.is_empty():return "Q04 formal rule: "+err
	if layout.paths.size()!=2:return "Q04 two physical lanes required"
	for marker:Dictionary in special.markers:
		if marker.lane<0 or marker.lane>=layout.paths.size():return "Q04 lane marker mismatch"
		var entry:Array=layout.paths[int(marker.lane)][0]
		var k:int=int(entry[1])*15+int(entry[0])
		marker.cell=k
		marker.footprint=[k]
		marker.point=[60+56*entry[0],88+56*entry[1]]
		marker.approach_steps=0
		marker.approach_cell=k
		marker.locality=0
		var x:int=marker.point[0]
		var y:int=marker.point[1]
		marker.ink=[x-40,y-42,x+44,y+50]
		var dispatch:Dictionary=special.paths[marker.lane]
		dispatch.approach_cell=k
		dispatch.cells=[k]
		dispatch.end=marker.point
	special.reserved_cells=[]
	var wi:int=stage.counterraid.wave-1
	var full:Array=stage.waves[wi].spawns
	for side:String in Raid.SIDES:
		var n:=full.filter(func(row):return row.get("counterraid_group","")==side).size()
		if n!=2 or full.size()-n<15:return "Q04 removing one nest must remove only 2 and leave >=15"
	stage.trial_counterraid=stage.counterraid.duplicate(true)
	# The isolated forest raids use the original acorn/leaf hut without the
	# snow skirt; the formal G051 spec stays byte-for-byte intact.
	if at_mouth and special.get("region_look","")!="snow":stage.trial_counterraid.look="spring"
	var nest:Dictionary=stage.trial_counterraid.targets[1]
	nest.enemy="burrow_mole"
	nest.threat="遁地绕过前排"
	special.markers[1].enemy=nest.enemy
	for lane in 2:
		var target:Dictionary=stage.trial_counterraid.targets[lane]
		target.name=preload("res://tests/m45_goal_words.gd").nest_name(lane)
		target.route=preload("res://tests/m45_goal_words.gd").entrance_name(lane)
		special.markers[lane].label=target.name+" · "+Raid.enemy_label(target.enemy)+"×"+str(target.count)
	for row:Dictionary in full:
		if row.get("counterraid_group","")=="south":row.enemy=nest.enemy
	layout["q04_nests"]=special.markers.duplicate(true)
	return ""
