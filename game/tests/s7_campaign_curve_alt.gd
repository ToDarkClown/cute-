extends "res://tests/s7_campaign_curve_audit.gd"
## Targeted, legal counterexample strategies. Never used to overwrite the two baseline arms.
var actual_tools:Array=[]
func policy_roster(m:RefCounted,id:String,policy:String)->Array:
	if current_variant==2:
		return ["longneck","mushroom","bigmouth","deepseek","longneck","healer","claude","mushroom","fog","bigmouth"].filter(m.can_recruit)
	if current_variant==3:
		return ["bigmouth","longneck","healer","mushroom","bigmouth","longneck","deepseek","healer","claude","fog"].filter(m.can_recruit)
	return super.policy_roster(m,id,policy)

func road_samples(m:RefCounted)->Array:
	var roads:=super.road_samples(m)
	var b:Dictionary=m.state.battle
	var cq:Array=m.wave_queue()
	var pressure:Dictionary={}
	for e in cq:pressure[e.lane]=float(pressure.get(e.lane,0))+1
	var maximum:=0.0
	for value in pressure.values():maximum=maxf(maximum,value)
	for lane in roads.size():
		var items:Array=roads[lane]
		for i in items.size():
			var p:float=float(i)/maxf(1,items.size()-1)
			if current_variant==2:
				items[i].weight*=.55+1.6*p
				if p>.98:items[i].weight*=.65
			elif current_variant==3:
				items[i].weight*=.85+.6*(1-p)
			if not m.Sluice.automatic(b):items[i].weight*=.75+.5*float(pressure.get(lane,0))/maxf(1,maximum)
	if b.has("outpost") and current_variant==3 and b.outpost.hp>0:
		var center:Vector2=m.enemy_position({"lane":b.outpost.lane,"distance":b.outpost.at})
		for v in roads[b.outpost.lane]:
			if v.position.distance_to(center)<125:v.weight*=4.0
	return roads

func setup_guards(m:RefCounted,roster:Array,policy:String,history:Array,support:bool)->void:
	var b:Dictionary=m.state.battle
	if not b.started:
		var selected:Array=b.tools.duplicate()
		var pick:String="grass_hedge" if current_variant==3 else "bean_bomb"
		if not (pick in m.state.profile.tools and m.tool_open(pick)):pick="whistle_focus"
		if pick in m.state.profile.tools and m.tool_open(pick) and "G002" in m.state.profile.cleared:
			selected[0]=pick
			m.equip_tools(selected)
		actual_tools=b.tools.duplicate()
	if current_variant==3 and b.level=="G010":
		# Known player-reachable front deployment for the optional +180 scout protection reward.
		for slot in [["bigmouth",5],["longneck",1],["bigmouth",0],["longneck",7]]:
			var prior:int=b.food
			if m.place(slot[0],slot[1]):log_action(b,history,"place",{"actor":slot[0],"pad":slot[1]},prior)
		return
	super.setup_guards(m,roster,policy,history,support)

func cast_curve(m,acts:Array,lengths:Array)->void:
	var b:Dictionary=m.state.battle
	if b.commands_left<=0 or b.food<2:return
	var id:String=str(b.tools[0])
	if id in ["grass_hedge","bean_bomb"]:
		var best:Dictionary={}
		var score:=-1.0
		for e in b.enemies:
			if not m.targetable(e) or e.hp<=0:continue
			var p:Vector2=m.enemy_position(e)
			var count:=0
			for other in b.enemies:
				if other.hp>0 and p.distance_squared_to(m.enemy_position(other))<10000:count+=1
			var near:float=e.distance/maxf(1.0,lengths[e.lane])
			var danger:bool=e.actor in ["shell_thrower","chestnut_slinger","burrow_mole"]
			if count<3 and near<.72 and not danger:continue
			var s:float=count+.8*int(danger)+1.5*near
			if s>score:score=s;best=e
		if not best.is_empty():
			var before:int=b.food
			if m.use_tool(id,m.enemy_position(best),best.id):
				log_action(b,acts,"tool",{"tool":id,"target":best.id},before);return
	super.cast_curve(m,acts,lengths)

func audit(id:String,profile:String,variant:int)->Dictionary:
	actual_tools=[]
	var row:=super.audit(id,profile,variant)
	if not actual_tools.is_empty():row["equipped"]=actual_tools.duplicate()
	row["policy"]="backline_area_damage" if variant==2 else "front_hold_push"
	return row
