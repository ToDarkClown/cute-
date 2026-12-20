extends RefCounted
## Two-inlet sluice shared by the archived G038 pilot and G101 official debut.
const WaterArt = preload("res://scripts/garden_guard/s7_sluice_water_art.gd")
const InsetArt = preload("res://scripts/garden_guard/s7_sluice_inset_art.gd")
const DamArt = preload("res://scripts/garden_guard/s7_sluice_dam_art.gd")
const ROAD_ART = preload("res://scripts/garden_guard/s5_ground_art.gd")
const ROUTES = preload("res://scripts/garden_guard/s5_routes.gd")
const LEVEL := "G038"
const ROLLOUT := "res://data/campaign_s7/auto_sluice_rollout.json"
static var _rollout_data: Dictionary = {}
const LABELS := ["北闸 · 长弯", "南闸 · 短渠"]
const TIPS := ["怪物走北侧长弯，留给长颈哨兵更多射击时间。", "怪物从南渠成群涌来，在短弯边布置蘑菇投手。"]

static func install(m, b: Dictionary, previous: Dictionary, retry: bool, formal: bool) -> void:
	if formal and allowed_auto(m.level()) and m.level().get("sluice_revision",0)==AUTO_REVISION and (not retry or previous.has("sluice_auto")):
		b.sluice_auto=AUTO_REVISION
	if formal and b.level == LEVEL and m.level().get("sluice_revision", 0) == 1 and (not retry or previous.has("sluice_lane")):
		b.sluice_lane = 0

static func valid(b: Dictionary) -> bool:
	return not b.has("sluice_lane") or (b.level == LEVEL and typeof(b.sluice_lane) in [TYPE_INT, TYPE_FLOAT]
			and b.sluice_lane in [0,1] and b.get("balance_level", {}).get("sluice_revision", 0) == 1)

static func choose(m, lane: int) -> bool:
	var b: Dictionary = m.state.battle
	if not b.has("sluice_lane") or b.phase != "prep" or lane not in [0,1]:
		return false
	if int(b.sluice_lane) == lane: return true
	var original: Dictionary = m.state
	m.state = original.duplicate(true)
	m.state.battle.sluice_lane = lane
	return m._commit_campaign_change(original, false)

static func queue(b: Dictionary) -> Array:
	if b.wave >= b.balance_level.waves.size(): return []
	var rows: Array = b.balance_level.waves[b.wave].spawns.duplicate(true)
	var south := int(b.sluice_lane) == 1
	# No extra monsters or stat changes. Each short surge begins at the original group's first time.
	var next_group := 0
	for i in rows.size():
		rows[i].lane = int(b.sluice_lane)
		if south:
			if i % 4 == 0: next_group = int(rows[i].at_tick)
			else: rows[i].at_tick = mini(int(rows[i].at_tick), next_group + (i % 4) * 4)
	return rows

static func refresh(view, b: Dictionary) -> void:
	var enabled := b.has("sluice_lane")
	if not enabled and view.sluice_buttons.is_empty(): return
	if view.sluice_buttons.is_empty():
		for i in 2:
			var btn := Button.new()
			btn.name = "SluiceNorth" if i == 0 else "SluiceSouth"
			btn.position = Vector2(276 + 192 * i, 98)
			btn.size = Vector2(182, 35)
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.tooltip_text = TIPS[i]
			btn.add_theme_font_size_override("font_size", 17 if view.app.model.state.settings.large_text else 15)
			btn.pressed.connect(view.on_sluice_selected.bind(i))
			view.controls.add_child(btn)
			view.sluice_buttons.append(btn)
	var lane := int(b.get("sluice_lane", 0))
	for i in 2:
		var btn: Button = view.sluice_buttons[i]
		btn.visible = enabled and b.phase == "prep"
		btn.text = ("已开  " if lane == i else "打开  ") + LABELS[i]
		btn.theme_type_variation = "JournalAccent" if lane == i else "JournalSecondary"
		btn.set_pressed_no_signal(lane == i)

# Paint over the verge only; keep road surface, bodies, placement and click targets readable.
static func paint_ground(canvas: Node2D, m, origin: Vector2) -> void:
	var lane := int(m.state.battle.sluice_lane)
	var raw: Array = m.state.battle.route.lanes[lane]
	var path := PackedVector2Array()
	for i in range(1,raw.size()):
		path.append(origin+Vector2(raw[i][0],raw[i][1])+Vector2(0,13))
	# Keep the shallow brook soft around bends; it joins the bank just in front of the granary.
	path[-1] = path[-1] - path[-2].direction_to(path[-1])*42.0
	var smooth := PackedVector2Array([path[0]])
	for i in range(1,path.size()-1):
		var p := path[i]
		var a := p+p.direction_to(path[i-1])*12.0
		var z := p+p.direction_to(path[i+1])*12.0
		smooth.append(a)
		for j in range(1,6):
			var t := float(j)/5.0
			smooth.append(a.lerp(p,t).lerp(p.lerp(z,t),t))
	smooth.append(path[-1])
	canvas.draw_polyline(smooth,Color("819a7990"),9.0,true)
	canvas.draw_polyline(smooth,Color("95beb29c"),6.8,true)
	canvas.draw_polyline(smooth,Color("b1dccaab"),4.3,true)
	var walked := 0.0
	var phase := 39.0
	for i in range(1,smooth.size()):
		var a := smooth[i-1]
		var d := a.distance_to(smooth[i])
		var u := a.direction_to(smooth[i])
		while phase<walked+d-7.0:
			var p := a+u*(phase-walked)
			canvas.draw_line(p,p+u*6.0,Color("eef1cef0"),1.25,true)
			phase+=57.0
		walked+=d
		phase=maxf(phase,walked+1.0)

static func paint_gate(canvas: Node2D, b: Dictionary, t: float) -> void:
	# Positions project from the very same fork used by combat, not decorative guessed coordinates.
	var cell: Array = b.route.lanes[0][1]
	var fork := Vector2(cell[0],cell[1])
	var selected := int(b.sluice_lane)
	for i in 2:
		var sign_y := -1.0 if i == 0 else 1.0
		var at := fork + Vector2(0,24*sign_y)
		var open := selected == i
		var dark := Color("775a43")
		canvas.draw_line(at+Vector2(-17,4),at+Vector2(17,4),Color("6c635752"),7,true)
		# Two masonry cheeks support a little timber leaf. The dark strap and pin read at the small window.
		for x in [-15,15]:
			canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(x-3,4),at+Vector2(x-4,-7),at+Vector2(x,-11),at+Vector2(x+4,-8),at+Vector2(x+4,4)]),Color("b4a185"))
			canvas.draw_line(at+Vector2(x-3,-7),at+Vector2(x,-10),Color("f3e5bd"),2,true)
			canvas.draw_line(at+Vector2(x+3,-7),at+Vector2(x+3,3),Color("8d806c"),2,true)
		var hinge := at+Vector2(-13,-4)
		var tip := at+Vector2(-3,-24) if open else at+Vector2(13,-4)
		var u := hinge.direction_to(tip)
		var n := u.orthogonal()
		canvas.draw_line(hinge+n,tip+n,dark,8,true)
		canvas.draw_line(hinge,tip,Color("ba8a56"),6,true)
		canvas.draw_line(hinge-n*2.0,tip-n*2.0,Color("e4c188"),1.5,true)
		for f in [.18,.82]:
			var p := hinge.lerp(tip,f)
			canvas.draw_line(p-n*2.7,p+n*2.7,Color("766c57"),2,true)
		canvas.draw_circle(hinge,2.0,Color("eed491"),true,-1,true)
		if open:
			for row in 3:
				var phase := fposmod(t*.7+row/3.0,1.0)
				var p := at+Vector2(0,sign_y*(9+phase*22))
				var alpha := .40*(1.0-phase)
				canvas.draw_polyline(PackedVector2Array([p+Vector2(-7,-sign_y*2),p+Vector2(0,sign_y*2),p+Vector2(7,-sign_y*2)]),Color(.74,.97,.94,alpha),2,true)

## r5 only: shared levee with automatic routing. The four logical traces are
## two physical entrances x two departures, not four spawn queues.
const AUTO_REVISION := 2
const ROUTE_TITLES := ["北岸长弯", "近仓蓄洪池"]

static func automatic(b: Dictionary) -> bool:
	return b.get("sluice_auto",0)==AUTO_REVISION

static func fork_point(b: Dictionary) -> Vector2:
	var cell: Array = b.balance_level.recipe.sluice_fork
	var p: Array = ROUTES.point(cell)
	return Vector2(p[0],p[1])

static func fork_distance(b: Dictionary, source: int) -> float:
	var path: Array = b.route.lanes[source]
	var gate := fork_point(b)
	var across := 0.0
	for i in range(1,path.size()):
		var start := Vector2(path[i-1][0],path[i-1][1])
		var end := Vector2(path[i][0],path[i][1])
		across += start.distance_to(end)
		if end==gate:return across
	return across

static func schedule(b: Dictionary) -> Dictionary:
	var rows: Array = b.balance_level.sluice_waves
	return rows[mini(int(b.wave),rows.size()-1)]

static func destination(b: Dictionary) -> int:
	var row := schedule(b)
	if b.phase != "prep" and row.has("switch_tick") and int(b.tick) >= int(row.switch_tick):
		return int(row.then)
	return int(row.open)

# Physical inlets 0/1 share a prefix, then choose the open outlet exactly once.
static func branch_lane(source: int, outlet: int) -> int:
	return source % 2 + outlet * 2

static func next_destination(b: Dictionary) -> int:
	var row := schedule(b)
	if row.has("switch_tick") and (b.phase=="prep" or int(b.tick)<int(row.switch_tick)):
		return int(row.then)
	return -1

static func route_description(b: Dictionary) -> String:
	var labels := titles(b)
	var summary: String="北门、南门来客共用一道闸。当前通往「%s」。"%labels[destination(b)]
	var next := next_destination(b)
	if next >= 0:
		summary+="开战 %.1f 秒后改通「%s」，已过闸的来客不折返。"%[int(schedule(b).switch_tick)*.05,labels[next]]
	return summary

static func upcoming(b: Dictionary) -> bool:
	var row:=schedule(b)
	var lead := int(row.get("switch_tick",-1000))-int(b.tick)
	return b.phase=="battle" and lead>0 and lead<=60

static func dam_motion_age(b: Dictionary, reduced: bool) -> float:
	if reduced or b.phase!="battle":return -1.0
	var row := schedule(b)
	if not row.has("switch_tick"):return -1.0
	var since := (int(b.tick)-int(row.switch_tick))*.05
	if since<0.0 and since>=-3.0:return since+3.0
	if since>=0.0 and since<=.48:return since
	return -1.0

static func spawn_auto(b: Dictionary, e: Dictionary, s: Dictionary) -> void:
	e.sluice_committed = s.get("sluice_committed",false)
	# Split or script placements beyond the gate already have a route.
	if e.distance > fork_distance(b,int(e.lane)%2): e.sluice_committed=true

static func advance_auto(b: Dictionary, e: Dictionary, proposed: float) -> void:
	if not e.sluice_committed:
		var entrance := int(e.lane)%2
		if proposed>=fork_distance(b,entrance):
			# Prefix coordinates and distances are identical per entrance.
			# The surplus substep is carried forward onto the chosen outgoing turn.
			e.lane = branch_lane(entrance, destination(b))
			e.sluice_committed = true

static func valid_auto(b: Dictionary) -> bool:
	if not automatic(b):
		return not b.has("sluice_auto") and b.get("balance_level",{}).get("sluice_revision",0)!=AUTO_REVISION
	if b.has("sluice_lane") or not allowed_auto(b.get("balance_level",{})) or b.get("balance_level",{}).get("sluice_revision",0)!=AUTO_REVISION:
		return false
	for e in b.get("enemies",[])+b.get("pending",[]):
		if not e is Dictionary or not e.get("sluice_committed") is bool:
			return false
		if e.get("lane",-1) not in [0,1,2,3] or (not e.sluice_committed and int(e.lane)>=2):
			return false
	return true

static func allowed_auto(level: Dictionary) -> bool:
	# Explicit approved IDs + exact authored revisions only. Unlisted
	# maps, editor drafts and rank ranges never inherit the gate rule.
	if _rollout_data.is_empty():
		var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(ROLLOUT))
		if parsed is Dictionary and parsed.get("version")==1 and parsed.get("official_revisions") is Dictionary and parsed.get("historical_revisions") is Dictionary:
			_rollout_data=parsed
		else:
			return false
	var id: String=str(level.get("id",""))
	var rev: int=int(level.get("content_revision",0))
	return rev>0 and ((_rollout_data.official_revisions.has(id) and int(_rollout_data.official_revisions[id])==rev) or _rollout_data.historical_revisions.get(id,[]).any(func(v):return int(v)==rev))

static func titles(b: Dictionary) -> Array:
	return b.balance_level.get("sluice_labels",ROUTE_TITLES)

static func _valid_cell_coordinate(value: Variant, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value==floor(value) and value>=0 and value<=maximum

static func valid_level(level: Dictionary, paths: Array) -> bool:
	if not allowed_auto(level) or level.get("goal")!="survive" or paths.size()!=4:
		return false
	var pivot: Variant = level.get("recipe",{}).get("sluice_fork")
	if not pivot is Array or pivot.size()!=2:
		return false
	for a in paths:
		if not a is Array or not a.has(pivot) or a.find(pivot)<1 or a.find(pivot)>=a.size()-1:
			return false
		if not a.all(func(c):return c is Array and c.size()==2 and _valid_cell_coordinate(c[0],14) and _valid_cell_coordinate(c[1],7)):
			return false
	var a0: int=paths[0].find(pivot)
	var a1: int=paths[1].find(pivot)
	var a2: int=paths[2].find(pivot)
	var a3: int=paths[3].find(pivot)
	if paths[0][0]==paths[1][0] or paths[0].slice(0,a0+1)!=paths[2].slice(0,a2+1) or paths[1].slice(0,a1+1)!=paths[3].slice(0,a3+1):
		return false
	if paths[0].slice(a0)!=paths[1].slice(a1) or paths[2].slice(a2)!=paths[3].slice(a3) or paths[0][a0+1]==paths[2][a2+1]:
		return false
	# The renderer's north/south gate leaves must match physical roads.
	if not paths[0][a0+1] is Array or not paths[2][a2+1] is Array:
		return false
	var long_knot: Array=paths[0][a0+1]
	var short_knot: Array=paths[2][a2+1]
	if long_knot.size()!=2 or short_knot.size()!=2 or long_knot[0]!=pivot[0] or short_knot[0]!=pivot[0] or long_knot[1]>=pivot[1] or short_knot[1]<=pivot[1]:
		return false
	var wet: Variant=level.get("recipe",{}).get("wetland_cells")
	var terrain: Variant=level.get("enabled_terrain",[])
	if not wet is Array or wet.size()!=2 or not terrain is Array or "wetland" not in terrain:
		return false
	if not wet.all(func(p):return p is Array and p.size()==2 and _valid_cell_coordinate(p[0],14) and _valid_cell_coordinate(p[1],7)):
		return false
	var long_cells: Array=ROUTES.expand(paths[0].slice(a0))
	var short_cells: Array=ROUTES.expand(paths[2].slice(a2))
	if long_cells.size()-short_cells.size()<3 or wet[0][1]!=wet[1][1] or absi(int(wet[0][0])-int(wet[1][0]))!=1:
		return false
	if not wet.all(func(p):return p in short_cells and p not in long_cells):
		return false
	var names: Variant = level.get("sluice_labels",ROUTE_TITLES)
	if not names is Array or names.size()!=2 or not names.all(func(x):return x is String and not x.is_empty() and x.length()<=8):
		return false
	var rows: Variant = level.get("sluice_waves")
	var waves: Array = level.get("waves",[])
	if not rows is Array or rows.size()!=waves.size():
		return false
	var changes := 0
	for i in rows.size():
		var r: Variant = rows[i]
		if not r is Dictionary or r.get("open",-1) not in [0,1] or not waves[i] is Dictionary:
			return false
		if r.has("switch_tick"):
			var tick: Variant = r.switch_tick
			if not (tick is int or tick is float) or not tick==int(tick) or tick<100 or tick>1600 or r.get("then",-1) not in [0,1] or r.then==r.open:
				return false
			changes+=1
		var spawns: Variant=waves[i].get("spawns")
		if not spawns is Array or not spawns.any(func(s):return s is Dictionary and s.get("lane")==0) or not spawns.any(func(s):return s is Dictionary and s.get("lane")==1):
			return false
		if spawns.any(func(s):return not s is Dictionary or s.get("lane",-1) not in [0,1] or s.get("enemy","")=="burrow_mole"):
			return false
	return changes==1

static func label_auto(tag: Label, b: Dictionary) -> void:
	var row := schedule(b)
	var path: int = destination(b)
	var names := titles(b)
	var text: String = "自动开闸 · "+names[path]
	if row.has("switch_tick") and path==int(row.open):
		if b.phase=="prep":
			text = names[path]+" → "+names[int(row.then)]+"（波中换闸）"
		elif upcoming(b):
			text = "%d 秒后换闸 · %s" % [ceili((int(row.switch_tick)-int(b.tick))*.05),names[int(row.then)]]
		elif b.phase=="battle":
			text += " · 稍后换闸"
	if tag.text!=text: tag.text=text

static func make_auto_label(view) -> Label:
	var pad := Panel.new()
	pad.name = "AutomaticSluiceBanner"
	pad.position = Vector2(272,99)
	pad.size = Vector2(352,34)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shell := StyleBoxFlat.new()
	shell.bg_color=Color("fff6dfed")
	shell.border_color=Color("b5a87d")
	shell.set_border_width_all(1)
	shell.set_corner_radius_all(11)
	shell.shadow_size=3
	shell.shadow_color=Color("6d5d3938")
	shell.shadow_offset=Vector2(0,2)
	pad.add_theme_stylebox_override("panel",shell)
	view.controls.add_child(pad)
	var tag:=Label.new()
	tag.name="AutomaticSluiceStatus"
	tag.position=Vector2(5,0)
	tag.size=Vector2(342,34)
	tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size",17 if view.app.model.state.settings.large_text else 15)
	tag.add_theme_color_override("font_color",Color("4b694f"))
	pad.add_child(tag)
	return tag

static func uses_contiguous_water(b: Dictionary) -> bool:
	if not automatic(b):return false
	if _rollout_data.is_empty():allowed_auto(b.get("balance_level",{}))
	return _rollout_data.get("official_revisions",{}).has(b.get("level",""))

static func uses_inset_art(b: Dictionary) -> bool:
	return uses_contiguous_water(b) and InsetArt.ready()

static func paint_auto_dam(canvas: Node2D, b: Dictionary, warning: bool, visual_t: float) -> void:
	if uses_inset_art(b):
		InsetArt.paint_gates(canvas,fork_point(b),destination(b),warning,visual_t)
	else:
		DamArt.paint(canvas,fork_point(b),destination(b),warning,visual_t)

static func paint_auto_water(canvas: Node2D, _m, b: Dictionary, t: float) -> void:
	# Historical G038 retains its original decoration; the formal river owns both widths.
	if uses_contiguous_water(b):return
	var side := destination(b)
	var lane := side*2
	WaterArt.current(canvas,b.route.lanes[lane],fork_point(b),_pool_center(b),side,t)

static func paint_auto_cues(canvas: Node2D, model, font: Font, phase: float) -> void:
	var b: Dictionary=model.state.battle
	var active := destination(b)*2
	for entrance in 2:
		var stop := fork_distance(b,entrance)
		for distance in range(18,int(stop)-40,115):
			var at:Vector2 = model.enemy_position({"lane":entrance,"distance":distance})
			var to:Vector2 = model.enemy_position({"lane":entrance,"distance":distance+12})
			ROAD_ART.route_entry(canvas,at,at.direction_to(to),.48,.62,phase)
		var source: Array = b.route.lanes[entrance][0]
		var base := Vector2(source[0]-19,source[1]-33)
		if source[1]<=90:base.x+=40.0 # High inlet: keep the fixed top-left sprout badge clear.
		var bg := Rect2(base-Vector2(6,17),Vector2(47,24))
		canvas.draw_style_box(entrance_box(entrance),bg)
		canvas.draw_string(font,base,"北门" if entrance==0 else "南门",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("4a6858") if entrance==0 else Color("8a6649"))
	var end := float(model.path_length(active))
	for distance in range(int(fork_distance(b,0))+50,int(end)-75,106):
		var at:Vector2=model.enemy_position({"lane":active,"distance":distance})
		var to:Vector2=model.enemy_position({"lane":active,"distance":distance+12})
		ROAD_ART.route_entry(canvas,at,at.direction_to(to),.56,.85,phase)

static var entrance_frames: Array[StyleBoxFlat]=[]

static func entrance_box(side: int) -> StyleBoxFlat:
	if entrance_frames.is_empty():
		for value in ["e4f0d9ec","f8edd9ec"]:
			var s:=StyleBoxFlat.new()
			s.bg_color=Color(value)
			s.border_color=Color("b7ab82")
			s.set_border_width_all(1)
			s.set_corner_radius_all(7)
			entrance_frames.append(s)
	return entrance_frames[side]

static func _pool_center(b: Dictionary) -> Vector2:
	var cells: Array = b.route.wetland_cells
	if cells.size()!=2:
		return Vector2(-1,-1)
	var a: Array = ROUTES.point(cells[0])
	var z: Array = ROUTES.point(cells[1])
	return Vector2((a[0]+z[0])*.5,(a[1]+z[1])*.5) # actual wet-cell axis, not the raised road lip

static func paint_pool(canvas: Node2D, b: Dictionary, origin: Vector2) -> void:
	if uses_contiguous_water(b):return
	var center := _pool_center(b)
	if center.x < 0.0:return
	WaterArt.surface(canvas,origin+center)
