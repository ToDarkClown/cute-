extends "res://scripts/garden_guard/m13/generated/core/m1_g134_session.gd"
## Generated M13 runtime projection; source of truth: tests/m3_session.gd
const M32Perf=preload("res://tests/m32_perf_clock.gd")
## Explicitly enabled sample session. No test grain here. No formal level data,
## balance figures or save format are changed. One layout/ruleset per model.
const M3Catalog = preload("res://scripts/garden_guard/m13/generated/core/m3_catalog.gd")
const M3Geometry = preload("res://scripts/garden_guard/m13/generated/core/m3_layout.gd")
var m3_requested_wave_floor:bool="--m3-wave-floor" in OS.get_cmdline_user_args()
var m3_sample := ""
var m3_band := "L"
var m3_lane_mix := "base"
var m3_pattern := "standard"
var _free_roster := true
# Map -> normal settlement ledger. Keys inside a ledger deliberately match
# the original Hunt UI; the same source level in another sample gets a new ledger.
var _m3_ledgers:Dictionary = {}

func configure_m3(sample:String,free_army:bool=true,band:String="L",mix:String="base",pattern:String="standard",ledger_book:Dictionary={})->bool:
	if not session_configured or not m3_sample.is_empty() or active() or "--test-user" not in OS.get_cmdline_user_args():return false
	if sample not in M3Catalog.SAMPLES or band not in ["L","N","H"] or mix not in ["base","shell","chestnut","mixed"]:return false
	if pattern not in ["standard","alternate","simultaneous"] or (pattern!="standard" and sample!="S2") or (mix!="base" and band!="N"):return false
	if sample in M3Geometry.Technical and (band!="L" or mix!="base" or pattern!="standard"):return false
	if not t10_waves or not t10_growth or not t10_r2_density or t10_ranged!="replace":
		last_error="M3 需要开启 R2 波表和二次进化";return false
	var next:=M3Catalog.new()
	next.wave_floor=m3_requested_wave_floor and sample not in M3Geometry.Technical
	next.wave_trial=t10_waves;next.pressure=t10_ranged
	next.r2_density=t10_r2_density;next.r2_escort_map=t10_r2_escort
	next.sample=sample;next.band=band;next.mix=mix;next.pattern=pattern;next.free_army=free_army
	if next.level(next.source_id()).is_empty():
		last_error=next.load_error
		return false
	m3_sample=sample;m3_band=band;m3_lane_mix=mix;m3_pattern=pattern;_free_roster=free_army
	m2_enabled=true
	_m3_ledgers=ledger_book
	var scope:String=next.layout.reward_namespace
	if not _m3_ledgers.has(scope):_m3_ledgers[scope]={}
	session_ledger=_m3_ledgers[scope]
	campaign=next
	campaign.install(self)
	return true

func m3_level_id()->String:
	return "G105" if m3_sample=="S1" else "G134"

func start_mission(assist:bool=false,level_id:String="L01",modifier:String="",elite:bool=false,retry:bool=false)->bool:
	if m3_sample.is_empty():
		if session_configured:
			last_error="尚未选择 M3 样板";return false
		# The inherited constructor may create its base scene before opt-in.
		return super.start_mission(assist,level_id,modifier,elite,retry)
	if not campaign is M3Catalog or level_id!=m3_level_id():
		last_error="此隔离试玩只包含 %s · %s" % [m3_sample,m3_level_id()]
		return false
	return super.start_mission(assist,level_id,modifier,elite,retry)

func mission_geometry_error(route:Dictionary)->String:
	if m3_sample.is_empty():return super.mission_geometry_error(route)
	if not campaign is M3Catalog or campaign.layout.get("revision","")!=route.get("recipe_id",""):return "隔离地图版本不匹配"
	return M3Geometry.validate_geometry(route,campaign.layout)

func m1_active()->bool:
	return not m3_sample.is_empty() and campaign is M3Catalog and not campaign.layout.is_empty() and state.battle.get("level","")==m3_level_id() and state.battle.get("route",{}).get("recipe_id","")==campaign.layout.revision

func m1_create_main_view():
	# S3 historical launcher never sets this explicit, nonpersistent QA flag.
	if m3_sample=="S3" and "--m3c-bench" in OS.get_cmdline_user_args() and "--probe" in OS.get_cmdline_user_args():
		return load("res://scripts/garden_guard/m13/generated/core/m32_map_view.gd").new()
	return load("res://scripts/garden_guard/m13/generated/core/m3_map_view.gd").new()

func rework_treasure_sites()->Dictionary:
	if not m1_active():return super.rework_treasure_sites()
	var result:={}
	for key in campaign.layout.boxes:result[key]=m1_box_center(key)
	return result

func m3_free_army()->bool:
	return _free_roster and m1_active()

func m3_free_cells()->int:
	if not m1_active():return 0
	# Box, seal and guardian occupy disjoint pads. Fallen instances still reserve
	# their pad for replacement. No ceiling depends on the standing roster.
	var occupied:int=state.battle.guardians.size()+GrainPads.sealed(state.battle).size()
	for key in campaign.layout.boxes:
		if int(left.get(key,0))>0:occupied+=m1_box_feet(str(key)).size()
	return maxi(0,campaign.layout.pad_to_cell.size()-occupied)

func roster_limit_reached()->bool:
	if m3_free_army():return m3_free_cells()==0
	return super.roster_limit_reached()

func team_cap()->int:
	# Only structural callers (e.g. preset array length) need a bounded length.
	# New recruitment and route candidates check land, never this function.
	if m3_free_army():return campaign.layout.pad_to_cell.size()
	return super.team_cap()

func guard_capacity_error()->String:
	return "没有空地" if m3_free_army() else super.guard_capacity_error()

func placement_error(actor:String,pad:int,moving_id:int=-1)->String:
	if not m3_free_army():return super.placement_error(actor,pad,moving_id)
	# Frozen S3 has an unconditional player-count comparison. Validate this one
	# free-roster rule here, then S3/S4/S5 still do the one real transaction,
	# combat initialization, fallen replacement and instance-ID assignment.
	if moving_id>=0:return "守卫上阵后位置固定"
	if state.battle.phase!="prep":return "守护进行时不能布阵"
	return free_army_prep_error(actor,pad)

# Shared read-only next-preparation quote. No phase/state edits; actual
# placement still requires prep above. M9 reward cards use this same check.
func free_army_prep_error(actor:String,pad:int)->String:
	var b:Dictionary=state.battle
	if not can_recruit(actor) or actor not in state.profile.unlocked or definition(actor).is_empty():return "守卫尚未解锁"
	if pad<0 or pad>=campaign.layout.pad_to_cell.size():return "请选择场内空地" if m3_free_cells()>0 else "没有空地"
	var cell:int=campaign.layout.pad_to_cell[pad]
	var kind:=m1_cell_state(cell)
	if kind=="occupied":
		if fallen_guard_on_pad(pad).is_empty():return "没有空地" if m3_free_cells()==0 else "部署位置已占用"
	elif kind!="free":return m1_reason(cell)
	var shortfall:int=definition(actor).cost-b.food
	if shortfall>0:return "筹备粮不足，还需 %d 粮" % shortfall
	return ""

# First batch normally remains the frozen queue; this opt-in is an A/B arm.
# The second batch session owns its own late-bound counterraid/sluice filtering.
var m3_timing_enabled := false
var m3_cadence_report:Dictionary = {}
var _m3_cadence_key := ""
var _m3_cadence_rows:Array = []

func wave_queue()->Array:
	var raw:Array=super.wave_queue()
	if m3_sample not in ["S0","S1","S2","S3","S3i"] or raw.is_empty() or not m1_active():return raw
	var w:int=state.battle.wave
	var added:bool=campaign.wave_floor and w>=0 and w<campaign.floor_audit.size() and int(campaign.floor_audit[w].added)>0
	if not (added or m3_timing_enabled or "--m32-timing" in OS.get_cmdline_user_args()):
		return raw
	var b:Dictionary=state.battle
	var key:String=str([m3_sample,b.id,b.wave,raw.hash(),campaign.layout.revision])
	if key!=_m3_cadence_key:
		var built:Dictionary=preload("res://scripts/garden_guard/m13/generated/core/m32_spawn_cadence.gd").apply(self,raw,campaign.layout.paths)
		_m3_cadence_key=key;_m3_cadence_rows=built.rows;m3_cadence_report=built.report
	return _m3_cadence_rows.duplicate(true)

# M3-only constant-time ID hints. Replacements, reorders, deaths and retries read
# the current row, not a retained guardian; misses/fallen match the legacy scan.
var _m32_slots:Dictionary={}
func unit(id:int)->Dictionary:
	if not M32Perf.enabled:return super.unit(id)
	var rows:Array=state.battle.get("guardians",[])
	var i:int=_m32_slots.get(id,-1)
	if i>=0 and i<rows.size() and int(rows[i].id)==id:return rows[i] if rows[i].hp>0 else {}
	for j in rows.size():
		var g:Dictionary=rows[j]
		_m32_slots[int(g.id)]=j
		if g.id==id:return g if g.hp>0 else {}
	return {}

# These inputs cannot be changed by the UI during one synchronous battle tick:
# clear on both ends. Never retain or alias a caller's mutable stats dictionary.
var _m32_step:bool=false
var _m32_stats:Dictionary={}
func stats(actor:String)->Dictionary:
	if not _m32_step:return super.stats(actor)
	if not _m32_stats.has(actor):_m32_stats[actor]=super.stats(actor)
	return _m32_stats[actor].duplicate()

func tick()->void:
	var clock:=M32Perf.clock()
	_m32_step=M32Perf.enabled and state.battle.get("phase","")=="battle"
	super.tick()
	_m32_step=false
	_m32_stats.clear();_m32_points.clear()
	M32Perf.count("native_model",clock)

# A barracks can ask for a target's coordinates repeatedly within a single
# tick. Distances can change *inside* that tick: compare exact distance/lane
# and route identity on every hit. Never cache a target decision.
var _m32_points:Dictionary={}
var _m32_route:Dictionary={}
func enemy_position(e:Dictionary)->Vector2:
	if not _m32_step:return super.enemy_position(e)
	var route:Dictionary=state.battle.route
	if not is_same(route,_m32_route):_m32_points.clear();_m32_route=route
	var id:int=e.get("id",-1)
	if id<0:return super.enemy_position(e)
	var row:Array=_m32_points.get(id,[])
	if row.size()==3 and row[0]==e.lane and row[1]==e.distance:return row[2]
	var at:=super.enemy_position(e)
	_m32_points[id]=[e.lane,e.distance,at]
	return at
