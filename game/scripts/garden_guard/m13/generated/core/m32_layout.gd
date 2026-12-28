extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m32_layout.gd
## Isolated P01..P12 build. Source stage (including nested arrays) remains owned by its catalog.
## Row-major pads include all recoverable boxes and seals, but never a road/warehouse/solid.
const B1 = preload("res://scripts/garden_guard/m13/generated/core/m32_blueprints.gd")
const B2 = preload("res://scripts/garden_guard/m13/generated/core/m32_b2_blueprints.gd")
const Routes = preload("res://scripts/garden_guard/s5_routes.gd")
const M3 = preload("res://scripts/garden_guard/m13/generated/core/m3_layout.gd")
const Holiday = preload("res://scripts/garden_guard/m13/generated/core/m32_snow_scenery.gd")
const Samples := ["P01","P02","P03","P04","P05","P06","P07","P08","P09","P10","P11","P12"]
# Opt-in second-batch overlay. The appendix/B1 roads remain the frozen control.
# P04 has a live north/south trunk: use the existing west reserve instead of
# sending one stream backwards. Other opposed approaches have a clear north bay.
const HOME_SPURS := {"P04":Vector2i.LEFT,"P07":Vector2i.UP,"P08":Vector2i.UP,"P12":Vector2i.UP}
const KEYS := ["box","hay","vault"]
const TERRAIN_WATER := {"P04":[[12,5],[1,3]],"P06":[[6,6],[7,6]],"P10":[[1,1]]}

static func row(sample:String)->Dictionary:
	return B1.ROWS.get(sample,{}).duplicate(true)

static func progress_for(sample:String)->String:
	return str(B1.ROWS.get(sample,{}).get("src",""))

static func _tile(k:int)->Vector2i:
	return Vector2i(k%15,floori(float(k)/15.0))

static func _id(p:Array)->int:
	return int(p[1])*15+int(p[0])

static func _props(spec:Dictionary,field:String,clustered:bool=false)->Array:
	var out:Array=[]
	for t:Array in spec[field]:
		var art:Array=B2.ART[spec.z][t[0]] if clustered else B1.ART[spec.z][t[0]]
		var alias:String=str(art[7]) if clustered else str(t[0])
		var extent:=Vector2(float(art[3]),float(art[4]))
		var rect:=Rect2(Vector2(t[2],t[3])-extent*.5,extent)
		var k:int=int(t[1])
		out.append({"id":"%s/%s/%02d" % [spec.sample,field,out.size()],"alias":alias,"asset":str(art[0]),
			"origin":_tile(k),"size":Vector2i(int(art[5]),int(art[6])),"pivot":Vector2(.5,.85),
			"source_rect":Rect2(0,0,float(art[1]),float(art[2])),"rect":rect})
		if clustered:
			var o:Dictionary=out[-1]
			o.id=str(o.id)+"/b2"
			o.group=int(t[4]);o.why=str(t[5]);o.holiday=alias in ["s74_g250_star_fir","s74_g250_snowy_pine"]
	return out

static func _flat(items:Array)->Array:
	var out:Array=[]
	for r:Array in items:
		var alias:String=str(r[0])
		out.append({"alias":alias,"asset":B2.DECOR[alias],"rect":Rect2(float(r[1]),float(r[2]),float(r[3]),float(r[4])),"alpha":1.0,"flip":false,"host_cell":int(r[5])})
	return out

static func _bad(sample:String,error:String)->Dictionary:
	return {"sample":sample,"validation_errors":["%s: %s" % [sample,error]]}

static func build(stage:Dictionary,sample:String,holiday:bool=true,scenery:String="B1",modern_p:bool=false)->Dictionary:
	if not B1.ROWS.has(sample):return _bad(sample,"unknown annex row")
	if scenery not in ["B1","B2"]:return _bad(sample,"unknown scenery mode")
	var clustered:=scenery=="B2"
	var spec:Dictionary=B1.ROWS[sample]
	var additions:Dictionary=B2.ROWS[sample] if clustered else {}
	if clustered:
		spec=spec.duplicate()
		for attr:String in ["props","low","solid","free"]:spec[attr]=additions[attr]
	return materialize(stage,sample,holiday,scenery,spec,additions,{},modern_p)

## Shared placement builder. Q supplies its own signed frozen row, not a P identity.
static func materialize(stage:Dictionary,sample:String,holiday:bool,scenery:String,spec:Dictionary,additions:Dictionary,generated:Dictionary={},modern_p:bool=false)->Dictionary:
	var clustered:=scenery=="B2"
	if stage.get("id","")!=spec.src or not stage.get("recipe",{}).has("variants"):
		return _bad(sample,"wrong or incomplete campaign stage")
	var trial:Dictionary=stage.duplicate(true)
	var recipe:Dictionary=trial.recipe
	recipe.id=str(recipe.id)+("-M32-" if generated.is_empty() else "-M45-")+sample+"-v1"
	if clustered:recipe.id+="-B2-"+str(additions.rev)
	recipe.name=str(spec.name)
	var has_spur:=clustered and HOME_SPURS.has(sample)
	var paths:Array=spec.P.duplicate(true)
	if has_spur:
		recipe.id+="-home-bay1"
		for path:Array in paths:
			var end:=M3.vec(path.back());var reserve:=M3.vec(spec.rs[0])
			if reserve-end!=Vector2i(HOME_SPURS[sample]) or spec.rs[0] in Routes.expand(path):
				return _bad(sample,"warehouse spur is not a fresh adjacent reserve")
			path.append(spec.rs[0].duplicate())
	recipe.variants=[{"id":"A","paths":paths}]
	recipe.facility_cells=spec.fac.duplicate(true)
	recipe.wetland_cells=generated.get("wetland_cells",TERRAIN_WATER.get(sample,[])).duplicate(true) if "wetland" in trial.get("enabled_terrain",[]) else []
	trial.route_pool=[recipe.id]
	trial.region_id="region-%02d" % int(spec.z)
	trial.name=str(spec.name)
	var blocked:Dictionary={}
	var reserves:Array=[];var lane_meta:Array=[]
	for p:Array in spec.rs:
		reserves.append(M3.vec(p))
	for i in spec.P.size():
		var path:Array=paths[i]
		var cells:Array=Routes.expand(path)
		if cells.size()-1!=int(spec.len[i])+int(has_spur):return _bad(sample,"invalid lane "+str(i))
		for cell:Array in cells:blocked[_id(cell)]="road"
		var first:=M3.vec(cells[0]);var last:=M3.vec(cells[-1])
		var side:=M3.side(first)
		var depot:int=i if sample=="P10" or generated.get("dual",false) else 0
		if Vector2(last).distance_to(Vector2(reserves[depot]))>1.001:return _bad(sample,"detached depot")
		lane_meta.append({"lane_id":i,"start_cell":first,"end_cell":last,"first_dir":M3.vec(cells[1])-first,
			"last_dir":last-M3.vec(cells[-2]),"entrance":side,"exit":M3.side(last),"interior":side=="interior",
			"label":str(M3.DirectionText[side])+str(i+1),"length":cells.size()-1,
			"facility_cell":M3.vec(spec.fac[i]),"goal_index":depot,"depot_cell":reserves[depot]})
	for p:Vector2i in reserves:
		var k:int=M3.grid_id(p)
		# A spur ends inside the already unavailable goal tile, never on a free pad.
		if blocked.has(k) and not ((has_spur or generated.get("goal_on_road",false)) and blocked[k]=="road" and lane_meta.any(func(l):return l.depot_cell==p and l.end_cell==p)):return _bad(sample,"warehouse on lane/another warehouse")
		blocked[k]="goal"
	# Non-road mechanics occupy true ground cells in the frozen overlay.
	for k_:Variant in generated.get("reserved_cells",[]):
		if not k_ is int or int(k_)<0 or int(k_)>=120:return _bad(sample,"invalid special reserve")
		if not blocked.has(k_):blocked[k_]="prop"
	var props:Array=generated.props if generated.has("props") else _props(spec,"props",clustered)
	if not clustered and holiday and sample in ["P04","P07"]:props=Holiday.holiday_props(sample,props)
	var solid:Dictionary={}
	for obj:Dictionary in props:
		for dy in int(obj.size.y):
			for dx in int(obj.size.x):
				var xy:Vector2i=obj.origin+Vector2i(dx,dy)
				var id:int=M3.grid_id(xy)
				if not M3.inside(xy) or blocked.has(id):return _bad(sample,"solid overlap or out of bounds: "+str(obj.id))
				blocked[id]="prop";solid[id]=true
	if solid.size()!=spec.solid.size():return _bad(sample,"solid occupancy does not match scenery recipe")
	for id:int in spec.solid:
		if not solid.has(id):return _bad(sample,"solid footprint mismatch: "+str(id))
	var pads:Array=[];var cell_to_pad:Dictionary={};var pad_to_cell:Array=[]
	for id in 120:
		if blocked.has(id):continue
		cell_to_pad[id]=pads.size();pad_to_cell.append(id)
		var p:=_tile(id);pads.append([p.x,p.y])
	recipe.pad_cells=pads
	if not cell_to_pad.has(spec.high):return _bad(sample,"highground candidate blocked")
	# The native highground terrain flag, not a candidate or an asset, grants the bonus.
	recipe.highground_pad=int(cell_to_pad[spec.high]) if "highground" in trial.get("enabled_terrain",[]) else -1
	var boxes:Dictionary={};var reserved:Dictionary={};var seals:Array=spec.seals.duplicate()
	trial.grain_pad_ids=[]
	var treasure_keys:Array=[] if generated.get("no_tutorial_treasure",false) else KEYS
	for i in treasure_keys.size():
		var k:int=spec.boxes[i]
		if not cell_to_pad.has(k) or reserved.has(k):return _bad(sample,"bad treasure "+str(KEYS[i]))
		reserved[k]=true;boxes[KEYS[i]]=k
	for id:int in seals:
		if not cell_to_pad.has(id) or reserved.has(id):return _bad(sample,"bad seal "+str(id))
		reserved[id]=true;trial.grain_pad_ids.append(cell_to_pad[id])
	var initial_free:int=pads.size()-reserved.size()
	if initial_free!=spec.free:return _bad(sample,"free/recoverable count mismatch")
	var foots:Dictionary={}
	if generated.has("box_footprints"):
		foots=generated.box_footprints.duplicate(true)
		if foots.size()!=treasure_keys.size():return _bad(sample,"incomplete treasure footprints")
	elif clustered and generated.is_empty() and modern_p:
		# These few B2 maps have four contiguous open, visible feet next to the existing chest.
		# No changes to the historical B1 grid, permanent scenery, roads, seals or base IDs.
		var sites:Dictionary={"P02":["hay",30],"P08":["box",70],"P11":["vault",53],"P12":["box",96]}
		for key in KEYS:foots[key]=[boxes[key]]
		if sites.has(sample):
			var sel:Array=sites[sample];var a:int=sel[1]
			foots[sel[0]]=[a,a+1,a+15,a+16]
	if not foots.is_empty():
		var taken:Dictionary={}
		for key in KEYS:
			if not foots.has(key) or not foots[key] is Array or foots[key].is_empty():return _bad(sample,"missing footprint")
			var f:Array=foots[key];var a:int=f[0]
			if boxes[key] not in f or (f!=[boxes[key]] and (a<0 or a>=105 or a%15==14 or f!=[a,a+1,a+15,a+16])):return _bad(sample,"non-square footprint")
			for id_:int in f:
				if not cell_to_pad.has(id_) or taken.has(id_) or id_ in seals or (f.size()>1 and id_==int(spec.high)):return _bad(sample,"overlapping footprint")
				taken[id_]=key
		initial_free=pads.size()-taken.size()-seals.size()
	return {"box_footprints":foots,"trial_cache_rewards":clustered and (modern_p or generated.has("box_footprints")),"level":trial,"sample":sample,"sample_id":sample,"name":spec.name,"progress_id":spec.src,
		"zone":spec.z,"region":trial.region_id,"scene_seed":spec.seed,"revision":recipe.id,"layout_revision":recipe.id,"mode":"new-road",
		"reward_namespace":"M32/"+sample+"/v1","goal_id":sample+":warehouse","goal_cells":reserves,
		"home_spur":has_spur or generated.get("home_spur",false),"home_junction":M3.vec(generated.get("junction",spec.P[0][-1])),"goal_cell":lane_meta[0].end_cell,"lane_meta":lane_meta,"initial_free":initial_free,"permanent":blocked,
		"scenery":scenery,"scenery_groups":int(additions.get("groups",0)),"scenery_accents":(generated.accents if generated.has("accents") else _flat(additions.get("accents",[]))),
		"scenery_edges":(generated.edges if generated.has("edges") else _flat(additions.get("edges",[]))),"props":props,"decors":(generated.low if generated.has("low") else _props(spec,"low",clustered)),"boxes":boxes,"seals":seals,"pad_to_cell":pad_to_cell,
		"cell_to_pad":cell_to_pad,"paths":recipe.variants[0].paths,"facility_cells":recipe.facility_cells,
		"highground_cell":spec.high,"top":spec.top.duplicate(),"hard":spec.hard.duplicate(),"validation_errors":[]}

static func validate_geometry(route:Dictionary,layout:Dictionary)->String:
	return M3.validate_geometry(route,layout)
