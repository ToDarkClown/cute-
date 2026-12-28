extends "res://scripts/garden_guard/m13/generated/core/m3_road_surface.gd"
## Generated M13 runtime projection; source of truth: tests/m32_home_road_finish.gd
## The upright original forest crown has a real neighbouring lane to its north.
## Only the last 16px of its single short branch feather inward, by 2.7px
## per side on the 54px road. Same texture/ribbon/edge, never a separate tile;
## independent of skin and not referenced by enemy movement or hit testing.
const Terminal=preload("res://scripts/garden_guard/m13/generated/core/m32_terminal_art.gd")
const FINAL_SCALE:=.90
const LENGTH:=16.
var scanned:Dictionary={}
static func applies(lay:Dictionary)->bool:
	return lay.get("sample","")=="P12" and lay.get("scenery","")=="B2" and lay.get("home_spur",false)

static func warp(p:Vector2,lay:Dictionary)->Vector2:
	if not applies(lay):return p
	var hint:Dictionary=lay.lane_meta[0];var center:=Terminal.point(hint.end_cell)
	var d:=Vector2(hint.last_dir);var cross:=d.orthogonal()
	var dist:float=(center-p).dot(d);var side:float=(p-center).dot(cross)
	if dist>=LENGTH or dist< -31. or absf(side)>46.:return p
	var factor:=lerpf(FINAL_SCALE,1.,smoothstep(0.,LENGTH,maxf(dist,0.)))
	return p+cross*side*(factor-1.)

func _build_ribbon_mesh(w:float,shoulder:bool,uv:float=UV_SCALE,opacity:float=1.)->ArrayMesh:
	var source:=super._build_ribbon_mesh(w,shoulder,uv,opacity)
	if source==null or not applies(m3_layout):return source
	var out:=ArrayMesh.new()
	for k in source.get_surface_count():
		var arr:=source.surface_get_arrays(k);var vertices:Variant=arr[Mesh.ARRAY_VERTEX]
		var uvs:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		for i in vertices.size():
			var at:=Vector2(vertices[i].x,vertices[i].y);var p:=warp(at,m3_layout)
			vertices[i]=Vector3(p.x,p.y,0.) if vertices is PackedVector3Array else p
			uvs[i]=p/uv
		arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_TEX_UV]=uvs
		out.add_surface_from_arrays(source.surface_get_primitive_type(k),arr)
	if not shoulder and is_equal_approx(w,ROAD_HALF):
		# Measure the two outside base-ribbon vertices adjacent to the actual end.
		# They must change by exactly 10%, while the center stays on the real path.
		var before:Variant=source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var after:Variant=out.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var center:=Terminal.point(m3_layout.lane_meta[0].end_cell)
		for j in range(3,before.size()-3,RING_FACTORS.size()):
			if Vector2(before[j].x,before[j].y).distance_to(center)>.02:continue
			var wide:=Vector2(before[j-3].x,before[j-3].y).distance_to(Vector2(before[j+3].x,before[j+3].y))
			var narrow:=Vector2(after[j-3].x,after[j-3].y).distance_to(Vector2(after[j+3].x,after[j+3].y))
			scanned={"original_mesh_width":wide,"actual_mesh_width":narrow,"actual_scale":narrow/wide,"center_gap":Vector2(after[j].x,after[j].y).distance_to(center),"length":LENGTH}
			break
	return out

func _build_road_edges()->void:
	super._build_road_edges()
	for i in road_edge_lines.size():
		var segment:PackedVector2Array=road_edge_lines[i]
		for j in segment.size():segment[j]=warp(segment[j],m3_layout)
		road_edge_lines[i]=segment

func m3_cap_mesh_audit()->Dictionary:
	var result:=super.m3_cap_mesh_audit()
	result["forest_yard_mesh"]=scanned.duplicate()
	return result
