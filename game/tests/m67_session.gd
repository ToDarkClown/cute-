extends "res://tests/m45_qa_session.gd"
const Ledger=preload("res://scripts/garden_guard/s7_3_growth_ledger.gd")
const Effective=preload("res://tests/m45_effective.gd")
var m67_growth_receipt:Dictionary={}
var m67_treasure_book:Dictionary={}
var m67_travel_tools:Array=[]
var m67_actual_actors:Dictionary={}
var m67_slot:Dictionary={}
var m67_quick:=true

func m67_active()->bool:return "--m67" in OS.get_cmdline_user_args() and not m67_slot.is_empty()
func m1_create_main_view():return load("res://tests/m67_map_view.gd").new()
func m3_level_id()->String:return str(held_candidate.get("id",""))
func configure_m67(c:Dictionary,e:Dictionary)->bool:
	if "--m67" not in OS.get_cmdline_user_args() or not e.has("m67") or e.m67.identity!=c.id:return false
	m67_slot=e.m67
	if not configure_candidate(c,e):return false
	campaign.layout.reward_namespace="M67/"+str(c.id)+"/"+str(c.candidate_id)
	var plan:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json"))
	if not plan is Dictionary:return false
	# Keep G identity and prerequisites, but publish actual five-level visual segments.
	for id in campaign.ids():
		if not plan.maps.has(id):continue
		var entry:Dictionary=campaign.entries[id]
		var row:Dictionary=plan.maps[id]
		entry.name=str(row.title)
		entry.region="region-%02d"%int(row.region_no)
		entry.region_id=entry.region
		if str(row.source) != str(id):return false
	m67_quick=str(m67_slot.growth_profile)!="live"
	return true

func apply_progress()->bool:
	if not m67_active():return false
	var gid:=m3_level_id()
	var progress:Variant=m67_slot.get("progress")
	if progress is Dictionary:
		if progress.get("schema","")!="m67.isolated-profile/1" or not progress.get("profile") is Dictionary or not progress.get("settings") is Dictionary:return false
		state.profile=progress.profile.duplicate(true)
		state.settings=progress.settings.duplicate(true)
		m67_treasure_book=progress.get("treasure_book",{}).duplicate(true)
		m67_travel_tools=progress.get("tools",[]).duplicate(true)
		state.mission_counter=int(progress.get("mission_counter",0))
		var key:=str(gid)
		if not m67_treasure_book.has(key):m67_treasure_book[key]={}
		session_ledger=m67_treasure_book[key]
		m67_growth_receipt={"profile":"live","ranks":state.profile.growth_ranks.duplicate(true),"coins":state.profile.coins,"scope":"isolated continuation"}
		return available_level(gid)
	if m67_quick:
		var g:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_growth.json"))
		if not g is Dictionary or FileAccess.get_sha256("res://tests/m67_growth.json")!=str(m67_slot.growth_source_sha256):return false
		var prev:Array=campaign.predecessors(gid)
		m67_growth_receipt=Ledger.apply(self,str(m67_slot.growth_profile),g.payouts,prev.size(),[],prev)
		var witness:Dictionary=m67_slot.growth_plan
		if not Effective.approx_value(m67_growth_receipt.ranks,witness.ranks) or int(m67_growth_receipt.spent)!=int(witness.spent) or int(state.profile.coins)!=int(witness.remaining):
			last_error="M67 合法购买轨迹与成长计划不同: "+str([m67_growth_receipt,witness])
			return false
	state.settings.tutorial=(not m67_quick or gid in ["G001","G002","G003"])
	if state.settings.tutorial:state.settings.s5_tutorials=["guide1.new","guide1.skill.manual"]
	m67_treasure_book[gid]={}
	session_ledger=m67_treasure_book[gid]
	return true

func start_mission(assist:bool=false,level_id:String="L01",modifier:String="",elite:bool=false,retry:bool=false)->bool:
	if not super.start_mission(assist,level_id,modifier,elite,retry):return false
	if not m67_active():return true
	var b:Dictionary=state.battle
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
	return "--test-user" in OS.get_cmdline_user_args() and restored.get("id","")==state.battle.id and restored.get("level","")==m3_level_id() and shot.get("recipe",{}).get("id","")==m1_layout().revision and restored.get("route",{}).get("recipe_id","")==m1_layout().revision and shot.get("grain_pad_ids",[])==[] and restored.get("grain_sealed_pads",[])==[]

func _evolution_wave(wave:int,total:int)->bool:
	if m67_active() and m3_level_id() in ["G001","G002"]:return false
	return super._evolution_wave(wave,total)

func snapshot()->Dictionary:
	return {"schema":"m67.isolated-profile/1","profile":state.profile.duplicate(true),"settings":state.settings.duplicate(true),
		"mission_counter":state.mission_counter,"tools":state.battle.get("tools",[]).duplicate(true),"treasure_book":m67_treasure_book.duplicate(true),"current":m3_level_id()}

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
