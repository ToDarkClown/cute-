extends "res://scripts/garden_guard/s5_route_surface.gd"
## Generated M13 runtime projection; source of truth: tests/m3_road_surface.gd
## Reuse themed ribbons and textures, but draw each real undirected edge once.
## This is presentation data: enemy distances always follow the original lanes.
var m3_layout:Dictionary={}
var chains:Array[PackedVector2Array]=[]
var extensions:Dictionary={}
var endcaps:Dictionary={}

func _build_scene()->void:
	var graph:Dictionary={}
	extensions.clear();endcaps.clear()
	for i in lanes.size():
		var p:PackedVector2Array=lanes[i]
		if p.size()<2:continue
		for j in range(1,p.size()):
			var step:=p[j-1].direction_to(p[j])*56.0
			var count:=roundi(p[j].distance_to(p[j-1])/56.0)
			for k in count:
				var a:=p[j-1]+step*k
				var b:=p[j-1]+step*(k+1)
				if not graph.has(a):graph[a]=[]
				if not graph.has(b):graph[b]=[]
				if not graph[a].has(b):graph[a].append(b);graph[b].append(a)
		var meta:Dictionary=m3_layout.lane_meta[i]
		if meta.entrance!="interior":
			var d:=p[1].direction_to(p[0])
			var sides:Dictionary=extensions.get(p[0],{})
			sides[d]=minf(145.0,_border_reach(p[0],d))
			extensions[p[0]]=sides
	# The endpoint is the door/platform, not an extra phantom road cell.
	chains.clear()
	var visited:Dictionary={}
	for a:Vector2 in graph:
		for b:Vector2 in graph[a]:
			if _seen(visited,a,b) or _partner(graph,a,b)!=Vector2.INF:continue
			chains.append(_walk(graph,visited,a,b))
	for a:Vector2 in graph:
		for b:Vector2 in graph[a]:
			if not _seen(visited,a,b):chains.append(_walk(graph,visited,a,b))
	for p:Vector2 in graph:
		if graph[p].size()==1 and not extensions.has(p):
			endcaps[p]=Vector2(graph[p][0]).direction_to(p)
	var actual:=lanes
	lanes=chains
	super._build_scene()
	lanes=actual

# The base sampler stops at floor(total/step)*step. A cap drawn from the
# exact endpoint would otherwise leave a 0–7 px grass seam in the road.
func _resample(points:PackedVector2Array,step:float)->PackedVector2Array:
	var samples:=super._resample(points,step)
	if not samples.is_empty() and not samples[-1].is_equal_approx(points[-1]):samples.append(points[-1])
	return samples

func _terminal_width(remaining:float)->float:
	# The original dual stage's taper tucked under its dock. P10 has two real
	# upright baskets, no dock; the bank and cap use one continuous width.
	if m3_layout.get("sample","")=="P10" or m3_layout.get("special",{}).get("kind","")=="dual":return 1.0
	return super._terminal_width(remaining)

func m3_cap_mesh_audit()->Dictionary:
	if road_mesh==null or road_mesh.get_surface_count()<1:return {"checked":0,"max_gap":-1.}
	# Inspect the ACTUAL base ribbon vertices, never the separate cap mesh.
	var vertices=road_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var largest:=0.;var items:Dictionary={}
	for at:Vector2 in endcaps:
		var best:=INF
		for i in range(3,vertices.size(),RING_FACTORS.size()):
			best=minf(best,at.distance_to(Vector2(vertices[i].x,vertices[i].y)))
		items[str(at)]=best;largest=maxf(largest,best)
	return {"checked":items.size(),"max_gap":largest,"endcaps":items,"terminal_width_factor":_terminal_width(0.)}

func _partner(graph:Dictionary,at:Vector2,from:Vector2)->Vector2:
	var adj:Array=graph[at]
	if adj.size()==2:return adj[0] if adj[1]==from else adj[1]
	var across:=at*2.0-from
	return across if across in adj else Vector2.INF

func _edge_id(a:Vector2,b:Vector2)->Vector2i:
	var x:=roundi((a.x-60)/56.0)+15*roundi((a.y-88)/56.0)
	var y:=roundi((b.x-60)/56.0)+15*roundi((b.y-88)/56.0)
	return Vector2i(mini(x,y),maxi(x,y))

func _seen(visited:Dictionary,a:Vector2,b:Vector2)->bool:
	return visited.has(_edge_id(a,b))

func _walk(graph:Dictionary,visited:Dictionary,a:Vector2,b:Vector2)->PackedVector2Array:
	var points:=PackedVector2Array([a])
	while not _seen(visited,a,b):
		visited[_edge_id(a,b)]=true
		var c:=_partner(graph,b,a)
		if c==Vector2.INF or _seen(visited,b,c):
			points.append(b);break
		if (b-a)!=(c-b):points.append(b)
		a=b;b=c
	return points

# A one-neighbour terminal or inner hatch must not expose the rectangular
# cross-section of a ribbon. Use the same atlas, UVs and feather as its ground,
# only within the far half of the terminal tile; this is not a travel segment.
func _build_ribbon_mesh(w:float,shoulder:bool,uv:float=UV_SCALE,opacity:float=1.0)->ArrayMesh:
	var mesh:=super._build_ribbon_mesh(w,shoulder,uv,opacity)
	if mesh==null or endcaps.is_empty():return mesh
	var cfg:Dictionary=theme.get("road",{})
	var tint:=Color(cfg.get("shoulder","#7f6847") if shoulder else cfg.get("tint","#ffffff"))
	var alpha:=opacity*(float(cfg.get("shoulder_alpha",.34)) if shoulder else 1.0)
	var vertices:=PackedVector2Array();var uvs:=PackedVector2Array()
	var colors:=PackedColorArray();var indices:=PackedInt32Array()
	var factors:=[.01,.62,.87,1.0];var alphas:=[1.0,1.0,.62,0.0]
	for at:Vector2 in endcaps:
		var d:Vector2=endcaps[at];var side:=d.orthogonal();var base:=vertices.size()
		for arc in 17:
			var angle:float=-PI*.5+PI*arc/16.0
			var vector:Vector2=w*(side*sin(angle)+d*cos(angle)*.60)
			for ri in 4:
				var p:=at+vector*float(factors[ri])
				vertices.append(p);uvs.append(p/uv);colors.append(Color(tint,float(alphas[ri])*alpha))
			if arc<16:
				for ri in 3:
					var a:=base+arc*4+ri;var b:=a+1;var c:=a+4
					indices.append_array(PackedInt32Array([a,c,b,b,c,c+1]))
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_TEX_UV]=uvs
	arr[Mesh.ARRAY_COLOR]=colors;arr[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

func _extend_ends(points:PackedVector2Array)->PackedVector2Array:
	var out:=points.duplicate()
	if out.size()<2:return out
	for end in [0,-1]:
		var at:Vector2=points[end]
		var d:=points[1 if end==0 else -2].direction_to(at)
		var reach:=float(extensions.get(at,{}).get(d,0.0))
		if reach>0.5:
			if end==0:out.insert(0,at+d*reach)
			else:out.append(at+d*reach)
	return out
