extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m1_g134_layout.gd
## M1 only. Both layouts use stable row-major logical IDs; pad arrays are generated once.
## Pixel sources (alpha >12 bounds) and original pivots verified against the registered
## autumn artwork. No copy/import/overwrite of the artwork is necessary.
const Routes = preload("res://scripts/garden_guard/s5_routes.gd")
const NEW_PATHS = [[[0,1],[4,1],[4,3],[7,3],[7,1],[11,1],[11,3],[14,3]],[[0,6],[8,6],[8,5],[11,5],[11,3],[14,3]]]
const SPECS = [
	["s74_autumn_hero_harvest_apple_tree","res://assets/garden_guard_s7_4/autumn/props/hero_harvest_apple_tree.png",Vector2i(2,2),Vector2(.51773,.842308),Rect2(2,2,137,126)],
	["s74_autumn_hero_copper_market","res://assets/garden_guard_s7_4/autumn/props/hero_copper_market.png",Vector2i(2,1),Vector2(.5,.811881),Rect2(2,2,163,97)],
	["s74_autumn_hero_wheat_bale","res://assets/garden_guard_s7_4/autumn/props/hero_wheat_bale.png",Vector2i(1,1),Vector2(.489796,.625),Rect2(2,2,45,32)],
	["s74_autumn_hero_copper_barn","res://assets/garden_guard_s7_4/autumn/props/hero_copper_barn.png",Vector2i(2,2),Vector2(.5,.752137),Rect2(2,2,166,113)]]
# The C2 art pass adds scene groups rather than scattered one-offs.
# Every upright scene piece has a true, visible footprint. Furrows and
# apple crates sit below units and never add an invisible blocked square.
const C_PROPS = [
	["s74_autumn_cider_press","res://assets/garden_guard_s7_4/autumn/props/s74_autumn_cider_press.png",Vector2i(2,2),Vector2(0.5,0.84),Rect2(2,2,198,212),Vector2i(2,4)],
	["s74_autumn_sprite_037","res://assets/garden_guard_s7_4/autumn/props/s74_autumn_sprite_037.png",Vector2i(2,2),Vector2(0.485148515,0.870967742),Rect2(2,2,97,89),Vector2i(12,0)],
	["s74_autumn_harvest_wain","res://assets/garden_guard_s7_4/autumn/props/s74_autumn_harvest_wain.png",Vector2i(1,1),Vector2(0.5,0.82),Rect2(2,2,247,191),Vector2i(13,5)],
	["s74_autumn_pumpkin_patch","res://assets/garden_guard_s7_4/autumn/props/s74_autumn_pumpkin_patch.png",Vector2i(1,1),Vector2(0.5,0.79),Rect2(1,1,108,76),Vector2i(6,7)],
	["s74_autumn_bound_wheat","res://assets/garden_guard_s7_4/autumn/props/s74_autumn_bound_wheat.png",Vector2i(1,1),Vector2(0.5,0.81),Rect2(1,1,108,110),Vector2i(6,2)]]
const C_DECOR = [
	["s74_autumn_hero_harvest_furrows","res://assets/garden_guard_s7_4/autumn/props/hero_harvest_furrows.png",Rect2(2,2,235,121),Rect2(81,63,98,50.46)],
	["s74_autumn_hero_harvest_furrows","res://assets/garden_guard_s7_4/autumn/props/hero_harvest_furrows.png",Rect2(2,2,235,121),Rect2(48,462,87,44.8)],
	["s74_autumn_hero_apple_crate","res://assets/garden_guard_s7_4/autumn/props/hero_apple_crate.png",Rect2(2,2,40,36),Rect2(121,371,23,20.7)],
	["s74_autumn_hero_apple_crate","res://assets/garden_guard_s7_4/autumn/props/hero_apple_crate.png",Rect2(2,2,40,36),Rect2(236,374,20,18)]]
const ZERO = Vector2(32,60)
const STEP = 56.0

static func cell_at(p:Vector2)->int:
	var g:=(p-ZERO)/STEP
	return -1 if g.x<0 or g.y<0 or g.x>=15 or g.y>=8 else floori(g.y)*15+floori(g.x)

static func center(id:int)->Vector2:
	return Vector2(60+56*(id%15),88+56*floori(float(id)/15.0))

static func build(stage:Dictionary,mode:String)->Dictionary:
	var fresh:=mode=="new-road"
	var recipe:Dictionary=stage.recipe.duplicate(true)
	if fresh:
		recipe.variants[0].paths=NEW_PATHS.duplicate(true)
		recipe.facility_cells=[[5,3],[8,6]]
	var paths:Array=recipe.variants[0].paths
	var blocked:Dictionary={}
	for lane in paths:
		for c in Routes.expand(lane):blocked[int(c[1])*15+int(c[0])]="road"
	# The old draft reserved four cells. Only (14,2)'s centre is under the actual
	# landmark. The others have open feet; do not ban them because of a shadow.
	blocked[44]="goal"
	var positions:=[Vector2i(0,4),Vector2i(8,3) if fresh else Vector2i(6,3),Vector2i(4,5),Vector2i(12,6)]
	var props:Array=[]
	var specs:Array=SPECS.duplicate()
	if fresh:
		for spec:Array in C_PROPS:
			specs.append(spec)
			positions.append(spec[5])
	for i in specs.size():
		var spec:Array=specs[i]
		var origin:Vector2i=positions[i]
		var size_:Vector2i=spec[2]
		props.append({"id":"autumn_prop_%d"%i,"alias":spec[0],
			"asset":spec[1],
			"origin":origin,"size":size_,"pivot":spec[3],"source_rect":spec[4]})
		for dy in size_.y:
			for dx in size_.x:
				var key:=(origin.y+dy)*15+origin.x+dx
				assert(not blocked.has(key),"G134 M1 obstacle intersects a road/goal")
				blocked[key]="prop"
	# B: nearest legal grid centres to real R2 box (564,270), hay (664,175), vault
	# (366,324). Move only the market in B so the first cache stays where it was.
	var boxes:Dictionary={"box":47,"hay":114,"vault":6} if fresh else {"box":54,"hay":41,"vault":65}
	# Spend the existing two-grain choice on a stronger inside corner; (9,4) is free.
	var seal:int=70 if fresh else 42
	var high:int=35 if fresh else 33
	var cells:Array=[]
	var to_pad:Dictionary={}
	var to_cell:Array=[]
	for id in 120:
		if blocked.has(id):continue
		to_pad[id]=cells.size()
		to_cell.append(id)
		cells.append([id%15,floori(float(id)/15)])
	for key in boxes.values():assert(to_pad.has(key) and key!=seal)
	assert(to_pad.has(seal) and to_pad.has(high))
	recipe.pad_cells=cells
	recipe.highground_pad=to_pad[high]
	recipe.id=stage.recipe.id+"-M1-"+("C2" if fresh else "B1")
	var trial:Dictionary=stage.duplicate(true)
	trial.recipe=recipe
	trial.grain_pad_ids=[to_pad[seal]]
	trial.route_pool=[recipe.id]
	var decors:Array=[]
	if fresh:
		for d:Array in C_DECOR:
			decors.append({"alias":d[0],"asset":d[1],"source_rect":d[2],"rect":d[3]})
	return {"level":trial,"revision":recipe.id,"mode":mode,"permanent":blocked,
		"props":props,"decors":decors,"boxes":boxes,"seals":[seal],"pad_to_cell":to_cell,"cell_to_pad":to_pad,
		"paths":paths,"facility_cells":recipe.facility_cells,"highground_cell":high}
