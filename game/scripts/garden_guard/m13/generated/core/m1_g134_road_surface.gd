extends "res://scripts/garden_guard/s5_route_surface.gd"
## Generated M13 runtime projection; source of truth: tests/m1_g134_road_surface.gd
## G134 C only. Two logical lanes turn right and share a last segment. Rounding
## both as separate Ls shapes the air between them into a notch. Paint the same
## geometry as one through ribbon plus one connected branch; the actor routes,
## path lengths, tiles, arrows and placement still use the original lanes.
var paint_paths:Array[PackedVector2Array]=[]
var join_point:=Vector2.INF

func _build_scene()->void:
	paint_paths.clear()
	join_point=Vector2.INF
	if lanes.size()==2 and not basket_terminals:
		var upper:=lanes[0]
		var lower:=lanes[1]
		var u:=upper.size()-1
		var l:=lower.size()-1
		while u>0 and l>0 and upper[u]==lower[l] and upper[u-1]==lower[l-1]:
			u-=1;l-=1
		if u>0 and l>0 and u+1<upper.size() and upper[u]==lower[l]:
			var toward_top:Vector2=(upper[u-1]-upper[u]).normalized()
			var toward_bottom:Vector2=(lower[l-1]-lower[l]).normalized()
			var outgoing:Vector2=(upper[u+1]-upper[u]).normalized()
			if toward_top.dot(toward_bottom)<-.99 and absf(toward_top.dot(outgoing))<.01:
				join_point=upper[u]
				var trunk:=upper.slice(0,u+1)
				for i in range(l-1,-1,-1):trunk.append(lower[i])
				paint_paths=[trunk,upper.slice(u)]
	super._build_scene()

func _extend_ends(points:PackedVector2Array)->PackedVector2Array:
	var extended:=super._extend_ends(points)
	if paint_paths.is_empty() or points.is_empty():return extended
	if points[0]==join_point:
		# The branch starts under the trunk. Extending its start to the edge
		# would paint a nonexistent fourth arm over real deployment cells.
		if extended.size()>points.size() and extended[0]!=points[0]:extended.remove_at(0)
	elif points[-1]==paint_paths[0][-1]:
		# Both ends of the through ribbon are map entrances. Replace the short
		# goal tuck at its tail with the same full mouth reach as at its head.
		var tail:Vector2=(points[-1]-points[-2]).normalized()
		var reach:=clampf(_border_reach(points[-1],tail),0.0,MOUTH_MAX_REACH)
		if reach>.5:
			if extended[-1]==points[-1]:extended.append(points[-1]+tail*reach)
			else:extended[-1]=points[-1]+tail*reach
	return extended

func _build_ribbon_mesh(half_width:float,shoulder:bool,uv_scale:float=UV_SCALE,global_alpha:float=1.0)->ArrayMesh:
	if paint_paths.is_empty():return super._build_ribbon_mesh(half_width,shoulder,uv_scale,global_alpha)
	var logical:=lanes
	lanes=paint_paths
	var joined:=super._build_ribbon_mesh(half_width,shoulder,uv_scale,global_alpha)
	lanes=logical
	return joined

func _build_road_edges()->void:
	if paint_paths.is_empty():super._build_road_edges();return
	var logical:=lanes
	lanes=paint_paths
	super._build_road_edges()
	lanes=logical

func _build_road_detail(rng:Array)->void:
	if paint_paths.is_empty():super._build_road_detail(rng);return
	var logical:=lanes
	lanes=paint_paths
	super._build_road_detail(rng)
	lanes=logical
