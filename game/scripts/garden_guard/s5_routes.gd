extends RefCounted
## Explicit 32-bit streams, resolved geometry and validation, independent of rendering.
static func stream(seed_value: int, level_id: String, kind: String) -> int:
	var h=2166136261
	for byte in ("S5|%d|%s|%s" % [seed_value & 0xffffffff,level_id,kind]).to_utf8_buffer():h=((h ^ byte)*16777619)&0xffffffff
	return h if h!=0 else 0x6d2b79f5
static func next(rng: Array) -> int:
	var x=int(rng[0]);x=(x ^ ((x<<13)&0xffffffff))&0xffffffff;x=(x ^ (x>>17))&0xffffffff;x=(x ^ ((x<<5)&0xffffffff))&0xffffffff;rng[0]=x;return x
static func uniform(rng: Array, count: int) -> int:
	assert(count>0)
	var limit=4294967296-(4294967296%count);var x=next(rng)
	while x>=limit:x=next(rng)
	return x%count
static func point(cell: Array) -> Array:return [60+56*int(cell[0]),88+56*int(cell[1])]
static func expand(path: Array) -> Array:
	var cells=[]
	for i in range(path.size()-1):
		var a=path[i];var b=path[i+1];var dx=signi(b[0]-a[0]);var dy=signi(b[1]-a[1])
		if dx!=0 and dy!=0:return []
		var n=absi(b[0]-a[0])+absi(b[1]-a[1])
		for j in range(n):cells.append([a[0]+dx*j,a[1]+dy*j])
	cells.append(path[-1].duplicate());return cells
static func resolve(recipe: Dictionary, variant: String, dual: bool = false) -> Dictionary:
	var paths=[];var masks={}
	for v in recipe.variants:
		if v.id!=variant:continue
		for lane in range(v.paths.size()):
			var path=v.paths[lane].duplicate(true)
			if dual and not recipe.get("campaign",false):path.pop_back();path.append([13,4]);path.append([13,2 if lane==0 else 5]);path.append([14,2 if lane==0 else 5])
			var clean=[]
			for p in path:
				if clean.is_empty() or clean[-1]!=p:clean.append(p)
			paths.append(clean)
	var all_cells=[]
	for path in paths:
		var cells=expand(path);all_cells.append(cells)
		for i in range(cells.size()):
			var c=cells[i];var key="%d,%d" % [c[0],c[1]];var mask=int(masks.get(key,0))
			for j in [i-1,i+1]:
				if j<0 or j>=cells.size():continue
				var d=Vector2(cells[j][0]-c[0],cells[j][1]-c[1]);mask|=1 if d==Vector2.UP else 2 if d==Vector2.RIGHT else 4 if d==Vector2.DOWN else 8
			masks[key]=mask
	return {"version":2 if recipe.get("campaign",false) else 1,"recipe_id":recipe.id,"variant":variant,"dual":dual,"paths":paths,"lanes":paths.map(func(p):return p.map(point)),"cells":all_cells,"pads":recipe.pad_cells.map(point),"masks":masks,"highground_pad":recipe.highground_pad,"wetland_cells":recipe.wetland_cells.duplicate(true),"fertile_plot":recipe.fertile_plot}
static func validate(route: Dictionary) -> String:
	if route.get("paths",[]).size()<(1 if route.get("version",1)==2 and not route.get("dual",false) else 2) or route.paths.size()>(4 if route.get("version",1)==2 else 2):return "路线数量无效"
	var roads=[]
	for path in route.paths:
		var cells=expand(path)
		if cells.size()<2:return "断路"
		var seen=[]
		for c in cells:
			if c[0]<0 or c[0]>14 or c[1]<0 or c[1]>7 or c in seen:return "越界或自交"
			seen.append(c)
			if not c in roads:roads.append(c)
		if cells[0][0]!=0 or cells[-1][0]!=14:return "入口或出口错误"
		var melee=false
		for pad in route.pads:
			for c in cells:
				if Vector2(pad[0],pad[1]).distance_to(Vector2(point(c)[0],point(c)[1]))<=72:melee=true
		if not melee:return "没有近战接触位"
	for pad in route.pads:
		if [int((pad[0]-60)/56),int((pad[1]-88)/56)] in roads:return "守位压路"
	return ""
static func select(plan: Dictionary, level_id: String, seed_value: int, history: Array, cleared: bool) -> String:
	var level={}
	for l in plan.levels:
		if l.id==level_id:level=l;break
	var pool=level.route_pool.duplicate()
	if not cleared:return pool[0]
	var recent=history.filter(func(id):return id in pool)
	var exclude=mini(2,pool.size()-1);var available=pool.filter(func(id):return not id in recent.slice(maxi(0,recent.size()-exclude)))
	if available.is_empty():available=[pool[0]]
	return available[uniform([stream(seed_value,level_id,"route")],available.size())]
