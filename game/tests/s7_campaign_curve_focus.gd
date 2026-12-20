extends "res://tests/s7_campaign_curve_audit.gd"
## Observe attack destinations at real resolution, separately for distinct vs overlapping route segments.
class Focus extends "res://scripts/garden_guard/s5_combat_v2.gd":
	var hits:Dictionary={}
	var routes:Array=[]
	var edges:Array=[]
	func geometry(b:Dictionary)->void:
		if not edges.is_empty():return
		for way in b.route.lanes:
			var es:Array=[]
			for i in range(1,way.size()):
				var a:=Vector2(way[i-1][0],way[i-1][1]);var z:=Vector2(way[i][0],way[i][1])
				if a.distance_squared_to(z)>0.1:es.append([a,z,a.direction_to(z)])
			edges.append(es)
	func segment_is_shared(b:Dictionary,e:Dictionary)->bool:
		geometry(b)
		var lane:int=e.lane
		if lane<0 or lane>=edges.size():return true
		var pos0:Vector2=m.enemy_position(e);var best:=INF;var tangent:=Vector2.ZERO
		for s in edges[lane]:
			var closest:=Geometry2D.get_closest_point_to_segment(pos0,s[0],s[1]);var dist:=pos0.distance_squared_to(closest)
			if dist<best:best=dist;tangent=s[2]
		if best>4.:return true
		for i in edges.size():
			if i==lane:continue
			for s in edges[i]:
				var dir:Vector2=s[2]
				if absf(dir.dot(tangent))<.96:continue
				# Shared path geometry must continue on at least one side, not just meet at one knot.
				var a:Vector2=s[0];var z:Vector2=s[1]
				if pos0.distance_squared_to(Geometry2D.get_closest_point_to_segment(pos0,a,z))>2.25:continue
				var before:=pos0-tangent*3.;var after:=pos0+tangent*3.
				if before.distance_squared_to(Geometry2D.get_closest_point_to_segment(before,a,z))<=2.25 or after.distance_squared_to(Geometry2D.get_closest_point_to_segment(after,a,z))<=2.25:return true
		return false
	func apply_attack(action:Dictionary,chains:Dictionary)->int:
		var b:Dictionary=m.state.battle
		var guard:Dictionary={};var enemy:Dictionary={}
		for g in b.guardians:
			if int(g.id)==int(action.from):guard=g;break
		if not guard.is_empty():
			for e in b.enemies:
				if int(e.id)==int(action.to):enemy=e;break
		if guard.is_empty() or enemy.is_empty() or int(enemy.hp)<=0:return super.apply_attack(action,chains)
		var before:int=enemy.hp
		var shared:=segment_is_shared(b,enemy)
		var wave:int=b.wave+1;var lane:int=enemy.lane;var p:int=guard.pad;var tickno:int=b.tick
		var where:Vector2=m.enemy_position(enemy);var kind:String=action.kind
		if guard.actor=="mushroom" and kind=="normal":kind="primary" if action.get("primary",false) else "splash"
		var key:String="%s|%s|%s|%s|%s|%s"%[wave,guard.actor,p,lane,"shared" if shared else "distinct",kind]
		var after:int=super.apply_attack(action,chains)
		var consumed:int=maxi(0,before-int(enemy.hp))
		if consumed>0:
			if not hits.has(key):hits[key]={"hits":0,"hp":0,"kills":0,"first_tick":tickno,"last_tick":tickno,"first_xy":[where.x,where.y],"last_xy":[]}
			var stat:Dictionary=hits[key];stat.hits+=1;stat.hp+=consumed;stat.kills+=int(before>0 and enemy.hp<=0);stat.last_tick=tickno;stat.last_xy=[where.x,where.y]
		return after
var observer:Focus
func build_model(id:String,profile:String):
	var m=super.build_model(id,profile)
	if m!=null:observer=Focus.new(m);m.combat=observer
	return m
func audit(id:String,profile:String,variant:int)->Dictionary:
	var r:=super.audit(id,profile,variant)
	if observer!=null:r["lane_hit_attribution"]={"fields":"wave|actor|guard pad|target lane|non-shared or shared segment|attack kind","hits":observer.hits};observer=null
	return r
