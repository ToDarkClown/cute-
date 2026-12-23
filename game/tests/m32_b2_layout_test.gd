extends RefCounted
## Native map/texture audit invoked by m32_geometry_test --scenery=B2, separate from battles or art approval.
const Maps=preload("res://tests/m32_layout.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")

static func inspect(src:Dictionary,s:String,verify:Callable)->Dictionary:
	var b1:=Maps.build(src,s)
	var map:=Maps.build(src,s,true,"B2")
	var replay:=Maps.build(src,s,true,"B2")
	verify.call(map.get("validation_errors",["bad"]).is_empty(),s+" B2 built")
	if not map.has("level"):return {}
	var r:=Routes.resolve(map.level.recipe,"A",s=="P10")
	verify.call(Maps.validate_geometry(r,map)=="",s+" real route/foot contract")
	verify.call(b1.revision!=map.revision and b1.scenery=="B1" and map.scenery=="B2",s+" version identity")
	verify.call(map==replay,s+" repeat builds deterministic")
	for k in ["scene_seed","goal_cells","facility_cells","top","highground_cell","boxes","seals","hard"]:
		verify.call(b1[k]==map[k],s+" preserved "+k)
	var spur:bool=s in ["P04","P07","P08","P12"]
	verify.call(spur==map.home_spur and not b1.home_spur,s+" B1 unchanged; only designated B2 bays")
	for i in map.paths.size():
		var original:Array=b1.paths[i]
		var ext:Array=map.paths[i]
		var meta:Dictionary=map.lane_meta[i]
		if not spur:
			verify.call(ext==original and meta==b1.lane_meta[i],s+" original complete lane "+str(i))
		else:
			verify.call(ext.slice(0,-1)==original and ext.size()==original.size()+1,s+" untouched authored trunk "+str(i))
			verify.call(meta.end_cell==b1.goal_cells[0] and meta.length==b1.lane_meta[i].length+1 and meta.last_dir==Maps.HOME_SPURS[s],s+" one real final tile "+str(i))
			verify.call(meta.start_cell==b1.lane_meta[i].start_cell and meta.facility_cell==b1.lane_meta[i].facility_cell and meta.goal_index==b1.lane_meta[i].goal_index,s+" same entry/facility/goal "+str(i))
	verify.call(map.initial_free==map.pad_to_cell.size()-map.seals.size()-map.boxes.size(),s+" six-way opening total")
	var free:Array=map.pad_to_cell.filter(func(k):return k not in map.seals and k not in map.boxes.values())
	var oldfree:Array=b1.pad_to_cell.filter(func(k):return k not in b1.seals and k not in b1.boxes.values())
	var firtrees:=0;var pines:=0;var footprints:Dictionary={};var groups:Dictionary={}
	for p:Dictionary in map.props+map.decors:
		var tex:=ResourceLoader.load(str(p.asset),"Texture2D") as Texture2D
		verify.call(tex!=null and tex.get_size()==p.source_rect.size,s+" real full texture: "+str(p.alias))
	for p:Dictionary in map.props:
		groups[int(p.group)]=true
		if p.alias=="s74_g250_star_fir":firtrees+=1
		if p.alias=="s74_g250_snowy_pine":pines+=1
		for y in int(p.size.y):
			for x in int(p.size.x):
				var cell:=Maps.M3.grid_id(p.origin+Vector2i(x,y))
				verify.call(not footprints.has(cell) and map.permanent.get(cell,"")=="prop",s+" solid uniquely owned "+str(cell))
				footprints[cell]=true
	for p:Dictionary in map.decors:
		var k:=Maps.M3.grid_id(p.origin)
		verify.call(k in free,s+" ground art does not consume pad "+str(k))
	groups.erase(0)
	verify.call(groups.size()==map.scenery_groups and groups.size()>=2,s+" coherent clusters")
	for flat:Dictionary in map.scenery_edges+map.scenery_accents:
		verify.call(ResourceLoader.exists(flat.asset) and flat.rect.has_area() and (int(flat.host_cell)==-1 or footprints.has(int(flat.host_cell))),s+" nonblocking registered detail "+str(flat.alias))
	for k:int in map.boxes.values():
		verify.call(free.any(func(n):return Maps._tile(n).distance_squared_to(Maps._tile(k))==1),s+" free tile beside treasure "+str(k))
	var nstrong:int=map.top.filter(func(k):return k in free).size()
	verify.call(nstrong>=2,s+" two free strong positions")
	if s=="P09":verify.call(oldfree.all(func(k):return k in free) and free.size()>24,s+" originally available dense deployment still legal")
	if s in ["P04","P07"]:verify.call(firtrees>=4 and pines>=2,s+" holiday trees")
	return {"free_B1":b1.initial_free,"free_B2":free.size(),"groups":groups.size(),"solids":footprints.size(),"star_firs":firtrees,"snow_pines":pines,"accents":map.scenery_accents.size(),"edges":map.scenery_edges.size()}
