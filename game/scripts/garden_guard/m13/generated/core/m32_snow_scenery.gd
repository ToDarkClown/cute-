extends "res://scripts/garden_guard/s7_g250_snowbank.gd"
## Generated M13 runtime projection; source of truth: tests/m32_snow_scenery.gd
## Trial-only planting plan. Preserve every occupied tile (including hero landmarks).
## No scene nodes in this method; collision, preview and the painting consume the same rows.
static func holiday_props(sample:String, base:Array)->Array:
	if sample not in ["P04","P07"]:return base
	var out:Array=[]
	for obj:Dictionary in base:
		var start:Vector2i=obj.origin
		var index:=start.x+15*start.y
		var cluster:=(sample=="P04" and index in [23,73]) or (sample=="P07" and index in [26,58])
		if not cluster:
			out.append(obj);continue
		var group:Array=[]
		if sample=="P07" and index==26:
			group=[[FIR,Vector2i.ZERO,Vector2i(2,2),88,Vector2(-6,2)],[PINE,Vector2i(2,0),Vector2i(2,2),64,Vector2(3,-8)]]
		else:
			var bottom:=index==73 or index==58
			var wide:=Vector2i(0,1 if bottom else 0)
			var row:=0 if bottom else 2
			group=[[FIR,wide,Vector2i(2,2),88,Vector2(5 if bottom else -6,3)],
				[FIR,Vector2i(1 if bottom else 0,row),Vector2i.ONE,55,Vector2(0,0)],
				[PINE,Vector2i(0 if bottom else 1,row),Vector2i.ONE,48,Vector2(-2,2)]]
		for spec:Array in group:
			var alias:String=spec[0];var sz:Vector2i=spec[2]
			var source:=Vector2(208,268) if alias==FIR else Vector2(216,228)
			var extent:=Vector2(float(spec[3])*source.x/source.y,float(spec[3]))
			var o:Vector2i=start+Vector2i(spec[1]);var body:=Rect2(Vector2(32,60)+Vector2(o)*56,Vector2(sz)*56)
			var r:=Rect2(body.get_center()-extent*.5+Vector2(spec[4]),extent)
			out.append({"id":sample+":holiday:"+str(o.x+o.y*15),"alias":alias,"asset":"res://assets/garden_guard_s7_4/snow/props/"+alias+".png",
				"origin":o,"size":sz,"rect":r,"pivot":Vector2(.5,.974),"source_rect":Rect2(Vector2.ZERO,source),"holiday":true})
	return out

## Bind the original hopping, material-alpha shelter, near/far route picker,
## staggered launches and prop bounce to the actual layout, without planting again.
var safe_roads:PackedVector2Array
var safe_goals:PackedVector2Array
var forbidden:Array[Rect2]=[]
func mount(view, layout:Dictionary, occupied:PackedVector2Array, goals:Array[Vector2])->void:
	_view=view
	level_id=layout.sample
	_board={"lanes":layout.lane_meta.size()}
	name="M32HolidayShelters"
	view.scenery_under_layer.add_child(self)
	if not view.decor_nodes.is_empty():
		view.scenery_under_layer.move_child(self,view.decor_nodes[0].get_index())
	safe_roads=PackedVector2Array(view.road_samples)
	safe_goals=PackedVector2Array(goals)
	for p in occupied:forbidden.append(Rect2(p-Vector2(18,18),Vector2(36,36)))
	for node in view.decor_nodes:
		if node is Sprite2D:_add_perch(node)
	_link_paths()
	var starts:=_valid_starts()
	var tex:Texture2D=view.app.art.texture("s74_g250_red_squirrel")
	if starts.is_empty() or tex==null:
		last_status="no safe connected shelters";return
	_cooldown.resize(anchors.size());arrivals.resize(anchors.size())
	var used:Array[int]=[]
	for i in mini(5,maxi(3,starts.size()/2)):
		var idx:=_start_spot(starts,used,i);used.append(idx)
		var animal:=Squirrel.new()
		add_child(animal);animal.setup(tex,i,80261+int(level_id.substr(1))*123+i*97,idx);animals.append(animal)
	last_status="ok";_pixels.clear()
func _clear_of_play(rect:Rect2)->bool:
	if not BOUNDS.encloses(rect):return false
	for bad in forbidden:
		if bad.intersects(rect):return false
	for p in safe_goals:
		if p.distance_squared_to(p.clamp(rect.position,rect.end))<40.0*40.0:return false
	for p in safe_roads:
		if p.distance_squared_to(p.clamp(rect.position,rect.end))<22.0*22.0:return false
	return true
