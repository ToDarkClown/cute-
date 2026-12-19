extends RefCounted
## Four logical sluice traces can occupy a single physical strip. Work with
## directed edges, not nearest points: a crossing, adjacent parallel traces
## or two traces meeting at just one vertex are not a shared road.
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
static var _cells: Array=[]
static var _spans: Dictionary={}

# Each span is [first distance on A, last distance on A, first distance on B].
# Routes.resolve emits cells one grid step apart. Group consecutive matching
# edges so a bend remains continuous but two disjoint common stretches don't.
static func _common(cells: Array, a: int, b: int) -> Array:
	if not is_same(_cells,cells):
		_cells=cells
		_spans.clear()
	var key:=Vector2i(a,b)
	if _spans.has(key):return _spans[key]
	var result: Array=[]
	var ca: Array=cells[a]
	var cb: Array=cells[b]
	var origin: Array=Routes.point([0,0])
	var next_cell: Array=Routes.point([1,0])
	var step_px:=float(next_cell[0]-origin[0])
	for i in range(ca.size()-1):
		var j:=cb.find(ca[i])
		if j<0 or j+1>=cb.size() or ca[i+1]!=cb[j+1]:continue
		var start:=i*step_px
		var other:=j*step_px
		if not result.is_empty():
			var last: Array=result.back()
			if last[1]==start and other==last[2]+last[1]-last[0]:
				last[1]=start+step_px
				continue
		result.append([start,start+step_px,other])
	_spans[key]=result
	return result

## Signed distance in world pixels from A to B along their physical common
## strip. Both points must belong to the same continuous span. Never uses
## the current gate: an enemy that already committed keeps its real trace.
static func delta(battle: Dictionary, a: int, da: float, b: int, db: float) -> float:
	return _delta(battle,a,da,b,db,true)

## A travelling cart is different from a stationary aura. An enemy is hit
## when its actual position is on the cart's chosen trace, even if the
## cart only reaches the common segment partway through its run.
static func swept_delta(battle: Dictionary, a: int, da: float, b: int, db: float) -> float:
	return _delta(battle,a,da,b,db,false)

static func _delta(battle: Dictionary, a: int, da: float, b: int, db: float, anchor_shared: bool) -> float:
	if a==b:return db-da
	if battle.get("sluice_auto",0)!=2:return INF
	var cells: Array=battle.route.cells
	if a<0 or b<0 or a>=cells.size() or b>=cells.size():return INF
	for span in _common(cells,a,b):
		var d: float=span[0]+db-span[2]
		if d>=span[0] and d<=span[1] and (not anchor_shared or (da>=span[0] and da<=span[1])):
			return d-da
	return INF
