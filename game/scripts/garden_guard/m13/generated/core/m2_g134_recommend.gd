extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m2_g134_recommend.gd
## G134 M2 prep only. Advice reads the same next-wave groups that the player
## sees in wave_details(), not later waves, RNG, simulation or hidden HP.
const Layout=preload("res://scripts/garden_guard/m13/generated/core/m1_g134_layout.gd")
const OFFENSE=["bigmouth","longneck","mushroom","deepseek","claude","fog"]
const THROWERS=["shell_thrower","chestnut_slinger"]
var _revision:=""
var _paths:Array=[]
var _key:Array=[]
var _result:Array=[]

func _geometry(lay:Dictionary)->void:
	if _revision==lay.revision:return
	_revision=lay.revision;_paths=[]
	for lane:Array in lay.paths:
		var points:Array[Vector2]=[]
		for i in range(1,lane.size()):
			var a:=Layout.center(lane[i-1][1]*15+lane[i-1][0]);var z:=Layout.center(lane[i][1]*15+lane[i][0])
			var n:=maxi(1,roundi(a.distance_to(z)/14.))
			for j in n:points.append(a.lerp(z,float(j)/n))
		points.append(Layout.center(lane[-1][1]*15+lane[-1][0]))
		_paths.append(points)

func _offer(rows:Array,cell:int,lane:int,purpose:String,why:String,rank:float)->void:
	if rank>0.0:rows.append({"cell_id":cell,"lane":lane,"purpose":purpose,"reason":why,"score":rank})

func _unique(rows:Array)->Array:
	rows.sort_custom(func(a,b):return (str(a.purpose)<str(b.purpose) if a.cell_id==b.cell_id else a.cell_id<b.cell_id) if is_equal_approx(a.score,b.score) else a.score>b.score)
	var out:Array=[];var purposes:Dictionary={}
	for r:Dictionary in rows:
		if purposes.has(r.purpose):continue
		if out.any(func(old):return Layout.center(old.cell_id).distance_squared_to(Layout.center(r.cell_id))<112.*112.):continue
		out.append(r);purposes[r.purpose]=true
		if out.size()==3:break
	return out

func for_actor(m,actor:String)->Array:
	var b:Dictionary=m.state.battle
	if b.phase!="prep" or not m.can_recruit(actor) or m.definition(actor).is_empty():return []
	var lay:Dictionary=m.m1_layout()
	var team:Array=[];var team_key:Array=[]
	for g:Dictionary in b.guardians:
		team_key.append([g.id,g.pad,g.hp,g.actor,m.route_for(g.id),m.tier(g.id)])
		if g.hp<=0:continue
		team.append({"actor":g.actor,"guard":g,"pos":m.pad_position(g.pad),"fires":float(m.guardian_stats(g).get("damage",0))>0,"r":float(m.guardian_stats(g).radius),"hp":float(g.hp)/maxf(1.,m.guardian_stats(g).hp),"tier":m.tier(g.id)})
	var route:String=str(m.chosen_routes.get(actor,""))
	var fire_cat:bool=actor=="claude" and m.get("m8_enabled")==true
	var stamp:=[lay.revision,b.id,b.wave,b.phase,b.food,actor,route,team_key,m.GrainPads.sealed(b).duplicate(),m.left.duplicate(),m._revision]
	if _key==stamp:return _result
	_key=stamp;_result=[];_geometry(lay)
	# Public forecast, by physical entrance; not the opposite branch after a merge.
	var demand:Array=[];var ranged:Array=[];var runners:Array=[];var backlog:Array=[];var arrivals:Array=[];var groups:Array=[]
	for lane in _paths.size():demand.append(0);ranged.append(0);runners.append(0);backlog.append(0);arrivals.append([]);groups.append(0)
	for spawn:Dictionary in m.wave_queue():
		var l:=int(spawn.get("lane",-1))
		if l<0 or l>=demand.size():continue
		demand[l]+=1;arrivals[l].append(int(spawn.get("at_tick",0)))
		if spawn.get("enemy","") in THROWERS:ranged[l]+=1
		if spawn.get("enemy","") in ["roller","wind_hare"]:runners[l]+=1
		if spawn.get("enemy","") in ["shell_thrower","chestnut_slinger","brass_beetle","wind_hare","frost_moth","clover_medic"]:backlog[l]+=1
	for l in arrivals.size():
		arrivals[l].sort()
		var first:=0
		for i in arrivals[l].size():
			while arrivals[l][i]-arrivals[l][first]>40:first+=1
			groups[l]=maxi(groups[l],i-first+1)
	# This is a newly recruited guardian without individual paid cultivation.
	var pierce_length:=120.
	var fields:Array=[]
	for l in _paths.size():
		var field:Array=[]
		var lane_points:Array=_paths[l]
		for j in lane_points.size():
			var point:Vector2=lane_points[j]
			var hits:=0;var catches:=0;var push:=0
			for friend:Dictionary in team:
				if not friend.actor in OFFENSE:continue
				if point.distance_to(friend.pos)<=friend.r:
					hits+=1
					if friend.actor=="bigmouth":catches+=1
				# Current gameplay caps push at 80px (including the shorter elite push).
				# Require one damage-dealing ally to cover the whole backward path, including bends.
				if friend.fires and point.distance_to(friend.pos)<=friend.r:
					var holds:=true
					for k in range(maxi(0,j-6),j):
						if lane_points[k].distance_to(friend.pos)>friend.r:holds=false;break
					if holds:push+=1
			field.append([hits,catches,push])
		fields.append(field)
	var opts:Array=[]
	for c:int in lay.pad_to_cell:
		var pad:int=lay.cell_to_pad[c]
		if m.m1_cell_state(c)!="free" or not m.placement_error(actor,pad).is_empty():continue
		var prospective:={"actor":actor,"id":-1,"pad":pad,"hp":1}
		var radius:=float(m.guardian_stats(prospective).radius);var origin:=Layout.center(c)
		var near:Array=[];var front:=0;var wounds:=0.;var carry:=0.;var med:=0;var back:=0;var shield_gap:=0
		for friend:Dictionary in team:
			var d:=origin.distance_to(friend.pos)
			if friend.actor=="healer" and d<=friend.r:med+=1
			if friend.actor not in ["bigmouth","fog","bell","healer"] and d<=176.:back+=1
			if d>radius:continue
			near.append(friend)
			if friend.actor=="bigmouth":front+=1
			wounds+=maxf(0.,1.-friend.hp)
			carry+=float(friend.tier)+(.7 if friend.actor in ["longneck","mushroom"] else 0.)
			if int(friend.guard.get("shield",0))<=0:shield_gap+=1
		var role_support:=actor in ["healer","bell"]
		# A support point needs allies, except for explicit future-front planning
		# or a real reachable cache. Do not promise a shield from the trap route.
		if actor=="healer" and not near.is_empty():
			var relay:=0
			if route=="healer_relay":
				for first:Dictionary in near:
					for next:Dictionary in team:
						if first.guard.id!=next.guard.id and first.pos.distance_to(next.pos)<=126.:relay+=1
			_offer(opts,c,-1,"heals","能照顾 %d 位伙伴"%near.size(),3.+minf(near.size(),4.)+.65*wounds+.2*carry)
			if front>0:_offer(opts,c,-1,"front","给前排大嘴留一手治疗",4.8+front+wounds+(.75 if route=="healer_leaf" else 0.))
			if relay>0:_offer(opts,c,-1,"relay","叶子能接着传给旁边的伙伴",6.5+minf(relay,3.))
		if actor=="bell":
			var eligible:Array=m.combat.bell_targets(prospective,team.map(func(v):return v.guard),route=="bell_watch")
			if eligible.size()>=(1 if route=="bell_watch" else 2):
				_offer(opts,c,-1,"chorus","铃声能照应 %d 位伙伴"%eligible.size(),3.6+minf(4.,eligible.size())+.25*carry)
				if route=="bell_watch" and shield_gap>0:_offer(opts,c,-1,"shields","守望铃能护住缺盾伙伴",5.+minf(4.,shield_gap)+wounds)
				elif carry>0:_offer(opts,c,-1,"veterans","让主力伙伴一起赶节拍",4.4+minf(3.,carry)+(.6 if route=="bell_duet" else 0.))
		if actor=="claude" and not fire_cat and route!="claude_trap" and not near.is_empty():
			_offer(opts,c,-1,"shield","纸阵能护住身边的伙伴",3.7+minf(2.,shield_gap)+.25*carry+(1.5 if route=="claude_fold" else 0.))
		var useful_road:=0
		for l in _paths.size():
			if demand[l]<=0:continue
			var path:Array=_paths[l];var n:=0;var arc:=0;var last:=-3;var stretch:=0;var longest:=0;var aligned:=0;var dir:=Vector2.ZERO
			var straight:=0;var bends:=0;var caught:=0;var alone:=0;var push:=0;var furthest:=0.
			for j in path.size():
				if origin.distance_squared_to(path[j])>radius*radius:continue
				n+=1;furthest=float(j)/maxi(1,path.size()-1)
				var facing:Vector2=(path[j]-path[maxi(0,j-1)]).sign()
				if last!=j-1:dir=Vector2.ZERO;arc=0;stretch=0
				if dir!=Vector2.ZERO and dir!=facing:bends+=1
				arc=arc+1 if facing==dir else 1;straight=maxi(straight,arc)
				stretch+=1;longest=maxi(longest,stretch)
				last=j;dir=facing
				if route=="longneck_pierce":
					# Same-lane second target beyond the first, using the real 24px-wide test in pierce().
					var aim:Vector2=(path[j]-origin).normalized()
					for delta in [-8,-4,4,8,-12,12]:
						var ix:=j+int(delta)
						if ix<0 or ix>=path.size() or absf(float(delta)*14.)>pierce_length+24.:continue
						var off:Vector2=path[ix]-path[j];var along:=off.dot(aim)
						if along>0. and along<=pierce_length and absf(aim.cross(off))<=24.:
							aligned+=1;break
				if fields[l][j][0]==0:alone+=1
				if fields[l][j][1]>0:caught+=1
				if fields[l][j][2]>0:push+=1
			if n==0:continue
			useful_road=maxi(useful_road,n)
			var name:="上路" if l==0 else "下路"
			if l<lay.get("lane_meta",[]).size():name=str(lay.lane_meta[l].label)+"入口"
			var suffix:=":%d"%l
			var length:=minf(n/18.,2.);var heat:=minf(1.5,float(demand[l])/maxf(1.,float(demand.max())))
			var base:=2.4+length+heat+.6*float(alone)/n
			if role_support:
				if near.is_empty() and team.is_empty():_offer(opts,c,l,"plan"+suffix,"给"+name+"后续布阵留个照应",base)
				continue
			match actor:
				"bigmouth":
					_offer(opts,c,l,"block"+suffix,"能在"+name+"拦住来客",base+minf(n/10.,1.)+.25*minf(push/10.,2.))
					if med>0:_offer(opts,c,l,"protected","拦怪时有医师照应",base+2.+minf(1.,med)+(.8 if route=="bigmouth_bump" else 0.))
					if route=="bigmouth_cover" and ranged[l]>0 and back>0:_offer(opts,c,l,"cover","能替附近后排挡投掷",base+2.)
				"longneck":
					_offer(opts,c,l,"straight"+suffix,name+"直道有较长射界",base+minf(2.,straight/10.)*(1.4 if route=="longneck_pierce" else 1.))
					if route=="longneck_pierce" and aligned>0:_offer(opts,c,l,"pierce"+suffix,name+"能顺着队列穿透",base+1.+minf(2.,float(aligned)/10.))
					if ranged[l]>0 or (route=="longneck_snipe" and backlog[l]>0):_offer(opts,c,l,"snipe","能照到"+name+"的投手或后援",base+1.+minf(1.,float(backlog[l])/3.)+(.7 if route=="longneck_snipe" else 0.))
				"mushroom":
					_offer(opts,c,l,"bend"+suffix,(name+"转弯处适合落弹" if bends>0 else name+"有一段连续落弹区"),base+minf(bends,2.)*(1.3 if route=="mushroom_mat" else 1.)+.18*minf(float(groups[l]),4.))
					if caught>0:_offer(opts,c,l,"burst","炸弹够得到大嘴拦截区",base+1.1+minf(2.,caught/7.)+(.8 if route=="mushroom_burst" else 0.))
				"fog":
					_offer(opts,c,l,"mist"+suffix,"雾能罩住"+name+"一段来路",base+minf(1.8,longest/11.)+(.7*minf(2.,longest/15.) if route=="fog_corridor" else 0.))
					if route=="fog_runner" and runners[l]>0 and alone>0:_offer(opts,c,l,"runner","能在"+name+"先压住领跑者",base+1.5)
				"deepseek":
					if route=="deepseek_pool":_offer(opts,c,l,"pool"+suffix,name+"路上能留一段减速球印",base+minf(1.,furthest)+minf(1.,n/15.))
					else:
						_offer(opts,c,l,"rear"+suffix,"能守住"+name+"后半段" if furthest>.5 else "能压住"+name+"来客",base+furthest)
						if push>0:_offer(opts,c,l,"rebound","推回后仍在队友火力里",base+1.1+1.3*float(push)/n+(.7 if route=="deepseek_rebound" else 0.))
				"claude":
					if fire_cat:
						# Ground fire needs reachable road, not allies to shield.
						_offer(opts,c,l,"fire"+suffix,"火萝卜能在"+name+"来路上铺火",base+minf(1.3,longest/13.)+(.75 if route=="claude_fold" and longest>=8 else 0.))
					elif route!="claude_fold":_offer(opts,c,l,"paper"+suffix,"纸带能照住"+name+"来路",base+minf(1.3,n/13.)+(.75 if route=="claude_trap" else 0.))
		var boxes:=0
		for k in m.points:
			if m.left.get(k,0)>0 and m.covers(prospective,k):boxes+=1
		if boxes>0:
			var coverage:=minf(1.,float(near.size())/3.) if role_support else minf(1.,float(useful_road)/28.)
			_offer(opts,c,-1,"cache","也够得到未打破的金币箱",2.+minf(2.,boxes)+.6*coverage)
	_result=_unique(opts)
	if m.has_method("m12_active") and m.m12_active():
		for row:Dictionary in _result:
			row.reason=preload("res://scripts/garden_guard/campaign_player_words.gd").guardian_copy(str(row.reason))
	return _result
