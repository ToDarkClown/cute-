extends RefCounted
# Experimental QA arm. Only reuses identical absolute GPU geometry. A changing head stays on
# the approved painter until it has appeared twice; no positional rounding or resampled art.
const Approved=preload("res://scripts/garden_guard/m13/generated/core/m12_perf_flowers.gd")
const Original=preload("res://tests/m67_flower_batch.gd")
const LIMIT:=160
static var bins:Dictionary={}
static var boundary:Dictionary={}
static var occupants:=0
static var applications:=0
static var allocated:=0
static var cold:=0
static var rotations:=0
static func reset()->void:
	bins.clear();boundary.clear();occupants=0;applications=0;allocated=0;cold=0;rotations=0
static func mesh_for(head:Vector2,angle:float,bloom:Color,tall:bool)->ArrayMesh:
	var offsets:=PackedVector2Array()
	for i in 5:offsets.append(Vector2.from_angle(i*TAU/5.0+angle)*(2.65 if tall else 1.30))
	offsets.append(Vector2.ZERO)
	if tall:offsets.append(Vector2(-.6,-.45))
	var points:=PackedVector2Array()
	for i in offsets.size():
		var radius:float=(2.0 if i<5 else (2.15 if i==5 else .78)) if tall else (.98 if i<5 else .86)
		points.append_array(Transform2D(0.,head+offsets[i])*Original.ring(radius))
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=points;arr[Mesh.ARRAY_INDEX]=Original.faces(offsets.size());arr[Mesh.ARRAY_COLOR]=Original.tones(bloom,tall)
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh
static func paint(node:Node2D,head:Vector2,angle:float,bloom:Color,tall:bool)->void:
	var style:=Vector2(angle,1. if tall else 0.)
	var by_tone:Dictionary=bins.get_or_add(style,{})
	var points:Dictionary=by_tone.get_or_add(bloom,{})
	var mesh:ArrayMesh=points.get(head)
	if mesh!=null:
		applications+=1;node.draw_mesh(mesh,null);return
	var seen_style:Dictionary=boundary.get_or_add(style,{})
	var seen:Dictionary=seen_style.get_or_add(bloom,{})
	if seen.has(head):
		if occupants>=LIMIT:
			bins.clear();occupants=0;rotations+=1
			by_tone=bins.get_or_add(style,{});points=by_tone.get_or_add(bloom,{})
		mesh=mesh_for(head,angle,bloom,tall);points[head]=mesh;occupants+=1;allocated+=1;applications+=1
		node.draw_mesh(mesh,null);return
	if seen.size()>=48:seen.clear()
	seen[head]=true;cold+=1
	Approved.paint(node,head,angle,bloom,tall)
