extends RefCounted
## Read-only diagnostic measurements, enabled only by --m10-spacing-probe.
const Space=preload("res://tests/m10_spacing.gd")
var waves:Dictionary={}
var runs:Dictionary={}
var origin:Dictionary={}
var peak_positions:Dictionary={}
var peak_ratio:=0.0
var wave_key:=""
func current(m)->Dictionary:
	var b:Dictionary=m.state.battle
	var k:=str(b.id)+":"+str(b.wave)
	if not waves.has(k):
		waves[k]={"wave":int(b.wave)+1,"ticks":0,"spawned":0,"direct":0,"special_or_split":0,"max_entry_delay":0,"delayed_entries":0,
			"ordinary_pair_frames":0,"severe_pair_frames":0,"peak_severe_run":0,"episodes_8_ticks":0,"episodes_20_ticks":0,
			"entry_severe_frames":0,"turn_severe_frames":0,"merge_severe_frames":0,"controlled_severe_frames":0,"blocked_severe_frames":0,
			"ranged_stop_severe_frames":0,"special_severe_frames":0,"scans":0,"active_sum":0,"peak_alive":0,"peak_body_overlap":0.,
			"leak":[],"deaths":0,"total_arrival_age":0,"min_arrival_tick":-1,"max_arrival_tick":-1,"max_debt":0.0,
			"push_actual_px":0.0,"lane_changes":0}
	if wave_key!=k:wave_key=k;runs.clear()
	return waves[k]
func birth(m,e:Dictionary,s:Dictionary)->void:
	var a:=current(m);var t:int=m.state.battle.tick
	var delay:=maxi(0,t-int(s.get("m10_entry_due",s.get("at_tick",t))))
	a.spawned+=1
	if s.has("distance") or s.has("ambush_progress") or s.get("cart_hunter",false) or s.get("boss",false):a.special_or_split+=1
	else:a.direct+=1
	a.max_entry_delay=maxi(a.max_entry_delay,delay)
	a.delayed_entries+=int(delay>0)
	origin[e.id]=t
func action_departures(m)->void:
	var b:Dictionary=m.state.battle
	var a:=current(m)
	for e:Dictionary in b.enemies:
		if e.hp<=0:
			a.deaths+=1;origin.erase(e.id)
		elif e.distance>=m.path_length(e.lane):
			var t:int=b.tick;var from:int=origin.get(e.id,t)
			a.total_arrival_age+=t-from
			a.min_arrival_tick=t if int(a.min_arrival_tick)<0 else mini(a.min_arrival_tick,t)
			a.max_arrival_tick=maxi(a.max_arrival_tick,t)
			a.leak.append([e.id,e.actor,e.lane,t,t-from])
			origin.erase(e.id)
func observe(m,before:Dictionary)->void:
	var b:Dictionary=m.state.battle
	var a:=current(m);a.ticks=b.tick+1;a.scans+=1
	var grid:Dictionary={};var active:Dictionary={}
	var frame_positions:Array=[]
	for e:Dictionary in b.enemies:
		if e.hp<=0 or e.burrow_state=="underground":continue
		var p:Vector2=m.enemy_position(e);var sz:=Space.entity_body(m,e)
		var prev:Vector2=before.get(e.id,Vector2(e.lane,e.distance))
		var blocked:bool=e.target!=-1 or e.get("outpost_held",false)
		var ranged:bool=e.actor in ["shell_thrower","chestnut_slinger"] and e.pose in ["windup","attack","interrupt"]
		var special:bool=e.has("boss") or e.get("cart_hunter",false) or e.burrow_state!="ground" or e.actor=="slimelet"
		var controlled:bool=e.get("slow",0.)>0. or e.get("control_until",0)>b.tick or e.distance<prev.y or e.get("freeze_until",0)>b.tick
		var turn:bool=Space.direction(m,e).dot(Space.direction(m,{"lane":e.lane,"distance":maxf(0.,float(e.distance)-8.)}))<.98
		var item:Dictionary={"p":p,"size":sz,"id":e.id,"lane":e.lane,"entry":float(e.distance)<168.,"blocked":blocked,"ranged":ranged,"controlled":controlled,"special":special,"turn":turn}
		a.push_actual_px+=maxf(0.,prev.y-float(e.distance))
		a.lane_changes+=int(e.lane!=int(prev.x))
		a.max_debt=maxf(a.max_debt,float(e.get("m10_lane_debt",e.get("m67_debt",0.))))
		for other:Dictionary in Space.nearby(grid,p):
			var ratio:=Space.overlap(p,sz,other.p,other.size)
			if ratio<=.20:continue
			a.ordinary_pair_frames+=int(not item.special and not other.special)
			if ratio<=.58:continue
			var k:=Vector2i(mini(e.id,other.id),maxi(e.id,other.id))
			var n:int=runs.get(k,0)+1;active[k]=n
			a.severe_pair_frames+=1;a.peak_severe_run=maxi(a.peak_severe_run,n)
			a.episodes_8_ticks+=int(n==8);a.episodes_20_ticks+=int(n==20)
			a.entry_severe_frames+=int(item.entry or other.entry)
			a.turn_severe_frames+=int(item.turn or other.turn)
			a.merge_severe_frames+=int(item.lane!=other.lane)
			a.controlled_severe_frames+=int(item.controlled or other.controlled)
			a.blocked_severe_frames+=int(item.blocked or other.blocked)
			a.ranged_stop_severe_frames+=int(item.ranged or other.ranged)
			a.special_severe_frames+=int(item.special or other.special)
			a.peak_body_overlap=maxf(a.peak_body_overlap,ratio)
		Space.add(grid,p,item);frame_positions.append([e.id,e.actor,e.lane,float(e.distance),p.x,p.y,sz.x,sz.y,blocked,ranged,controlled])
	a.active_sum+=frame_positions.size();a.peak_alive=maxi(a.peak_alive,frame_positions.size())
	if active.size()>peak_ratio:
		peak_ratio=active.size()
		peak_positions={"wave":int(b.wave)+1,"tick":int(b.tick),"pairs":active.size(),"bodies":frame_positions}
	runs=active

func receipt()->Dictionary:
	return {"method":"projected nontransparent-core intersection / smaller body's area, fixed 20 Hz; severe >58%; consecutive 8/20 ticks counted; categories overlap; regional boss alpha core, G250 static authored silhouette; animation extremes estimated",
		"peak":peak_positions,"waves":waves.duplicate(true)}

