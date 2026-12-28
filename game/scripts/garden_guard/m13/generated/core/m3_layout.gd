extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3_layout.gd
## First-batch M3 geometry. Produces only private, in-memory stage copies.
## Counting/clicking/previewing all use the same immutable row-major pad mapping.
const Old = preload("res://scripts/garden_guard/m13/generated/core/m1_g134_layout.gd")
const Routes = preload("res://scripts/garden_guard/s5_routes.gd")
const Book = preload("res://scripts/garden_guard/m13/generated/core/m3_map_blueprints.gd")
const Samples = ["S0","S1","S2","S3","S3i"]
const Technical = ["TN","TS","TW"]
const CacheKeys = ["box","hay","vault"]
const DirectionText = {"north":"\u5317","south":"\u5357","west":"\u897f","east":"\u4e1c","interior":"\u5185\u95e8"}

static func vec(p:Array)->Vector2i:
	return Vector2i(int(p[0]),int(p[1]))

static func grid_id(p:Vector2i)->int:
	return p.y*15+p.x

static func inside(p:Vector2i)->bool:
	return Rect2i(0,0,15,8).has_point(p)

static func side(p:Vector2i)->String:
	if p.x==0:return "west"
	if p.x==14:return "east"
	if p.y==0:return "north"
	if p.y==7:return "south"
	return "interior"

static func progress_for(sample:String)->String:
	return "G105" if sample=="S1" else "G134"

static func build(stage:Dictionary,sample:String)->Dictionary:
	if sample not in Samples and sample not in Technical:
		return {"validation_errors":["Unknown M3 sample: "+sample]}
	if stage.get("id","")!=progress_for(sample) or not stage.get("recipe",{}).has("variants"):
		return {"validation_errors":["Wrong or incomplete source stage for "+sample]}
	var lay:Dictionary
	var spec:Dictionary
	if sample=="S0":
		lay=Old.build(stage,"new-road")
		spec={"name":"\u5761\u5730\u79e4\u76d8","reserve":[14,2],"edges":["west","west"],"exit":"east","lengths":[20,17],"counts":[35,22,58]}
	else:
		spec=Book.get_spec(sample)
		lay=_from_spec(stage,sample,spec)
		if not lay.get("validation_errors",[]).is_empty():return lay
	lay["sample"]=sample
	lay["sample_id"]=sample
	lay["name"]=spec.name
	lay["progress_id"]=progress_for(sample)
	lay["layout_revision"]=lay.revision
	lay["goal_id"]=sample+":warehouse"
	lay["goal_cell"]=vec(lay.paths[0][-1])
	lay["goal_cells"]=[vec(spec.reserve)]
	lay["lane_meta"]=[]
	lay["initial_free"]=lay.pad_to_cell.size()-lay.seals.size()-lay.boxes.size()
	lay["reward_namespace"]="M3/"+sample
	for i in lay.paths.size():
		var cells:Array=Routes.expand(lay.paths[i])
		if cells.size()<2:return {"validation_errors":["Empty path: "+str(i)]}
		var start:=vec(cells[0]);var finish:=vec(cells[-1]);var entry:=side(start)
		lay.lane_meta.append({"lane_id":i,"start_cell":start,"end_cell":finish,
			"first_dir":vec(cells[1])-start,"last_dir":finish-vec(cells[-2]),
			"entrance":entry,"exit":side(finish),"interior":entry=="interior",
			"label":DirectionText[entry]+str(i+1),"length":cells.size()-1,
			"facility_cell":vec(lay.facility_cells[i])})
	lay["validation_errors"]=validate_layout(lay,spec)
	return lay

static func _from_spec(stage:Dictionary,sample:String,spec:Dictionary)->Dictionary:
	var trial:Dictionary=stage.duplicate(true)
	var recipe:Dictionary=trial.recipe
	recipe.id=str(recipe.id)+"-M3-"+sample+"-v1"
	recipe.name=spec.name
	recipe.variants=[{"id":"A","paths":spec.paths.duplicate(true)}]
	recipe.facility_cells=spec.fac.duplicate(true)
	recipe.wetland_cells=[]
	trial.route_pool=[recipe.id]
	var blocked:Dictionary={};var errors:Array=[]
	for path:Array in spec.paths:
		var cells:Array=Routes.expand(path)
		for pos:Array in cells:blocked[grid_id(vec(pos))]="road"
	var depot:=vec(spec.reserve)
	if not inside(depot) or blocked.has(grid_id(depot)):errors.append("warehouse overlaps/outside")
	blocked[grid_id(depot)]="goal"
	var props:Array=[];var decors:Array=[]
	var art_specs:Array=Old.SPECS+Old.C_PROPS
	for p:Array in spec.props:
		var art:Array=art_specs[int(p[0])];var o:=Vector2i(p[1],p[2]);var sz:Vector2i=art[2]
		props.append({"id":"%s:prop%d"%[sample,props.size()],"alias":art[0],"asset":art[1],
			"origin":o,"size":sz,"pivot":art[3],"source_rect":art[4]})
		for dy in sz.y:
			for dx in sz.x:
				var pos:=o+Vector2i(dx,dy)
				if not inside(pos) or blocked.has(grid_id(pos)):errors.append("solid overlap/outside: "+str(pos))
				blocked[grid_id(pos)]="prop"
	for p:Array in spec.decor:
		var art:Array=Old.C_DECOR[int(p[0])];var src:Rect2=art[2]
		decors.append({"alias":art[0],"asset":art[1],"source_rect":src,
			"rect":Rect2(p[1],p[2],p[3],p[3]*src.size.y/src.size.x)})
	var boxes:Dictionary={};var seals:Array=[];var pads:Array=[]
	var cell_to_pad:Dictionary={};var pad_to_cell:Array=[]
	for key_idx in spec.boxes.size():boxes[CacheKeys[key_idx]]=grid_id(vec(spec.boxes[key_idx]))
	for p:Array in spec.seals:seals.append(grid_id(vec(p)))
	for id in 120:
		if blocked.has(id):continue
		cell_to_pad[id]=pads.size()
		pad_to_cell.append(id)
		pads.append([id%15,floori(float(id)/15.0)])
	var high:=grid_id(vec(spec.high))
	if not cell_to_pad.has(high):errors.append("high ground is not deployable")
	if not errors.is_empty():return {"validation_errors":errors}
	recipe.pad_cells=pads
	recipe.highground_pad=cell_to_pad[high]
	trial.grain_pad_ids=[]
	for id:int in seals:
		if not cell_to_pad.has(id):return {"validation_errors":["Invalid sealed cell: "+str(id)]}
		trial.grain_pad_ids.append(cell_to_pad[id])
	return {"level":trial,"revision":recipe.id,"mode":"new-road","permanent":blocked,
		"props":props,"decors":decors,"boxes":boxes,"seals":seals,"pad_to_cell":pad_to_cell,
		"cell_to_pad":cell_to_pad,"paths":recipe.variants[0].paths,
		"facility_cells":recipe.facility_cells,"highground_cell":high}

## Independent diagnostic pass over the materialised layout, including initially
## unavailable land. A shared join between lanes is legal; self-crossing is not.
static func validate_layout(lay:Dictionary,spec:Dictionary)->Array:
	var errors:Array=[];var occupied:Dictionary={};var initial:Dictionary={}
	var ids:Dictionary={};var roads:Dictionary={};var lengths:Array=[]
	if lay.paths.is_empty() or lay.paths.size()>4 or lay.paths.size()!=lay.facility_cells.size():
		return ["lane/facility count invalid"]
	if lay.paths.size()!=lay.lane_meta.size() or lay.paths.size()!=spec.edges.size():return ["lane metadata count invalid"]
	for i in lay.paths.size():
		var path:Array=lay.paths[i]
		if path.size()<2:return ["lane %d too short"%i]
		for j in path.size():
			var p:Array=path[j]
			if p.size()!=2 or not inside(vec(p)):return ["lane %d outside grid"%i]
			if j>0 and p==path[j-1]:errors.append("lane %d has a zero segment"%i)
		var cells:Array=Routes.expand(path)
		if cells.size()<2:return ["lane %d not orthogonal"%i]
		var seen:Dictionary={};var contact:=false
		var start:=vec(cells[0]);var end:=vec(cells[-1]);var lane:Dictionary=lay.lane_meta[i]
		for p:Array in cells:
			var k:=grid_id(vec(p))
			if seen.has(k):errors.append("lane %d self-crosses at %s"%[i,str(p)])
			seen[k]=true;roads[k]=true;occupied[k]="road"
			for n:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var cn:=vec(p)+n;var ck:=grid_id(cn)
				if inside(cn) and lay.cell_to_pad.has(ck) and ck not in lay.seals and ck not in lay.boxes.values():contact=true
		if not contact:errors.append("lane %d: no initial free melee contact"%i)
		if end!=lay.goal_cell or side(start)!=spec.edges[i] or side(end)!=spec.exit:errors.append("lane %d endpoint / side mismatch"%i)
		if lane.lane_id!=i or lane.start_cell!=start or lane.end_cell!=end or lane.first_dir!=vec(cells[1])-start or lane.last_dir!=end-vec(cells[-2]):
			errors.append("lane %d: metadata direction or identity mismatch"%i)
		var f:Array=lay.facility_cells[i]
		if f not in cells or f==cells.front() or f==cells.back():errors.append("lane %d: bad facility"%i)
		for j in i:
			var delta:=vec(f)-vec(lay.facility_cells[j])
			if absi(delta.x)+absi(delta.y)<3:errors.append("facility sites too close")
		lengths.append(cells.size()-1)
	if spec.has("lengths") and lengths!=spec.lengths:errors.append("wrong lengths: "+str(lengths))
	var solid_count:=0
	for obj:Dictionary in lay.props:
		if ids.has(obj.id):errors.append("duplicate prop id: "+str(obj.id))
		ids[obj.id]=true
		for dy in int(obj.size.y):
			for dx in int(obj.size.x):
				var pos:Vector2i=obj.origin+Vector2i(dx,dy);var k:=grid_id(pos)
				if not inside(pos) or occupied.has(k):errors.append("solid conflict: "+str(pos))
				occupied[k]="prop";solid_count+=1
	for pos:Vector2i in lay.goal_cells:
		var k:=grid_id(pos)
		if not inside(pos) or occupied.has(k) or pos.distance_to(lay.goal_cell)>1.01:errors.append("warehouse footprint / foot mismatch")
		occupied[k]="goal"
	for k in lay.boxes:
		var id:int=lay.boxes[k]
		if initial.has(id) or not lay.cell_to_pad.has(id):errors.append("duplicate / blocked treasure: "+str(k))
		initial[id]=true
	for id:int in lay.seals:
		if initial.has(id) or not lay.cell_to_pad.has(id):errors.append("duplicate / blocked seal: "+str(id))
		initial[id]=true
	for id:int in lay.boxes.values():
		var reachable:=false
		for candidate:int in lay.pad_to_cell:
			if not initial.has(candidate) and Old.center(id).distance_to(Old.center(candidate))<=72.:reachable=true;break
		if not reachable:errors.append("dead box: "+str(id))
	var n_free:=0
	for id in 120:
		if occupied.get(id,"")!=lay.permanent.get(id,""):errors.append("occupancy mismatch cell "+str(id))
		if occupied.has(id)==lay.cell_to_pad.has(id):errors.append("inverse pad classification cell "+str(id))
		if not occupied.has(id):
			var index:int=lay.cell_to_pad.get(id,-1)
			if index<0 or index>=lay.pad_to_cell.size() or lay.pad_to_cell[index]!=id:errors.append("unstable pad "+str(id))
			if not initial.has(id):n_free+=1
	if spec.has("counts") and [roads.size(),solid_count,n_free]!=spec.counts:errors.append("wrong road/solid/free counts "+str([roads.size(),solid_count,n_free]))
	if occupied.size()+lay.pad_to_cell.size()!=120 or n_free!=lay.initial_free:errors.append("free/total cell counts disagree")
	return errors

## Called in the isolated opt-in stage validation hook, never for a shipped map.
## Check the *resolved battle geometry* as well as the immutable authored layout;
## a valid preview is not sufficient if the battle took the wrong route variant.
static func validate_geometry(route:Dictionary,lay:Dictionary)->String:
	if lay.is_empty() or not lay.get("validation_errors",[]).is_empty():return "M3 layout rejected: "+str(lay.get("validation_errors",[]))
	if route.get("recipe_id","")!=lay.revision or route.get("paths",[])!=lay.paths:return "M3 resolved route does not match this sample"
	if route.get("lanes",[]).size()!=lay.paths.size() or route.get("cells",[]).size()!=lay.paths.size():return "M3 resolved lane count mismatch"
	for i in lay.paths.size():
		var path:Array=lay.paths[i]
		if route.cells[i]!=Routes.expand(path) or route.lanes[i]!=path.map(Routes.point):return "M3 route points / pixel anchors do not match: lane "+str(i)
	var pads:Array=route.get("pads",[])
	if pads.size()!=lay.pad_to_cell.size():return "M3 pad count mismatch"
	for i in pads.size():
		if vec(pads[i])!=Vector2i(Old.center(lay.pad_to_cell[i])):return "M3 unstable resolved pad "+str(i)
	return ""
