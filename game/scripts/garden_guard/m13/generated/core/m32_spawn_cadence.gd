extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m32_spawn_cadence.gd
## Queue-only physical entrance scheduler. World coordinates, not viewport pixels.
## No model mutation, RNG, width fudging, unit nudge, cap, tail extension or pending rewrite.
const WINDOW := 84.0 # 1.5 of the 56px logical cells
const WIDTH := {"slime":34.0,"shell_slime":36.0,"armadillo":33.0,"burrow_mole":34.0,"wind_hare":32.0,"shell_thrower":40.0,"chestnut_slinger":38.0,"roller":42.0,"sprout_slime":34.0,"herb_snail":39.0,"clover_medic":34.0}
const EPS := 0.0001

static func physical(paths:Array,lane:int)->String:
	if lane<0 or lane>=paths.size() or paths[lane].is_empty():return "invalid:"+str(lane)
	var p=paths[lane][0]
	return "%d,%d"%[int(p[0]),int(p[1])]

static func target_distance(a:String,b:String)->float:
	# Widths are entrance-footprint estimates, not hitboxes.
	return clampf((float(WIDTH.get(a,35.0))+float(WIDTH.get(b,35.0)))*.275,16.0,24.0)

static func four_tick_distance(a:Dictionary,b:Dictionary,gap:int)->float:
	# Minimum of the maxima of four consecutive true foot-point distances; over
	# threshold iff no four-frame serious overlap. Includes any entrance bend.
	var key:String=b.shape+":"+str(gap)
	if a.memo.has(key):return a.memo[key]
	var front:PackedVector2Array=a.points;var back:PackedVector2Array=b.points
	var min4:=INF;var last0:=INF;var last1:=INF;var last2:=INF
	for t in range(1,mini(front.size()-gap,back.size())):
		var d:=front[t+gap].distance_to(back[t])
		if t>=4:min4=minf(min4,maxf(maxf(last2,last1),maxf(last0,d)))
		last2=last1;last1=last0;last0=d
	a.memo[key]=min4
	return min4

static func spacing(a:Dictionary,b:Dictionary,f:float)->int:
	if f<=0.0:return 1
	var d:float=target_distance(a.actor,b.actor)*f
	var first:=1;var last:int=a.points.size()
	# Nominal spacing also requires the leader to cover a full body clearance
	# before birth; compressed schedules may briefly touch (<4 ticks only).
	if f>=.999:first=maxi(1,ceili(d/float(a.speed)-EPS))
	while first<last:
		var middle:int=(first+last)>>1
		if four_tick_distance(a,b,middle)+EPS>=d:last=middle
		else:first=middle+1
	return first

static func anchored(r:Dictionary)->bool:
	return bool(r.get("elite",false)) or bool(r.get("boss",false)) or r.has("ambush_progress") or r.has("counterraid_group") or r.has("cart_hunter") or r.has("gate_phase") or r.has("sluice_state")

static func actor_info(m,rows:Array,paths:Array)->Array:
	var out:Array=[];var shapes:Dictionary={}
	for i in rows.size():
		var r:Dictionary=rows[i];var actor:String=r.enemy
		var spec:Dictionary=m.definition(actor,false)
		var v:float=float(spec.get("speed",0.0))*m.STEP
		var key:String=str([actor,r.lane])
		if not shapes.has(key):
			var points:=PackedVector2Array()
			if v>EPS:
				for k in range(floori(WINDOW/v)+1):
					points.append(m.enemy_position({"lane":r.lane,"distance":k*v}))
			shapes[key]={"points":points,"memo":{}}
		out.append({"i":i,"points":shapes[key].points,"memo":shapes[key].memo,"shape":key,"actor":actor,"old":int(r.at_tick),"t":int(r.at_tick),"lane":int(r.lane),"gate":physical(paths,r.lane),"speed":v,"fixed":anchored(r),"bypass":r.has("ambush_progress")})
	return out

static func stable_speed(a:Dictionary,b:Dictionary)->bool:
	return a.i<b.i if is_equal_approx(a.speed,b.speed) else a.speed>b.speed

static func order_for(g:Array,n:int)->Array:
	if n<=0:return g.duplicate()
	var out:Array=[];var group:Array=[];var prev:=-100
	for d:Dictionary in g:
		if group.size()>=n or d.fixed or int(d.old)-prev>=24:
			group.sort_custom(stable_speed);out.append_array(group);group=[]
		if d.fixed:out.append(d)
		else:group.append(d)
		prev=d.old
	group.sort_custom(stable_speed);out.append_array(group)
	return out

static func schedule(g:Array,lo:int,hi:int,f:float)->Dictionary:
	var earliest:Array=[];var latest:Array=[];earliest.resize(g.size());latest.resize(g.size())
	var x:int=lo
	for i in g.size():
		var d:Dictionary=g[i]
		if i>0:x+=spacing(g[i-1],d,f)
		if d.fixed:
			if x>d.old:return {}
			x=d.old
		earliest[i]=x
	if x>hi:return {}
	x=hi
	for i in range(g.size()-1,-1,-1):
		var d:Dictionary=g[i]
		if i+1<g.size():x-=spacing(d,g[i+1],f)
		if d.fixed:
			if x<d.old:return {}
			x=d.old
		latest[i]=x
	if x<lo:return {}
	var ticks:Array=[];var drift:=0
	for i in g.size():
		var low:int=earliest[i]
		if i>0:low=maxi(low,int(ticks[i-1])+spacing(g[i-1],g[i],f))
		var t:int=clampi(int(g[i].old),low,int(latest[i]))
		ticks.append(t);drift+=absi(t-int(g[i].old))
	return {"ticks":ticks,"drift":drift}

static func fit_order(order:Array,lo:int,hi:int)->Dictionary:
	var bottom:=0.0;var top:=1.0
	var possible:=schedule(order,lo,hi,0.0)
	if possible.is_empty():return {}
	for k in 9:
		var factor:float=1.0 if k==0 else (bottom+top)*.5
		var fit:=schedule(order,lo,hi,factor)
		if fit.is_empty():top=factor
		else:
			bottom=factor;possible=fit
			if factor==1.0:break
	var score:float=bottom*10000.0-float(possible.drift)/maxf(1.0,order.size()*8.0)
	return {"scale":bottom,"order":order,"ticks":possible.ticks,"score":score}

static func overlap_loss(a:Dictionary,b:Dictionary,gap:int)->int:
	var key:String="loss/"+b.shape+":"+str(gap)
	if a.memo.has(key):return a.memo[key]
	var front:PackedVector2Array=a.points;var back:PackedVector2Array=b.points
	var run:=0;var worst:=0;var total:=0;var cut:=target_distance(a.actor,b.actor)*.6-EPS
	for t in range(1,mini(front.size()-gap,back.size())):
		if front[t+gap].distance_to(back[t])<cut:
			run+=1;worst=maxi(worst,run)
			if run>=4:total+=4 if run==4 else 1
		else:run=0
	# Minimize total severe exposure; avoid bunching the entire deficit into a
	# single unrecognizable burst at the gate even if that evades a pair count.
	var cost:=total*4+mini(worst,3)+int(maxf(0.0,8.0-gap*float(a.speed))*2.0)+(30 if worst>=4 else 0)
	a.memo[key]=cost
	return cost

static func pack_short_window(best:Dictionary,lo:int,hi:int)->void:
	var order:Array=best.order;var budget:=hi-lo
	if order.size()<2 or budget>400 or budget<order.size()-1 or order.any(func(r):return r.fixed):return
	var parent:Array=[];var prev:=PackedInt32Array();prev.resize(budget+1);prev.fill(100000000);prev[0]=0
	for i in range(1,order.size()):
		var a:Dictionary=order[i-1];var b:Dictionary=order[i]
		var costs:=PackedInt32Array();var cap:=mini(budget,maxi(2,spacing(a,b,1.0)))
		costs.resize(cap+1)
		for gap in range(1,cap+1):costs[gap]=overlap_loss(a,b,gap)
		var next:=PackedInt32Array();next.resize(budget+1);next.fill(100000000)
		var parent_gap:=PackedInt32Array();parent_gap.resize(budget+1)
		for occupied in budget:
			if prev[occupied]>=100000000:continue
			for gap in range(1,mini(cap,budget-occupied)+1):
				var t:=occupied+gap
				var loss:int=prev[occupied]+costs[gap]*64+floori(float(absi(lo+t-int(b.old)))/8.0)
				if loss<next[t]:
					next[t]=loss;parent_gap[t]=gap
		parent.append(parent_gap);prev=next
	var used:=budget
	if prev[used]>=100000000:return
	var ticks:Array=[];ticks.resize(order.size());ticks[-1]=lo+used
	for i in range(parent.size()-1,-1,-1):
		used-=int(parent[i][used]);ticks[i]=lo+used
	best.ticks=ticks

static func make_lane(g:Array,lo:int,hi:int)->Dictionary:
	var best:Dictionary={}
	for n in [0,3,4,5,8,32]:
		var next:=fit_order(order_for(g,n),lo,hi)
		if not next.is_empty() and (best.is_empty() or float(next.score)>float(best.score)):best=next
	if best.is_empty():return best
	# An anchor fixes WHEN the cart hunter arrives, not which ordinary actors must
	# precede it. Borrow idle space across older non-scripted groups only if needed.
	if float(best.scale)<.6:
		var anchors:Array=g.filter(func(r):return r.fixed)
		var loose:Array=g.filter(func(r):return not r.fixed)
		loose.sort_custom(stable_speed)
		if anchors.size()<=1:
			for j in range(loose.size()+1 if anchors.size()==1 else 1):
				var candidate:=loose.duplicate()
				if anchors.size()==1:candidate.insert(j,anchors[0])
				var fit:=fit_order(candidate,lo,hi)
				if not fit.is_empty() and float(fit.score)>float(best.score):best=fit
	if float(best.scale)<.6:pack_short_window(best,lo,hi)
	return best

static func apply(m,rows:Array,paths:Array)->Dictionary:
	var info:=actor_info(m,rows,paths);var gates:Dictionary={};var tail:=0
	var conflicts:Array=[];var lanes:Array=[]
	for d:Dictionary in info:
		tail=maxi(tail,int(d.old))
		if d.bypass:continue # Cart ambush spawns mid-route, warning reads its unchanged time.
		if not gates.has(d.gate):gates[d.gate]=[]
		gates[d.gate].append(d)
	for gate:String in gates:
		var g:Array=gates[gate];var lo:int=g[0].old
		if g.any(func(d):return d.speed<=0.0):
			conflicts.append({"gate":gate,"reason":"missing real model speed"});continue
		# On non-scripted gates borrow up to one second of idle lead-in, never
		# dissolve the authored N wave 5/6 second front / mechanical anchors.
		var starts_guarded:bool=m.get("m3_sample") in ["S3","S3i"] and m.get("m3_band")=="N" and int(m.state.battle.wave) in [4,5]
		if not starts_guarded and not bool(g[0].fixed):lo=maxi(0,lo-20)
		var best:=make_lane(g,lo,tail)
		if best.is_empty():
			conflicts.append({"gate":gate,"from":lo,"to":tail,"reason":"fixed anchors too close even at one tick; unchanged"});continue
		var order:Array=best.order
		var required:=0
		for j in order.size():
			var d:Dictionary=order[j]
			d.t=best.ticks[j]
			if j>0:required+=spacing(order[j-1],d,1.0)
		lanes.append({"gate":gate,"members":order.size(),"from":lo,"tail_bound":tail,"ideal_span_for_chosen_order":required,"minimum_spacing_factor":best.scale})
		if float(best.scale)<.6:conflicts.append({"gate":gate,"from":lo,"to":tail,"ideal_span_for_chosen_order":required,"factor":best.scale,"reason":"front spacing below 0.6D; see measured overlap"})
	for r:Dictionary in info:
		r.erase("points");r.erase("memo");r.erase("shape")
	var sorted:=info.duplicate()
	sorted.sort_custom(func(a,b):return a.i<b.i if a.t==b.t else a.t<b.t)
	var out:Array=[]
	for d:Dictionary in sorted:
		var row:Dictionary=rows[d.i].duplicate(true);row.at_tick=d.t;out.append(row)
	return {"rows":out,"report":{"entries":info,"lanes":lanes,"constraints":conflicts}}


# QA-only certificate; never executed by a preview or real combat tick. For
# the scarce-window maps, export all minimum pair separations so offline QA
# can solve a shortest path over the multiset, not claim an upper bound proves
# impossibility. Omitted conditions (third-party buffs, anchors) only relax it.
static func certificate(m,rows:Array,paths:Array,report:Dictionary)->Array:
	var all:=actor_info(m,rows,paths);var result:Array=[]
	for issue:Dictionary in report.constraints:
		var gate:String=issue.gate
		var kinds:Array=[];var counts:Array=[];var examples:Array=[];var fixed:Array=[];var pair_min:Array=[];var trouble:Array=[]
		var filtered:Array=all.filter(func(r):return r.gate==gate and not r.bypass)
		for a:Dictionary in filtered:
			var j:=kinds.find(a.shape)
			if j<0:j=kinds.size();kinds.append(a.shape);counts.append(0);examples.append(a)
			counts[j]+=1
			if a.fixed:fixed.append([a.i,a.actor,a.old])
			a.t=report.entries[a.i].t
		for a:Dictionary in examples:
			var row:Array=[]
			for b:Dictionary in examples:
				var gap:=1
				var cut:=.6*target_distance(a.actor,b.actor)
				while gap<a.points.size() and four_tick_distance(a,b,gap)+EPS<cut:gap+=1
				row.append(gap)
			pair_min.append(row)
		filtered.sort_custom(func(a,b):return a.i<b.i if a.t==b.t else a.t<b.t)
		for j in range(1,filtered.size()):
			var a:Dictionary=filtered[j-1];var b:Dictionary=filtered[j];var gap:int=b.t-a.t
			var cut:=.6*target_distance(a.actor,b.actor)
			if four_tick_distance(a,b,gap)+EPS<cut:trouble.append([a.i,b.i,a.actor,b.actor,a.t,b.t,gap,cut])
		result.append({"gate":gate,"start_bound":issue.get("from",0),"end_bound":issue.get("to",0),
			"shape_ids":kinds,"multiplicity":counts,"relaxed_pair_lower_bounds":pair_min,"pinned_rows":fixed,"conflict_source_pairs":trouble})
	return result
