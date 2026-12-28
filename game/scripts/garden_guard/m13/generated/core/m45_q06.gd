extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_q06.gd
## Two targets from G278/P10's real battle mechanics. No parallel health store.
static func prepare(stage:Dictionary,spec:Dictionary,opt:Dictionary,special:Dictionary)->String:
	if stage.get("goal","")!="dual" or not stage.get("mechanics",{}).has("dual"):
		return "Q06 requires the shipped dual-basket goal"
	if special.get("kind","")!="dual" or spec.P.size()!=2 or special.get("home_cells",[]).size()!=2:
		return "Q06 requires two authored physical endpoints"
	var marks:Array=special.get("markers",[])
	if marks.size()!=2:return "Q06 basket identities missing"
	var reserves:Array=[]
	for i in 2:
		var k:int=int(special.home_cells[i]);var p:Array=[k%15,floori(k/15.0)]
		if p!=spec.P[i].back() or k<0 or k>=120 or int(marks[i].get("cell",-1))!=k or int(marks[i].get("lane",-1))!=i or int(marks[i].get("hp",0))!=6:
			return "Q06 lane/terminal/health identity mismatch"
		reserves.append(p)
	if reserves[0]==reserves[1]:return "Q06 baskets cannot share a cell"
	spec.rs=reserves
	opt.dual=true;opt.goal_on_road=true;opt.goal_indices=[0,1]
	var names:=preload("res://scripts/garden_guard/m13/generated/core/m45_goal_words.gd").basket_names(int(special.home_cells[0]),int(special.home_cells[1]))
	stage.mechanics.dual.names=names
	for i in 2:
		marks[i].label=names[i]
	return ""

static func finish(stage:Dictionary,layout:Dictionary,special:Dictionary)->String:
	if stage.goal!="dual" or layout.goal_cells.size()!=2 or layout.lane_meta.size()!=2:return "Q06 real basket mapping missing"
	for i in 2:
		var meta:Dictionary=layout.lane_meta[i];var p:Vector2i=layout.goal_cells[i]
		var k:int=p.y*15+p.x
		if int(meta.goal_index)!=i or meta.end_cell!=p or k!=int(special.home_cells[i]) or layout.cell_to_pad.has(k):
			return "Q06 target must be the actual lane endpoint, occupied and not recruitable"
	var pressure:Array=[]
	for wave:Dictionary in stage.waves:
		var count:=[0,0]
		for row:Dictionary in wave.spawns:
			var lane:int=int(row.lane)
			if lane<0 or lane>=2:return "Q06 invalid lane"
			count[lane]+=1
		if count.min()<1 or count[0]+count[1]<15:return "Q06 each wave must actually attack both baskets"
		pressure.append("两筐同时承压" if absi(count[0]-count[1])<=1 else str(stage.mechanics.dual.names[0 if count[0]>count[1] else 1])+"压力较高")
	stage.mechanics.dual.pressure=pressure
	layout.special=special.duplicate(true)
	layout.goal_id=str(layout.sample)+":dual"
	return ""
