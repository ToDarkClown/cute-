extends Node2D
## Continuous G152-style road water for the twenty formal sluices. This presentation
## never sets a slow, allocates a path, or decides when the levee opens.
const LIQUID = preload("res://scripts/garden_guard/s7_sluice_contiguous_surface.gdshader")

var north: Dictionary = {}
var south: Dictionary = {}
var basin: Dictionary = {}
var shader_material: ShaderMaterial
var open_side := -1
var clock_s := -1.0
var common_exit := Vector2.INF
var north_last := Vector2.INF
var south_last := Vector2.INF

func prepare(lanes: Array, fork: Vector2, wet: Vector2, biome: String) -> void:
	var a := expanded(lanes[0])
	var z := expanded(lanes[2])
	var shared := 0
	while shared < mini(a.size(),z.size()) and a[-1-shared]==z[-1-shared]:
		shared+=1
	if shared>0:common_exit=a[-shared]
	var na := route_trace(lanes,fork,0)
	var sa := route_trace(lanes,fork,1)
	if not na.is_empty():north_last=na[-1]
	if not sa.is_empty():south_last=sa[-1]
	north=full_mesh(na,wet,true,false)
	south=full_mesh(sa,wet,true,true)
	basin=full_mesh(sa,wet,false,true)
	shader_material=ShaderMaterial.new()
	shader_material.shader=LIQUID
	var cool := 0.72 if biome=="region-05" else (0.30 if biome=="region-04" else (0.17 if biome=="region-06" else 0.0))
	shader_material.set_shader_parameter("cool_ground",cool)
	material=shader_material

func present(side:int,t:float) -> void:
	if side!=open_side:
		open_side=side
		queue_redraw()
	if t!=clock_s and shader_material!=null:
		clock_s=t
		shader_material.set_shader_parameter("clock_s",t)

func _draw() -> void:
	if open_side==1:
		draw_strip(south)
	elif open_side==0:
		draw_strip(north)
		# Water already in the real wetland stays there, without flowing through a shut gate.
		draw_strip(basin)

func draw_strip(row:Dictionary) -> void:
	var strip: ArrayMesh=row.get("mesh")
	if strip!=null and strip.get_surface_count()>0:
		draw_mesh(strip,null)

static func expanded(raw:Array)->PackedVector2Array:
	if raw.is_empty():return PackedVector2Array()
	var out:=PackedVector2Array([Vector2(raw[0][0],raw[0][1])])
	for k in range(1,raw.size()):
		var z:=Vector2(raw[k][0],raw[k][1]);var a:=out[-1];var off:=z-a
		var steps:=maxi(1,roundi(maxf(absf(off.x),absf(off.y))/56.))
		for j in range(1,steps+1):out.append(a+off*(float(j)/steps))
	return out

static func route_trace(lanes:Array,fork:Vector2,side:int)->PackedVector2Array:
	# Compare directed 56px grid steps, not compressed corners, before trimming the common exit.
	if lanes.size()!=4:return PackedVector2Array()
	var al:=expanded(lanes[side*2]);var bl:=expanded(lanes[(1-side)*2])
	var n:=0
	while n<mini(al.size(),bl.size()) and al[-1-n].is_equal_approx(bl[-1-n]):n+=1
	var points:=PackedVector2Array()
	var start:=al.find(fork)
	if start<0:return points
	for i in range(start,al.size()-maxi(n,1)+1):points.append(al[i])
	if points.size()<2:return PackedVector2Array()
	var c:=Curve2D.new();c.bake_interval=2.
	c.add_point(points[0])
	for i in range(1,points.size()-1):
		var a:=points[i-1].direction_to(points[i]);var z:=points[i].direction_to(points[i+1]);var m0:=points[i]
		if a.dot(z)>.998:continue
		c.add_point(m0-a*14,Vector2.ZERO,a*7.84);c.add_point(m0+z*14,-z*7.84,Vector2.ZERO)
	c.add_point(points[-1])
	var out:=PackedVector2Array();var total:=c.get_baked_length()
	for k in range(20,int(total)-8,2):
		var s:=float(k);var raw:=c.sample_baked(s);var t:=c.sample_baked(s-1).direction_to(c.sample_baked(s+1))
		out.append(raw-t.orthogonal()*(9.+1.15*sin(s*.029)+.75*cos(s*.069))*smoothstep(21.,41.,s))
	return out

static func alpha_fade(x:float,lo:float,hi:float)->float:
	return smoothstep(lo,lo+16.,x)*(1.-smoothstep(hi-16.,hi,x))

static func full_mesh(trace:PackedVector2Array,wet:Vector2,active:bool,include_wet:bool)->Dictionary:
	var pts:=PackedVector2Array();var ts:=PackedVector2Array();var colors:=PackedColorArray();var indices:=PackedInt32Array()
	var previous_sample:=-2
	var arclength:=0.;var wide:=0.;var throat:=0.;var max_wet_half:=0.;var wet_samples:=0
	var bank_y_min:=1000.;var bank_y_max:=-1000.;var nverts:=9
	for i in trace.size():
		if i>0:arclength+=trace[i].distance_to(trace[i-1])
		var z:=trace[i];var tangent:=trace[maxi(0,i-1)].direction_to(trace[mini(trace.size()-1,i+1)])
		var x:=z.x-wet.x
		var locally_wet:=include_wet and absf(z.y-wet.y)<25.0 and absf(x)<82.0
		var reach:=0.
		if locally_wet:
			reach=1.-smoothstep(28.,57.,absf(x))
			# Smooth asymmetry in the bed, one surface; the road center and main travel line stay visible.
			z.y=lerpf(z.y,wet.y+.75*sin(.117*x),1.-smoothstep(54.,82.,absf(x)))
		var alpha:=smoothstep(0.,12.,float(i)*2.)*smoothstep(0.,27.,float(trace.size()-i-1)*2.)
		if not active:
			if not locally_wet:continue
			alpha*=alpha_fade(x,-61.,61.)
		var half:=lerpf(7.4,21.15,reach)*(1.+0.045*sin(arclength*.091)+.028*sin(arclength*.167))
		if absf(x)<13. and locally_wet:
			wide=maxf(wide,half*2.)
		if locally_wet and absf(x)>58. and absf(x)<72.:
			throat=maxf(throat,half*2.)
		if locally_wet and alpha>.004:
			max_wet_half=maxf(max_wet_half,half)
			bank_y_min=minf(bank_y_min,z.y-half);bank_y_max=maxf(bank_y_max,z.y+half)
			wet_samples+=1
		var side:=tangent.orthogonal()
		for j in nverts:
			var u:=float(j)/float(nverts-1);var q:=u*2.-1.
			var k:=pts.size()
			pts.append(z+side*q*half);ts.append(Vector2(arclength,u))
			colors.append(Color(reach,1. if active else 0.,0.,alpha))
			if previous_sample==i-1 and j>0:
				indices.append_array(PackedInt32Array([k-nverts-1,k-nverts,k,k-nverts-1,k,k-1]))
		previous_sample=i
	var data:Array=[];data.resize(Mesh.ARRAY_MAX);data[Mesh.ARRAY_VERTEX]=pts;data[Mesh.ARRAY_TEX_UV]=ts;data[Mesh.ARRAY_COLOR]=colors;data[Mesh.ARRAY_INDEX]=indices
	var a:=ArrayMesh.new()
	if not indices.is_empty():a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return {"mesh":a,"water_width":wide,"run_width":throat,"bank_min":bank_y_min,"bank_max":bank_y_max,"max_wet_half":max_wet_half,"wet_samples":wet_samples}
