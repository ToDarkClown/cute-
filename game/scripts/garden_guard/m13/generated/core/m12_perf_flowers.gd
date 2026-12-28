extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m12_perf_flowers.gd
## Keep all original ring vertices, feather, AA, colors, painter order, draw calls
## and global floating-point addition order. Only exact absolute geometry is
## reused. Two generations bound memory even for continuously moving blooms.
const Old=preload("res://scripts/garden_guard/m13/generated/core/m67_flower_batch.gd")
const LIMIT:=32
static var recent:Dictionary={}
static var previous:Dictionary={}
static var hits:=0
static var misses:=0

static func paint(node:Node2D,head:Vector2,angle:float,bloom:Color,tall:bool)->void:
	# Existing shape palette has three/six discrete native angles; floats never
	# quantized. Nest separate angle/tall dictionaries to avoid float32 packing
	# of angle; only head was originally a Vector2.
	var style:=Vector2(angle,1.0 if tall else 0.0)
	# Old.paint uses precisely this same style key to choose petal offsets.
	if not Old.petals.has(style):
		var offsets:=PackedVector2Array()
		for i in 5:offsets.append(Vector2.from_angle(i*TAU/5.0+angle)*(2.65 if tall else 1.30))
		offsets.append(Vector2.ZERO)
		if tall:offsets.append(Vector2(-.6,-.45))
		Old.petals[style]=offsets
	var cache:Dictionary=recent.get(style,{})
	var points:PackedVector2Array
	if cache.has(head):
		hits+=1;points=cache[head]
	else:
		var prior:Dictionary=previous.get(style,{})
		if prior.has(head):
			hits+=1;points=prior[head]
		else:
			misses+=1
			var offsets:PackedVector2Array=Old.petals[style]
			for i in offsets.size():
				var radius:float=(2.0 if i<5 else (2.15 if i==5 else .78)) if tall else (.98 if i<5 else .86)
				points.append_array(Transform2D(0.0,head+offsets[i])*Old.ring(radius))
		# Limit PER STYLE, not a world/visual limit; no drawing is ever skipped.
		if cache.size()>=LIMIT:
			previous[style]=cache;cache={}
		cache[head]=points;recent[style]=cache
	RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(),Old.faces(7 if tall else 6),points,Old.tones(bloom,tall))
