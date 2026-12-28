extends "res://scripts/garden_guard/m13/generated/core/m3_session.gd"
## Generated M13 runtime projection; source of truth: tests/m32_session.gd
## Explicitly selected M3 batch 2. Never installs onto a production session.
const PMaps=preload("res://scripts/garden_guard/m13/generated/core/m32_layout.gd")
const PCatalog=preload("res://scripts/garden_guard/m13/generated/core/m32_catalog.gd")
const PCadence=preload("res://scripts/garden_guard/m13/generated/core/m32_spawn_cadence.gd")
var m32_scenery:="B1"
var m32_old_timing:=false
var m32_last_plan:Dictionary={}
var _m32_key:=""
var _m32_rows:Array=[]

func configure_m32(sample:String,band:String="N",old_timing:bool=false,ledger_book:Dictionary={},scenery:String="B1")->bool:
	if not session_configured or active() or m3_sample!="" or "--test-user" not in OS.get_cmdline_user_args():return false
	if scenery not in ["B1","B2"]:
		last_error="景群模式无效："+scenery
		return false
	if sample not in PMaps.Samples or band not in ["L","N","H"]:
		last_error="P 图或怪量档无效："+sample+"/"+band
		return false
	if not t10_waves or not t10_growth or not t10_r2_density or not t10_r2_escort or t10_ranged!="replace":
		last_error="M3 第二批需要完整 R2 样板配置"
		return false
	var next:=PCatalog.new()
	next.wave_floor=m3_requested_wave_floor and scenery=="B2"
	next.sample=sample;next.band=band;next.free_army=true;next.scenery=scenery
	next.wave_trial=t10_waves;next.pressure=t10_ranged
	next.r2_density=t10_r2_density;next.r2_escort_map=t10_r2_escort
	if next.level(next.source_id()).is_empty():
		last_error=next.load_error
		return false
	m3_sample=sample;m3_band=band;m32_scenery=scenery;m32_old_timing=old_timing;_free_roster=true;m2_enabled=true
	_m3_ledgers=ledger_book
	var scope:String="M32/%s/%s/%s"%[sample,next.layout.revision,band]
	next.layout.reward_namespace=scope
	if not _m3_ledgers.has(scope):_m3_ledgers[scope]={}
	session_ledger=_m3_ledgers[scope]
	campaign=next
	campaign.install(self)
	return true

func m3_level_id()->String:
	return PMaps.progress_for(m3_sample) if m3_sample in PMaps.Samples else super.m3_level_id()

func m32_scene_region()->String:
	return str(m1_layout().get("region",""))

func m1_create_main_view():
	return load("res://scripts/garden_guard/m13/generated/core/m32_map_view.gd").new()

func wave_queue()->Array:
	if not m1_active() or m32_old_timing:return super.wave_queue()
	var b:Dictionary=state.battle
	if not b.has("balance_level") or int(b.wave)>=b.balance_level.waves.size():return super.wave_queue()
	var raid:bool=b.has("counterraid_choice") and int(b.wave)==CounterRaid.wave_index(b)
	var side:String=b.get("counterraid_choice","") if raid else ""
	var key:=str([b.id,m3_sample,m3_band,b.wave,side,b.get("sluice_lane",-1),campaign.layout.revision])
	if key==_m32_key:return _m32_rows.duplicate(true)
	var raw:Array=b.balance_level.waves[b.wave].spawns if raid else super.wave_queue()
	if raw.is_empty():return []
	var schedule:=PCadence.apply(self,raw,campaign.layout.paths)
	var result:Array=schedule.rows
	if raid and side in CounterRaid.SIDES:
		var nest:=CounterRaid.target(b,side)
		result=result.filter(func(r):return not CounterRaid.removes(r,side,nest,false))
	_m32_key=key;_m32_rows=result
	m32_last_plan=schedule.report
	m3_cadence_report=schedule.report
	return _m32_rows.duplicate(true)

## Selective, nonpersistent trial seals. G010/G015 do not normally have this feature.
## Install the exact authored list before the first genuine boundary capture; an empty
## live list after buying a seal must never be replenished mid-mission.
func _trial_seal_override()->bool:return m3_sample in ["P03","P08"]
func _trial_face_approach()->bool:return m3_sample=="P03" and m32_scenery=="B2"

func _remember_wave_start()->void:
	var b:Dictionary=state.battle
	if _trial_face_approach() and m1_active() and b.phase=="prep" and b.wave==0 and not b.has("wave_checkpoint") and b.has("outpost"):
		# The original scout starts facing the official route's left entry. Here
		# read this real route just upstream; combat then tracks the actual foe.
		var o:Dictionary=b.outpost
		var geometry:Dictionary=m1_layout()
		if geometry.has("trial_outpost_progress"):
			o.at=roundi(path_length(int(o.lane))*float(geometry.trial_outpost_progress))
		var contact:=enemy_position({"lane":o.lane,"distance":o.at})
		var upstream:=enemy_position({"lane":o.lane,"distance":maxi(0,int(o.at)-12)})
		if not is_equal_approx(upstream.x,contact.x):o.face=1 if upstream.x>contact.x else -1
	if _trial_seal_override() and m1_active() and not b.has("grain_sealed_pads") and b.wave==0 and b.phase=="prep" and not b.has("wave_checkpoint"):
		var declared:Array=m1_layout().level.grain_pad_ids
		b.grain_sealed_pads=declared.duplicate()
	super._remember_wave_start()

## Only the isolated model exposes this hook. The shipped gate still rejects G010/G015,
## and the shipped disk save decoder remains unmodified. A restored P-only seal is accepted
## solely for this active sample, exact rule/geometry, authored set and legal remainder.
func validate_trial_wave_seals(restored:Dictionary)->bool:
	if not _trial_seal_override() or not m1_active():return GrainPads.valid(restored)
	if "--test-user" not in OS.get_cmdline_user_args() or not campaign is PCatalog:return false
	if restored.get("level","")!=m3_level_id() or restored.get("id","")!=state.battle.id:return false
	var lay:Dictionary=m1_layout()
	var shot:Dictionary=restored.get("campaign_snapshot",{}).get("level",{})
	if shot.get("id","")!=m3_level_id() or shot.get("campaign_rules",0)!=2:return false
	if shot.get("recipe",{}).get("id","")!=lay.revision or restored.get("route",{}).get("recipe_id","")!=lay.revision:return false
	var allowed:Array=[]
	for cell:int in lay.seals:allowed.append(lay.cell_to_pad.get(cell,-1))
	if allowed.is_empty() or -1 in allowed or shot.get("grain_pad_ids",[])!=allowed:return false
	var left_seals:Variant=restored.get("grain_sealed_pads")
	if not left_seals is Array or left_seals.size()>allowed.size():return false
	var seen:Dictionary={}
	for pad:Variant in left_seals:
		if not pad is int or pad not in allowed or seen.has(pad):return false
		seen[pad]=true
	for guardian:Dictionary in restored.get("guardians",[]):
		if seen.has(guardian.get("pad",-1)):return false
	return true
