extends Node2D
## Generated M13 runtime projection; source of truth: tests/m32_b2_dressing.gd
## Render only the opt-in B2 underpainting and outer rim. One cached static
## draw pass; no physics, simulation RNG, grid occupation, UI or extra nodes
## per grass tuft. Host details elsewhere inherit their host sprite's bounce.
const INKS=["#61753a","#446c47","#9d601d","#132e32","#9378a3","#274842"]
const KITS=[["s5_scene_flower_patch","s5_scene_grass_tuft"],["s5_scene_grass_tuft","s5_scene_prop_stones"],
	["s5_scene_grass_tuft","s5_scene_grass_tuft"],["s5_scene_fern","s5_scene_wet_mushroom"],
	[],["s5_scene_fern","s5_scene_prop_stones"]]
var ground:Array=[]
var rim:Array=[]
var shadows:Array=[]
var ink:Color
var blocked_edges:=0
static var pool:GradientTexture2D
static func _brush()->GradientTexture2D:
	if pool==null:
		var g:=Gradient.new();g.offsets=PackedFloat32Array([0.,.48,.82,1.]);g.colors=PackedColorArray([Color(1.,1.,1.,.79),Color(1.,1.,1.,.55),Color(1.,1.,1.,.18),Color(1.,1.,1.,0.)])
		pool=GradientTexture2D.new();pool.gradient=g;pool.width=64;pool.height=48
		pool.fill=GradientTexture2D.FILL_RADIAL;pool.fill_from=Vector2(.5,.5);pool.fill_to=Vector2(1.,.5)
	return pool

func setup(v,lay:Dictionary)->void:
	var z:=clampi(int(lay.zone)-1,0,5);ink=Color(INKS[z]);ink.a=.25;_brush()
	var rng:=RandomNumberGenerator.new();rng.seed=int(lay.scene_seed) if str(lay.sample).begins_with("Q") else 8123+int(lay.sample.substr(1))*671
	var keep:Array[Rect2]=[]
	for g:Vector2i in lay.goal_cells:keep.append(Rect2(Vector2(60,88)+Vector2(g)*56.-Vector2(60,78),Vector2(120,112)))
	for m:Dictionary in lay.lane_meta:
		var gate:=Vector2(60,88)+Vector2(m.start_cell)*56.
		keep.append(Rect2(gate-Vector2(49,43),Vector2(98,86)))
	var treasure_tiles:Array=preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_footprint.gd").treasure_cells(lay)
	for id in lay.seals+treasure_tiles:
		keep.append(Rect2(Vector2(60+(int(id)%15)*56,88+floori(int(id)/15.)*56)-Vector2(24,27),Vector2(48,54)))
	for o:Dictionary in lay.props:
		var r:Rect2=o.rect;var size:=Vector2(r.size.x*.83+11.,r.size.y*.52+8.)
		var center:=r.get_center()+Vector2(0,r.size.y*.23)
		shadows.append(Rect2(center-size*.5,size))
	for row:Dictionary in lay.get("scenery_edges",[]):
		var r:Rect2=row.rect
		if not r.intersects(Rect2(0,0,960,540)):continue
		if _hits(r,keep):blocked_edges+=1;continue
		var tex:Texture2D=v.app.art.texture(str(row.alias))
		if tex!=null:rim.append([tex,r,float(row.get("alpha",1.))])
	var kit:Array=KITS[z]
	if not kit.is_empty():
		for id:int in lay.cell_to_pad:
			if rng.randi_range(0,4)!=0 or id in lay.seals or id in treasure_tiles or id in lay.get("top",[]):continue
			var at:=Vector2(60+(id%15)*56,88+floori(id/15.)*56)+Vector2(rng.randf_range(-7,7),rng.randf_range(-5,5))
			for j in 3:
				var sz:=rng.randf_range(11.,18.);var r:=Rect2(at+Vector2(rng.randf_range(-12,8),rng.randf_range(-5,6)),Vector2(sz,sz))
				if _hits(r,keep):continue
				var tex:Texture2D=v.app.art.texture(str(kit[rng.randi_range(0,kit.size()-1)]))
				if tex!=null:ground.append([tex,r,.52])
	queue_redraw()

func _hits(rect:Rect2,protected:Array[Rect2])->bool:
	for other in protected:
		if rect.intersects(other):return true
	return false

func _draw()->void:
	for r:Rect2 in shadows:draw_texture_rect(pool,r,false,ink)
	for items in [ground,rim]:
		for cmd:Array in items:draw_texture_rect(cmd[0],cmd[1],false,Color(1,1,1,cmd[2]))
