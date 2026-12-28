extends "res://scripts/garden_guard/m14/generated/core/m45_session.gd"

const Effective=preload("res://scripts/garden_guard/m14/generated/core/m45_effective.gd")
const M9Rules=preload("res://scripts/garden_guard/m14/generated/core/m9_campaign_rules.gd")
var m11_packet:Dictionary={}
var m12_packet:Dictionary={}
var m9_packet:Dictionary={}
var m10_packet:Dictionary={}
var m67_growth_receipt:Dictionary={}
var m67_treasure_book:Dictionary={}
var m67_travel_tools:Array=[]
var m67_actual_actors:Dictionary={}
var m67_slot:Dictionary={}
var m67_quick:=false
var pattern_log:Array=[]
var read_lessons:Dictionary={}

func configure_rework(enabled:bool=true,ledger:Dictionary={},with_treasure:bool=true,carry:bool=false)->bool:
	var ok:=super.configure_rework(enabled,ledger,with_treasure,carry)
	if ok and enabled and m67_active():
		var observer:Callable=combat.spawn_observer
		combat=load("res://scripts/garden_guard/m14/generated/core/m10_combat.gd").new(self) if m10_active() else preload("res://scripts/garden_guard/m14/generated/core/m67_combat.gd").new(self)
		combat.spawn_observer=observer
	return ok

const M13Lane=preload("res://scripts/garden_guard/m14/generated/core/exact_lane_index.gd")
var m13_perf_on:bool=true
var _m13_lane:=M13Lane.new()
var _m13_tick_on:=false
var _m13_defs:Dictionary={}
var _m13_stats:Dictionary={}
var _m13_guard_values:Dictionary={}

func tick()->void:
	_m13_tick_on=m13_perf_on and state.battle.get("phase","")=="battle" and is_s5()
	super.tick()
	if _m13_tick_on:
		_m13_tick_on=false;_m13_defs.clear();_m13_stats.clear();_m13_guard_values.clear()

func guardian_stats(g:Dictionary)->Dictionary:
	if not _m13_tick_on:return super.guardian_stats(g)
	# During one synchronous tick the route, highground and paid stages cannot change.
	# The only per-instance input to the approved stat formula is E stage and highground.
	var actor:String=g.actor
	var stage:int=int(trained.get(g.get("id",-1),{}).get("tier",1)) if trained.has(g.get("id",-1)) else 0
	var key:int=stage*2+int(g.pad==state.battle.route.highground_pad)
	var by_stage:Dictionary=_m13_guard_values.get_or_add(actor,{})
	if not by_stage.has(key):by_stage[key]=super.guardian_stats(g)
	return by_stage[key].duplicate()

func centerline(e:Dictionary)->Vector2:
	if m13_perf_on and is_s5() and state.battle.has("route"):
		_m13_lane.bind(self)
		var v:=_m13_lane.center(int(e.lane),float(e.distance))
		if v!=Vector2.INF:return v
	return super.enemy_position(e)

func enemy_position(e:Dictionary)->Vector2:
	return (centerline(e) if m13_perf_on else super.enemy_position(e))+e.get("m67_side",Vector2.ZERO)


func m67_active()->bool:return true and not m67_slot.is_empty()
func m1_create_main_view():return load("res://scripts/garden_guard/m14/render_view.gd").new()
func m3_level_id()->String:return str(held_candidate.get("id",""))
func configure_m67(c:Dictionary,e:Dictionary)->bool:
	var key:String=str(c.get("id",""))
	if key!=str(e.get("id","")) or str(e.get("candidate_id",""))!=str(c.get("candidate_id","")):return false
	if e.get("m67",{}).get("identity")!=key or e.m67.get("growth_profile")!="live" or e.m67.get("progress")!=null:return false
	var eight:Dictionary=e.get("m8",{})
	if eight.get("schema")!="m8.rules/1" or eight.get("mode")!="full" or not eight.get("fx",false) or int(eight.get("mat_limit",0)) not in [1,2]:return false
	m8_trial=true;m8_enabled=true;m8_cards=true;m8_fx=true;m8_mat_limit=int(eight.mat_limit)
	for n in [9,10,11,12]:
		var block:Dictionary=e.get("m%d"%n,{})
		if block.get("schema")!="m%d.runtime/1"%n or block.get("id")!=key:return false
	m9_packet=e.m9;m10_packet=e.m10;m11_packet=e.m11;m12_packet=e.m12
	var early:bool=m9_packet.get("early_dual",false)
	if int(m9_packet.get("route_capacity",0))!=M9Rules.capacity(key,early) or m9_packet.get("offer_waves",[])!=M9Rules.schedule(key,c.wave.waves.size(),early):return false
	if m10_packet.get("old_spacing",true) or m11_packet.get("no_fx",true) or m11_packet.get("m10_waves",true) or m12_packet.get("no_perf",true):return false
	if m11_packet.get("economy",{})!={"longneck_cost":4,"cat_cost":5,"evolution":[4,4],"active_cost":2,"commands_first_cost":1}:return false
	m9_enabled=true;m10_enabled=true;m11_enabled=true;m12_enabled=true
	m10_old_spacing=false;m11_fx_enabled=true;m12_performance=true
	m67_slot=e.m67
	if not configure_candidate(c,e):return false
	# The M12 profile/checkpoint namespace is independent, but the same frozen
	# candidate/treasure ID must retain its already-approved M11 coin quote.
	campaign.layout.reward_namespace=("M11/"+str(m11_packet.profile_tag)+"/" if m11_active() else "M10/"+str(m10_packet.profile_tag)+"/" if m10_active() else "M9/" if m9_active() else "M67/")+str(c.id)+"/"+str(c.candidate_id)
	var plan:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/m14/runtime/m67_plan.json"))
	if not plan is Dictionary:return false
	if m12_active() and not load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd").apply_plan(plan.maps,c):return false
	# Keep G identity and prerequisites, but publish actual five-level visual segments.
	for id in campaign.ids():
		if not plan.maps.has(id):continue
		var entry:Dictionary=campaign.entries[id]
		var row:Dictionary=plan.maps[id]
		entry.name=str(row.title)
		entry.region="region-%02d"%int(row.region_no)
		entry.region_id=entry.region
		if str(row.source) != str(id):return false
	for page:Dictionary in campaign.journey_pages:
		var first:Dictionary=plan.maps[page.levels[0].id]
		page.region="region-%02d"%int(first.region_no)
		page.region_name=first.region_title
	m67_quick=str(m67_slot.growth_profile)!="live"
	return true

func apply_progress()->bool:
	if not m67_active():return false
	var gid:=m3_level_id()
	state.settings.tutorial=(not m67_quick or gid in ["G001","G002","G003"])
	if state.settings.tutorial:state.settings.s5_tutorials=["guide1.new","guide1.skill.manual"]
	m67_treasure_book[gid]={}
	session_ledger=m67_treasure_book[gid]
	return true

func start_mission(assist:bool=false,level_id:String="L01",modifier:String="",elite:bool=false,retry:bool=false)->bool:
	if not super.start_mission(assist,level_id,modifier,elite,retry):return false
	if not m67_active():return true
	var b:Dictionary=state.battle
	if m9_active():b.m9_trial=true
	if m10_active():b.m10_trial=true
	if m11_active():b.m11_trial=true
	if m12_active():b.m12_trial=true
	var kind:String=held_candidate.goal.kind
	# Old G028 and historical checkpoint compatibility may install a mechanism by
	# G number alone. Here the signed generation, not the legacy number, is authoritative.
	if kind!="outpost":b.erase("outpost")
	if kind!="counterraid":b.erase("counterraid_choice")
	if kind!="sluice":
		b.erase("sluice_lane")
		b.erase("sluice_auto")
	if kind=="counterraid" and not b.has("counterraid_choice"):b.counterraid_choice=""
	if kind=="sluice" and not b.has("sluice_auto"):b.sluice_auto=Sluice.AUTO_REVISION
	if not retry and m67_travel_tools.size()==2:
		for i in 2:
			var tool:String=m67_travel_tools[i]
			if tool.is_empty() or tool_open(tool): b.tools[i]=tool
	# Correct trial-specific mechanism and selected tools at the first true boundary.
	if not retry and b.wave==0 and b.phase=="prep":
		# G017 originally assumed fixed pad indices when no historical lock data
		# existed. Adopt this signed layout's full declaration only on fresh entry.
		var lay:Dictionary=m1_layout()
		var declared:Array=[]
		for cell in lay.seals:declared.append(int(lay.cell_to_pad[cell]))
		if b.get("grain_sealed_pads",[])!=declared:b.grain_sealed_pads=declared
		b.erase("wave_checkpoint")
		_remember_wave_start()
	return true

func validate_trial_wave_seals(restored:Dictionary)->bool:
	if not m67_active() or not m1_active() or not m1_layout().seals.is_empty():return super.validate_trial_wave_seals(restored)
	var shot:Dictionary=restored.get("campaign_snapshot",{}).get("level",{})
	return true and restored.get("id","")==state.battle.id and restored.get("level","")==m3_level_id() and shot.get("recipe",{}).get("id","")==m1_layout().revision and restored.get("route",{}).get("recipe_id","")==m1_layout().revision and shot.get("grain_pad_ids",[])==[] and restored.get("grain_sealed_pads",[])==[]

# Only M9 quotes a different recruit; the native transaction charges the definition,
# creates g.paid, and returns that stored payment less the original recall fee.
func definition(actor:String,guardian:bool=true)->Dictionary:
	if _m13_tick_on and not guardian:
		# The previous resolver returns the same immutable enemy definition reference.
		if not _m13_defs.has(actor):_m13_defs[actor]=super.definition(actor,false)
		return _m13_defs[actor]
	var entry:=super.definition(actor,guardian)
	if m9_active() and guardian and actor=="claude" and not entry.is_empty():
		entry=entry.duplicate()
		entry.cost=M9Rules.CAT_COST-int(state.battle.get("form","")=="route_recruit")
	if m11_active() and guardian and actor=="longneck" and not entry.is_empty():
		entry=entry.duplicate()
		entry.cost=int(m11_packet.economy.longneck_cost)-int(state.battle.get("form","")=="route_recruit")
	if m12_active() and guardian and actor=="bigmouth" and not entry.is_empty():
		entry=entry.duplicate();entry.name="菜叶柯基"
	return entry

func stats(actor:String)->Dictionary:
	if _m13_tick_on and _m13_stats.has(actor):return _m13_stats[actor].duplicate()
	var d:=super.stats(actor)
	if d.has("cost") and ((m9_active() and actor=="claude") or (m11_active() and actor=="longneck")):
		d.cost=definition(actor).cost
	if m12_active() and actor=="bigmouth" and d.has("name"):d.name="菜叶柯基"
	if _m13_tick_on:_m13_stats[actor]=d.duplicate()
	return d

# Candidate admission must use the actual future purchase quote and cell
# legality. In particular a treasure is not free land; a fallen instance is
# a legal replacement. The phase gate remains enforced for actual purchases.
func recruitable_route_pad(id:String)->int:
	if not m9_active():return super.recruitable_route_pad(id)
	if not active() or not _catalog.has(id) or state.battle.phase not in ["prep","reward"]:return -1
	var actor:String=_catalog[id].actor
	if _present_actor(actor):return -1
	for pad:int in map_data().pads.size():
		if not free_army_prep_error(actor,pad).is_empty():continue
		var prospect:Dictionary={"actor":actor,"id":-2,"pad":pad,"hp":stats(actor).hp}
		if Catalogue.feasible(self,id,prospect):return pad
	return -1

func capacity()->int:
	if m9_active():return int(m9_packet.route_capacity)
	return super.capacity()

func _evolution_wave(wave:int,total:int)->bool:
	if m67_active() and m3_level_id() in ["G001","G002"]:return false
	if m9_active():
		if wave<1 or wave>=total-1 or chosen_routes.size()>=capacity():return false
		var slots:Array=m9_packet.offer_waves
		var used:int=int(_claimed_sources.get("m8:offered_slots",0))
		return used<slots.size() and wave>=int(slots[used])
	return super._evolution_wave(wave,total)

func snapshot()->Dictionary:
	var payload:Dictionary={"schema":"m67.isolated-profile/1","profile":state.profile.duplicate(true),"settings":state.settings.duplicate(true),
		"read_lessons":read_lessons.duplicate(),"mission_counter":state.mission_counter,"tools":state.battle.get("tools",[]).duplicate(true),"treasure_book":m67_treasure_book.duplicate(true),"current":m3_level_id()}
	if m12_active():payload["experiment"]=m12_packet.profile_tag
	elif m11_active():payload["experiment"]=m11_packet.profile_tag
	elif m10_active():payload["experiment"]=m10_packet.profile_tag
	elif m9_active():payload["experiment"]=m9_packet.profile_tag
	elif m8_trial:payload["experiment"]="m8"
	return payload

func settle()->bool:
	var already:bool=state.battle.get("m67_treasure_paid",0)>0
	var ok:=super.settle()
	if ok and m67_active():
		var b:Dictionary=state.battle
		# Native quest settlement already credited gate/base/outpost. Treasure has its own
		# one-time run ledger; only newly accepted treasure amount is transferred here.
		if paid>0 and not already:
			add_coins(paid)
			b.m67_treasure_paid=paid
	return ok

func m14_active()->bool:return true
