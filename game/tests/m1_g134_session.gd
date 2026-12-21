extends "res://tests/rework_trial_session.gd"
## G134-only opt-in. Production model, R2 session, save reader and economy are unchanged.
const M1Catalogue = preload("res://tests/m1_g134_catalog.gd")
const M1Layout = preload("res://tests/m1_g134_layout.gd")
const M1Hints = preload("res://tests/m1_g134_recommend.gd")
var m2_enabled:=false
var m1_mode:=""
var _m1_hints:=M1Hints.new()
var _m2_hints:=preload("res://tests/m2_g134_recommend.gd").new()

func m1_create_main_view():
	return load("res://tests/m1_g134_view.gd").new()

func start_mission(assist:bool=false,level_id:String="L01",modifier:String="",elite:bool=false,retry:bool=false)->bool:
	if m1_mode in ["original-road","new-road"] and session_configured:
		if level_id!="G134":
			last_error="地图样板只开放 G134，请从对应入口体验其他关卡。"
			return false
		if not campaign is M1Catalogue or campaign.get("m1_mode")!=m1_mode:
			var next:=M1Catalogue.new()
			next.wave_trial=t10_waves
			next.pressure=t10_ranged
			next.r2_density=t10_r2_density
			next.r2_escort_map=t10_r2_escort
			next.m1_mode=m1_mode
			campaign=next
			campaign.install(self)
	return super.start_mission(assist,level_id,modifier,elite,retry)

func m1_active()->bool:
	return campaign is M1Catalogue and not campaign.layout.is_empty() and state.battle.get("level","")=="G134" and state.battle.get("route",{}).get("recipe_id","")==campaign.layout.revision

func m2_fixed_formation()->bool:
	return m2_enabled and m1_active()

func m1_layout()->Dictionary:
	return campaign.layout if m1_active() else {}

func m1_cell_at(p:Vector2)->int:
	return M1Layout.cell_at(p)

func m1_pad_at(p:Vector2)->int:
	return int(m1_layout().get("cell_to_pad",{}).get(m1_cell_at(p),-1))

func m1_cell_state(cell:int)->String:
	if cell<0 or cell>=120 or not m1_active():return "outside"
	var lay:Dictionary=campaign.layout
	if lay.permanent.has(cell):return lay.permanent[cell]
	var pad:int=lay.cell_to_pad[cell]
	if GrainPads.blocked(state.battle,pad):return "sealed"
	for key in lay.boxes:
		if lay.boxes[key]==cell and left.get(key,0)>0:return "treasure"
	for g in state.battle.guardians:
		if g.pad==pad:return "occupied"
	return "free"

func m1_reason(cell:int)->String:
	match m1_cell_state(cell):
		"outside":return "请选择田里的空地"
		"road":return "这是来路，不能布阵"
		"goal":return "这里是粮仓"
		"prop":return "这里有景物，换块空地吧"
		"sealed":return "备战时双击，花 2 粮开地"
		"treasure":return "先打破宝物，这块地就能布阵"
		"occupied":return "这里已经有伙伴了"
	return ""

func reset_run():
	super.reset_run()
	if not m1_active():return
	points={}
	for key in campaign.layout.boxes:
		points[key]=M1Layout.center(campaign.layout.boxes[key])
	# A claimed cache is still a physical object in a fresh replay. Only settlement
	# reads the ledger; do not make previously claimed terrain free on entry.
	left=LIFE.duplicate()
	checkpoint=left.duplicate()
	_m1_hints.invalidate()

func chip(key,g,kind,origin):
	if m1_active() and (not left.has(key) or left[key]<=0):return
	super.chip(key,g,kind,origin)

func placement_error(actor:String,pad:int,moving_id:int=-1)->String:
	if moving_id>=0 and m2_fixed_formation():return "守卫上阵后位置固定"
	if m1_active() and pad>=0 and pad<campaign.layout.pad_to_cell.size():
		var cell:int=campaign.layout.pad_to_cell[pad]
		if m1_cell_state(cell)=="treasure":return m1_reason(cell)
	return super.placement_error(actor,pad,moving_id)

func place(actor:String,pad:int,moving_id:int=-1)->bool:
	# Old placement callers cannot reuse an instance to change its cell.
	if moving_id>=0 and m2_fixed_formation():return false
	return super.place(actor,pad,moving_id)

func swap_guardian(id:int,to_pad:int)->bool:
	# Reject both empty-cell relocations and occupied-cell exchanges before
	# they can change the model, growth cache, or roster.
	if m2_fixed_formation():return false
	if m1_active():
		if to_pad<0 or to_pad>=campaign.layout.pad_to_cell.size():return false
		var kind:=m1_cell_state(campaign.layout.pad_to_cell[to_pad])
		if kind not in ["free","occupied"]:return false
		var g:=unit(id)
		if g.is_empty() or int(g.hp)<=0:return false
		# A fallen guardian is still on its cell. Replace through recruit, not
		# by moving a living guard through the fallen instance.
		if not fallen_guard_on_pad(to_pad).is_empty():return false
	return super.swap_guardian(id,to_pad)

func recruitable_route_pad(id:String)->int:
	if not m1_active():return super.recruitable_route_pad(id)
	if not active() or not _catalog.has(id):return -1
	var actor:String=_catalog[id].actor
	var b:Dictionary=state.battle
	if _present_actor(actor) or not can_recruit(actor) or actor not in state.profile.unlocked:return -1
	if b.guardians.size()>=team_cap() or definition(actor).is_empty() or b.food<definition(actor).cost:return -1
	for cell in campaign.layout.pad_to_cell:
		if m1_cell_state(cell)!="free":continue
		var p:int=campaign.layout.cell_to_pad[cell]
		if Catalogue.feasible(self,id,{"actor":actor,"id":-2,"pad":p,"hp":stats(actor).hp}):return p
	return -1

func m1_recommend(actor:String,moving_id:int=-1)->Array:
	if not m1_active():return []
	if m2_fixed_formation():return [] if moving_id>=0 else _m2_hints.for_actor(self,actor)
	return _m1_hints.for_actor(self,actor,moving_id)
