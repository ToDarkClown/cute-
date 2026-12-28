extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m67_flower_batch.gd
## Optional native geometry only. No texture baking, atlas resampling, filtering, skips, or reduced tessellation.
## Compare on the actual 4.7.2 Compatibility renderer; master/4.7 circles are not a binary compatibility promise.
## Upstream reference: github.com/godotengine/godot/blob/4.7-stable/servers/rendering/renderer_canvas_cull.cpp (MIT).
const SEG:=64
const FEATHER:=1.25
static var rings:Dictionary={}
static var indices:Dictionary={}
static var palettes:Dictionary={}
static var petals:Dictionary={}

static func ring(radius:float)->PackedVector2Array:
	if rings.has(radius):return rings[radius]
	var inner:float=maxf(0,radius-FEATHER*.25)
	var outer:float=inner+FEATHER*(inner if 2*inner<1 else 1.0)
	# Force float32 angle step/angle before unit-vector computation, as in native rendering.
	var step:float=Vector2(TAU/SEG,0).x
	var r:=PackedVector2Array();r.resize(3*(SEG+1)+1)
	var base:int=SEG+2
	for i in SEG+1:
		var u:=Vector2.from_angle(Vector2(step*i,0).x)
		r[i]=u*inner;r[base+2*i]=r[i];r[base+2*i+1]=u*outer
	r[SEG+1]=Vector2.ZERO
	rings[radius]=r;return r

static func faces(n:int)->PackedInt32Array:
	if indices.has(n):return indices[n]
	var idx:=PackedInt32Array();idx.resize(n*SEG*9)
	var at:=0
	for h in n:
		var offset:int=h*(3*(SEG+1)+1)
		for i in SEG:
			idx[at]=offset+SEG+1;idx[at+1]=offset+i;idx[at+2]=offset+i+1;at+=3
		var base:int=offset+SEG+2
		for i in SEG:
			var a:int=base+2*i
			idx[at]=a;idx[at+1]=a+1;idx[at+2]=a+2
			idx[at+3]=a+2;idx[at+4]=a+1;idx[at+5]=a+3;at+=6
	indices[n]=idx;return idx

static func tones(bloom:Color,tall:bool)->PackedColorArray:
	var key:String=str(tall)+"/"+bloom.to_html()
	if palettes.has(key):return palettes[key]
	var colors:=PackedColorArray()
	for j in (7 if tall else 6):
		var c:Color=bloom if j<5 else (Color("#c18b49") if tall else Color(.69,.40,.15,.96))
		if j==6:c=Color("#ffe195")
		var zero:=Color(c,0.0)
		for _i in SEG+2:colors.append(c)
		for _i in SEG+1:colors.append(c);colors.append(zero)
	palettes[key]=colors;return colors

static func paint(node:Node2D,head:Vector2,angle:float,bloom:Color,tall:bool)->void:
	var key:=Vector2(angle,1 if tall else 0)
	if not petals.has(key):
		var offsets:=PackedVector2Array()
		for i in 5:offsets.append(Vector2.from_angle(i*TAU/5.0+angle)*(2.65 if tall else 1.30))
		offsets.append(Vector2.ZERO)
		if tall:offsets.append(Vector2(-.6,-.45))
		petals[key]=offsets
	var points:=PackedVector2Array()
	var offsets:PackedVector2Array=petals[key]
	for i in offsets.size():
		var radius:float=(2.0 if i<5 else (2.15 if i==5 else .78)) if tall else (.98 if i<5 else .86)
		# Offset in absolute local coordinates before adding the circle's ring, preserving old floating-point order.
		points.append_array(Transform2D(0.0,head+offsets[i])*ring(radius))
	RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(),faces(offsets.size()),points,tones(bloom,tall))
