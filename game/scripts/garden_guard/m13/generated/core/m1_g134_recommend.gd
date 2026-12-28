extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m1_g134_recommend.gd
## Non-authoritative prep advice. Samples each actual lane at quarter-cell spacing.
## No hidden future queue, reward RNG or payment. Candidates always use live legality.
const Layout=preload("res://scripts/garden_guard/m13/generated/core/m1_g134_layout.gd")
var _geometry:=""
var _lanes:Array=[]
var _stamp:Array=[]
var _rows:Array=[]
func invalidate():
	_stamp=[]

func _prepare(layout:Dictionary):
	if _geometry==layout.revision:return
	_geometry=layout.revision
	_lanes=[]
	for path in layout.paths:
		var samples:Array=[]
		for i in range(1,path.size()):
			var a:=Layout.center(path[i-1][1]*15+path[i-1][0]);var b:=Layout.center(path[i][1]*15+path[i][0])
			var steps:=roundi(a.distance_to(b)/14.)
			for j in steps:samples.append(a.lerp(b,float(j)/steps))
		samples.append(Layout.center(path[-1][1]*15+path[-1][0]))
		_lanes.append(samples)

func for_actor(m,actor:String,moving:int)->Array:
	var b:Dictionary=m.state.battle
	if b.phase!="prep" or actor.is_empty() or m.definition(actor).is_empty() or not m.can_recruit(actor):return []
	if moving<0 and (b.food<m.definition(actor).cost or b.guardians.size()>=m.team_cap()):return []
	var lay:Dictionary=m.m1_layout()
	var team:Array=[]
	for g in b.guardians:team.append([g.id,g.pad,g.hp,g.actor])
	var state_key:=[lay.revision,b.id,b.wave,actor,moving,b.food,team,b.get("grain_sealed_pads",[]).duplicate(),m.left.values().duplicate(),m._revision]
	if _stamp==state_key:return _rows
	_prepare(lay)
	_stamp=state_key
	var raw:Array=[]
	var extrema_min:=[INF,INF,INF,INF];var extrema_max:=[-INF,-INF,-INF,-INF]
	var ally_cover:=[0,0]
	for g in b.guardians:
		if g.hp<=0 or g.id==moving or g.actor in ["healer","bell"]:continue
		var gp:Vector2=m.pad_position(g.pad);var reach:float=m.guardian_stats(g).radius
		for l in _lanes.size():
			for point in _lanes[l]:
				if gp.distance_squared_to(point)<=reach*reach:ally_cover[l]+=1
	for cell in lay.pad_to_cell:
		if m.m1_cell_state(cell)!="free":continue
		var pad:int=lay.cell_to_pad[cell]
		var pt:=Layout.center(cell)
		var rs:float=m.guardian_stats({"id":-5,"actor":actor,"pad":pad}).radius
		var lengths:=[0.,0.];var starts:=[1.,1.];var straight:=0.
		for l in _lanes.size():
			var streak:=0
			var last_dir:=Vector2.ZERO
			for j in _lanes[l].size():
				var pp:Vector2=_lanes[l][j]
				if pt.distance_squared_to(pp)>rs*rs:streak=0;continue
				lengths[l]+=1.
				starts[l]=minf(starts[l],float(j)/_lanes[l].size())
				var delta:Vector2=(pp-_lanes[l][maxi(0,j-1)]).sign()
				streak=streak+1 if last_dir==delta else 1
				last_dir=delta;straight=maxf(straight,streak)
		var friendly:=0;var threats:=0.;var frontline:=0.;var combo:=0.
		for g in b.guardians:
			if g.hp<=0 or g.id==moving:continue
			var d:=pt.distance_to(m.pad_position(g.pad))
			if d<=rs:
				friendly+=1
				threats+=1.+(1. if g.actor=="bigmouth" else 0.)+clampf(1.-float(g.hp)/maxf(1,m.stats(g.actor).hp),0.,1.)
				if g.actor=="bigmouth":frontline+=1.
			if d<=float(m.guardian_stats(g).radius):combo+=1.
		var best_lane:=0 if lengths[0]>=lengths[1] else 1
		var total:float=lengths[0]+lengths[1]
		var core:=total
		var synergy:=frontline+combo*.22
		var reason:=""
		var lane_name:="上路" if best_lane==0 else "下路"
		match actor:
			"bigmouth":
				core=lengths[best_lane]*(1.6-starts[best_lane]);reason="能拦"+lane_name
			"healer","bell":
				core=threats if not team.is_empty() else maxf(lengths[0],lengths[1])*.09
				synergy=friendly+frontline*.65
				reason=("可照顾 %d 位伙伴" if actor=="healer" else "可支援 %d 位伙伴")%friendly if friendly>0 else "靠近可布防的路段"
			"longneck":
				core=straight+.28*total;reason=lane_name+"直道射界长"
			"mushroom":
				core=total+12.*frontline;reason="照应拦截点" if frontline>0 else lane_name+"覆盖长"
			"fog":
				core=total;synergy=combo+frontline*.3;reason="在"+lane_name+"拖慢来敌"
			"deepseek":
				core=lengths[best_lane]*(.8+starts[best_lane])+.35*total;reason="能替"+lane_name+"守尾"
			"claude":
				core=.6*total+8.*friendly;reason="纸带能护伙伴" if friendly else lane_name+"可控场"
		var box_score:=0.
		for k in m.points:
			if m.left.get(k,0)>0 and pt.distance_to(m.points[k])<=minf(rs,m.CONTACT_REACH if actor=="bigmouth" else rs):box_score+=1.
		if total==0 and friendly==0 and box_score==0:continue
		var gap:=0.
		for l in _lanes.size():gap+=lengths[l]/(1.+float(ally_cover[l])*.06)
		if total==0 and friendly==0:reason="够得到宝物"
		var metrics:=[core,synergy,gap,box_score]
		for i in 4:extrema_min[i]=minf(extrema_min[i],metrics[i]);extrema_max[i]=maxf(extrema_max[i],metrics[i])
		raw.append({"cell_id":cell,"reason":reason,"lane":best_lane,"score":0.,"metrics":metrics})
	for row in raw:
		var weights:=[.45,.25,.20,.10];var total_weight:=0.
		for i in 4:
			if extrema_max[i]<=extrema_min[i]:continue
			row.score+=weights[i]*(row.metrics[i]-extrema_min[i])/(extrema_max[i]-extrema_min[i]);total_weight+=weights[i]
		row.score/=maxf(total_weight,.001)
		row.erase("metrics")
	raw.sort_custom(func(a,c):return a.cell_id<c.cell_id if is_equal_approx(a.score,c.score) else a.score>c.score)
	_rows=[]
	for row in raw:
		if _rows.any(func(v):return Layout.center(v.cell_id).distance_to(Layout.center(row.cell_id))<112.):continue
		_rows.append(row)
		if _rows.size()>=3:break
	return _rows
