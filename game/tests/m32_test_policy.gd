extends RefCounted
## Decisions only; the existing model owns costs, rewards, targets and combat.
const R=preload("res://scripts/garden_guard/s5_routes.gd")
static func cell_(c:Array)->Vector2:return Vector2(60+c[0]*56,88+c[1]*56)
static func score_pad(m,kind:String,policy:String,wi:int)->int:
	var lay:Dictionary=m.m1_layout();var b:Dictionary=m.state.battle
	var best:=-1;var score:=-INF
	var radius:float=m.stats(kind).radius;var coverers:Array=[]
	for placed:Dictionary in b.guardians:
		if placed.hp>0:coverers.append([m.pad_position(placed.pad),minf(135.0,float(m.stats(placed.actor).radius))**2])
	var sworn_lane:int=b.guardians.filter(func(g):return g.hp>0).size()%2 if policy=="dualposts" else -1
	var paths:Array=[]
	for path:Array in lay.paths:paths.append(R.expand(path))
	for pid:int in lay.pad_to_cell.size():
		if not m.placement_error(kind,pid).is_empty():continue
		var pos:Vector2=m.pad_position(pid);var curr:=0.0
		for j in paths.size():
			var path:Array=paths[j]
			var unique:=0.0
			for s in path.size():
				var binpos:Vector2=cell_(path[s])
				var dist:=pos.distance_to(binpos)
				if dist>radius:continue
				var progress:=float(s)/maxi(1,path.size()-1)
				var weight:=0.33+1.5*progress if policy!="forward" else 1.45-0.65*progress
				# Close guard works at a path cell; a long-range guard can cover multiple turns.
				if policy=="sentry":weight=14.0-1.6*s if s<=6 else 0.20
				if kind=="bigmouth":weight*=1.2 if dist<68.0 else 0.3
				for g:Array in coverers:
					if Vector2(g[0]).distance_squared_to(binpos)<float(g[1]):
						weight*=0.85
				unique+=weight*(1.1-.20*dist/maxf(1.0,radius))
			var priority:float=(3.0 if j==sworn_lane else 0.20) if sworn_lane>=0 else 1.0
			curr+=priority*unique/maxf(0.6,float(path.size())/24.0)
		if kind=="healer":
			for g:Dictionary in b.guardians:
				if pos.distance_to(m.pad_position(g.pad))<radius:curr+=1.7
		if m.m3_sample=="P03":
			var op:=cell_([13,5])
			if pos.distance_to(op)<radius:curr+=3.5
		if m.m3_sample=="P11" and policy!="forward":
			var idx:int=[3,7,11,16,20,23,26][mini(6,wi)]
			curr+=maxf(0.0,(220.0-pos.distance_to(cell_(paths[0][idx])))/38.0)
		if str(m.m3_sample).begins_with("Q") and b.goal.kind=="escort" and policy!="forward":
			var stops:Array=b.get("mechanics",{}).get("escort",{}).get("stops",[])
			if not stops.is_empty():
				var idx:int=mini(stops.size()-1,wi)
				var p:Vector2=m.enemy_position({"lane":0,"distance":m.path_length(0)*float(stops[idx].progress)})
				curr+=maxf(0.0,(220.0-pos.distance_to(p))/38.0)
		if policy=="unattended":curr=-curr
		if curr>score:score=curr;best=pid
	return best

static func tend(m,wi:int,policy:String,actions:Array,skip_mature:int=-1):
	var b:Dictionary=m.state.battle;var is_order:bool=b.get("mechanics",{}).has("orders")
	for i in b.plots.size():
		if m.mature(i):
			if i==skip_mature:continue
			var before:int=b.food
			if is_order and policy!="unattended" and (policy!="forward" or wi>0) and m.can_ship_order(i):actions.append(["ship",i,m.ship_order(i)])
			else:m.farm(i);actions.append(["harvest",i,b.food-before])
		if b.plots[i]<0 and b.phase=="prep":
			var seed:String="leafy" if m.battle_crop_open("leafy") else "daikon"
			if is_order and policy!="unattended":
				for needed:String in ["leafy","daikon"]:
					var unpicked:=0
					for p in b.plots.size():
						if b.plots[p]>=0 and b.plot_crops[p]==needed:unpicked+=1
					if m.order_remaining(needed)>unpicked:seed=needed;break
			m.farm(i,false,seed);actions.append(["sow",i,seed])

static func cards(t,m,policy:String)->Array:
	var b:Dictionary=m.state.battle;var payouts:=[]
	for _x in 10:
		if b.phase!="reward":break
		var source:String=b.reward_queue[0].source;var chosen:=""
		for a:String in ["mushroom","longneck","bigmouth","healer"]:
			for k in m.current_route_options():
				if m.route_info(k).actor==a:chosen=k;break
			if chosen!="":break
		if chosen=="":
			for n in ["field_rations","repair","herbs"]:
				if n in b.candidates:chosen=n;break
		if chosen=="" and not b.candidates.is_empty():chosen=b.candidates[0]
		var ok:bool=m.choose_upgrade(chosen,source) if chosen!="" else m.decline_balance_reward(source)
		payouts.append([source,chosen,ok]);t.verify(ok,"legal reward "+source)
		if not ok:break
	return payouts

