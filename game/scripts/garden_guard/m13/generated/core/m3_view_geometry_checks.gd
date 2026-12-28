extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3_view_geometry_checks.gd
## Snapshot of the actual loaded meshes, visual endpoints and warehouse bounds.
## No movement, random draws, bank writes, inputs or hidden state changes.
static func edges_for(paths:Array)->Dictionary:
	var out:Dictionary={}
	for path in paths:
		for j in range(1,path.size()):
			var a:Vector2=path[j-1];var b:Vector2=path[j]
			var d:=a.direction_to(b)*56.0
			for i in roundi(a.distance_to(b)/56.0):
				var p:=a+d*i;var q:=p+d
				var pi:=roundi((p.x-60)/56.0)+15*roundi((p.y-88)/56.0)
				var qi:=roundi((q.x-60)/56.0)+15*roundi((q.y-88)/56.0)
				var key:="%d:%d"%[mini(pi,qi),maxi(pi,qi)]
				out[key]=int(out.get(key,0))+1
	return out

static func run(v)->Dictionary:
	var lay:Dictionary=v.app.model.m1_layout()
	var sf=v.route_surface
	var bad:Array=[]
	var logical:Dictionary=edges_for(sf.lanes)
	var image:Dictionary
	var s0:bool=lay.sample=="S0"
	if s0:
		image=edges_for(sf.paint_paths)
		if sf.join_point==Vector2.INF:bad.append("Legacy C2 junction not painted")
	else:
		image=edges_for(sf.chains)
		if sf.road_mesh==null:bad.append("Road mesh absent")
		for meta:Dictionary in lay.lane_meta:
			var p:=Vector2(60,88)+Vector2(meta.start_cell)*56.0
			var d:=-Vector2(meta.first_dir)
			var ext:float=sf.extensions.get(p,{}).get(d,0.0)
			if meta.entrance=="interior" and ext>0.01:bad.append("Fake external mouth")
			elif meta.entrance!="interior" and ext<=0.01:bad.append("Missing edge mouth")
	for k in logical:
		if int(image.get(k,0))!=1:bad.append("Missing/repainted edge "+str(k))
	for k in image:
		if not logical.has(k):bad.append("Phantom road "+str(k))
	var door:Vector2=v._granary_entry()
	var expected:=Vector2(60,88)+Vector2(lay.goal_cell)*56.0
	if door.distance_to(expected)>.01:bad.append("Objective not at endpoint")
	var home:Rect2=v.active_granary_layout().visible_rect
	var roof_plate:Vector2=v.m1_warehouse_plate_center()-v.MAP_ORIGIN
	var cap:Dictionary={}
	if not s0:
		cap=sf.m3_cap_mesh_audit()
		if cap.get("checked",-1)!=sf.endcaps.size() or float(cap.get("max_gap",-1))<0.0 or float(cap.max_gap)>.02:bad.append("Painted ribbon and end cap leave a gap")
		if home.position.y-roof_plate.y < -1.0 or home.position.y-roof_plate.y>49.0 or absf(home.get_center().x-roof_plate.x)>23:bad.append("Health plate is not bound to the visible roof")
		var body:=Vector2(60,88)+Vector2(lay.goal_cells[0])*56.0
		if not home.has_point(body):bad.append("Home not on reserved land")
		for c:int in lay.pad_to_cell:
			var p:=Vector2(60+(c%15)*56,88+floori(c/15.0)*56)
			if home.has_point(p):bad.append("Roof covers deployable foot: "+str(c))
	return {"revision":str(lay.revision),"map":str(lay.sample),"painted_unique_edges":image.size(),"home_rect":str(home),
		"base_cap_mesh":cap,"warehouse_door":str(door),"health_bar_center":str(v.m1_warehouse_plate_center()-v.MAP_ORIGIN),"test_source":"engine-loaded view geometry; ready.native distinguishes native display from headless","errors":bad}
