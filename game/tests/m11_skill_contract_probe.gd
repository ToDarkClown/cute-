extends SceneTree
## Business transactions against a signed, throwaway M11 model. Synthetic
## budget and wounds make boundary tests deterministic, not normal-grain wins.
const SignedInput=preload("res://tests/m67_input.gd")
const Policy=preload("res://tests/m11_skill_rules.gd")
const Checkpoint=preload("res://scripts/garden_guard/s7_wave_checkpoint.gd")
var report_path:=""
var log_rows:Array=[]
var failures:Array=[]
func _initialize()->void:run.call_deferred()
func workspace_tmp()->String:return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"
func assertion(ok:bool,key:String)->void:
	log_rows.append({"id":key,"ok":ok})
	if not ok:failures.append(key)

func branch(c:Dictionary,discount:bool)->void:
	var m=SignedInput.model(c)
	if m==null or not m.has_method("m11_active") or not m.m11_active():
		assertion(false,"signed M11 campaign required");return
	var who:="discount" if discount else "standard"
	# Explicit fixture-owned talent profile. Capture the regular mission
	# boundary after setup so no artificial checkpoint signature is needed.
	m.state.profile.tree.erase("commands")
	m.state.profile.growth_ranks.erase("commands")
	if discount:m.grant_tree_node("commands")
	if not m.start_mission(false,str(c.id)):
		assertion(false,who+" fresh controlled mission");return
	var b:Dictionary=m.state.battle
	assertion(("commands" in b.tree)==discount,who+" actual mission talent snapshot")
	assertion(m.new_skill_kit() and m.tool_open("whistle_focus") and m.tool_open("radish_aid"),who+" signed fixture has both skills")
	assertion(m.equip_tools(["whistle_focus","radish_aid"]),who+" equip Q/W in prep")
	assertion(not m.equip_tools(["whistle_focus","whistle_focus"]),who+" duplicate rejected")
	assertion(not m.equip_tools(["unregistered_tool",""]),who+" unknown rejected")
	var slot:=-1
	for i in m.map_data().pads.size():
		if m.placement_error("bigmouth",i).is_empty():
			slot=i;break
	if slot<0 or not m.place("bigmouth",slot):assertion(false,who+" need legal guard");return
	var g:Dictionary=b.guardians[-1]
	b.food=8
	if not m.start_wave():assertion(false,who+" real start_wave");return
	var before:Dictionary=Checkpoint.decode(m,b)
	assertion(not before.is_empty(),who+" real prep checkpoint")
	assertion(not m.equip_tools(["",""]),who+" battle loadout locked")
	var ward:Vector2=m.pad_position(g.pad)
	var keys_before:Array=b.tools.duplicate()
	b.food=1
	assertion(not m.use_tool("whistle_focus",Vector2(-20,-20)) and b.food==1 and b.tool_events.is_empty(),who+" invalid aim preserves 1 grain and first receipt")
	assertion(not m.use_tool("radish_aid",ward,g.id) and b.tool_events.is_empty(),who+" full ally rejected")
	g.hp=1
	var preview:Array=m.tool_preview("radish_aid",ward,g.id)
	assertion((not preview.is_empty())==discount and b.food==1 and b.tool_events.is_empty(),who+" quote and target preview free")
	var cast:bool=m.use_tool("radish_aid",ward,g.id)
	assertion(cast==discount and b.food==(0 if discount else 1),who+" actual 1 grain purchase boundary")
	assertion(b.tool_events.size()==(1 if discount else 0),who+" actual first receipt")
	if not discount:
		b.food=2
		assertion(m.use_tool("radish_aid",ward,g.id) and b.food==0,who+" baseline cost 2")
	b.food=6
	var different_id:="whistle_focus"
	var past:int=b.tool_events.size()
	for j in 3:
		m.combat.spawn({"enemy":"slime","lane":0,"distance":120.0+j*6.0,"at_tick":0})
		var e:Dictionary=b.enemies.back()
		var aim_pt:Vector2=m.enemy_position({"lane":0,"distance":maxf(0,e.distance-4)})
		assertion(m.use_tool(different_id,aim_pt),who+" different Q succeeds "+str(j))
		assertion(b.food==4-2*j and b.tool_events.size()==past+j+1,who+" exact Q food+receipt "+str(j))
	assertion(not m.use_tool("whistle_focus",ward) and b.food==0 and b.tool_events.size()==past+3,who+" no extra cast at zero")
	var ids:Array=[]
	for row:Dictionary in b.report.commands:
		assertion(not ids.has(row.event_id),who+" unique business receipt")
		ids.append(row.event_id)
	assertion(ids==b.tool_events,who+" event and command report match")
	var costs:Array=b.report.commands.map(func(row):return row.get("grain_paid",-1))
	assertion(costs==([1,2,2,2] if discount else [2,2,2,2]),who+" exact per-cast business receipt prices")
	assertion(m.active_skill_food_cost()==2,who+" successful first and different slot share price")
	# Exercise the real finish_wave transition, using a controlled drained
	# queue rather than pretending this fixture was a played-out victory.
	var keep:Array=b.tool_events.duplicate()
	var old_wave:int=b.wave
	b.enemies.clear()
	b.spawn_cursor=m.wave_queue().size()
	m.finish_wave()
	assertion(b.wave==old_wave+1 and b.tool_events==keep and m.active_skill_food_cost()==2,who+" real next-wave transition does not refresh discount")
	assertion(b.tools==keys_before,who+" casts do not swap slots")
	# Actual next start after legally declining the pending ordinary offers.
	for k in 8:
		if b.phase!="reward":break
		if not m.decline_balance_reward(str(m._offer_source)):break
	assertion(b.phase=="prep",who+" reached next real preparation")
	assertion(m.equip_tools(["radish_aid","whistle_focus"]) and m.equip_tools(["","whistle_focus"]) and m.equip_tools(["radish_aid","whistle_focus"]),who+" later prep swap unload reload")
	if not m.start_wave():assertion(false,who+" next wave start");return
	var next_before:Dictionary=Checkpoint.decode(m,b)
	assertion(not next_before.is_empty(),who+" next genuine checkpoint")
	# Failure is deliberately synthetic. Rollback must be the real implementation.
	b.food=3;g.hp=1
	assertion(m.use_tool("radish_aid",ward,g.id) and b.food==1,who+" next-wave cast still costs2")
	b.phase="defeat"
	if not m.retry_wave():assertion(false,who+" real retry refused");return
	b=m.state.battle
	assertion(b.food==next_before.food and b.tool_events==next_before.tool_events and b.report.commands==next_before.report.commands,who+" checkpoint reverts debits and use receipts together")
	assertion(m.active_skill_food_cost()==2,who+" later retry preserves consumed first discount")
	# Native checkpoints are captured before the card choice. A restored
	# reward is not a preparation phase; it must never allow equipment edits
	# that bypass an actual outstanding choice. Complete the restored choice
	# through the same business operation as the UI, then verify normal prep.
	assertion(b.phase==next_before.phase,who+" restores genuine prep/reward boundary")
	if b.phase=="reward":
		assertion(not m.equip_tools(["radish_aid",""]),who+" retry reward cannot skip choice by changing equipment")
		var prev_events:Array=b.tool_events.duplicate()
		for k in 8:
			if b.phase!="reward" or b.reward_queue.is_empty():break
			if not m.decline_balance_reward(str(b.reward_queue[0].source)):break
		assertion(b.tool_events==prev_events and m.active_skill_food_cost()==2,who+" choosing again does not refresh consumed discount")
	assertion(b.phase=="prep",who+" after restored choice reaches actual preparation")
	assertion(m.equip_tools(["radish_aid",""]) and m.equip_tools(["","whistle_focus"]) and m.equip_tools(["",""]),who+" retry prep editable including both empty")
	assertion(m.start_mission(false,str(c.id)),who+" complete new mission")
	assertion(m.active_skill_cast_count()==0 and m.active_skill_food_cost()==(1 if discount else 2),who+" whole restart initializes appropriate first price")
	# The opposite retry branch is also essential: W1 has no prior paid cast.
	# A failure rewinds its debit and first-use receipt together.
	b=m.state.battle
	if not m.equip_tools(["","radish_aid"]):
		assertion(false,who+" after restart equip");return
	if not m.place("bigmouth",slot):
		assertion(false,who+" after restart original pad legal");return
	var first_guard:Dictionary=b.guardians[-1]
	if not m.start_wave():
		assertion(false,who+" restarted first wave");return
	var first_before:Dictionary=Checkpoint.decode(m,b)
	assertion(not first_before.is_empty() and first_before.phase=="prep",who+" W1 genuine prep checkpoint")
	b.food=(1 if discount else 2)
	first_guard.hp=1
	assertion(m.use_tool("radish_aid",m.pad_position(first_guard.pad),first_guard.id) and b.food==0,who+" W1 real first cast")
	b.phase="defeat"
	if not m.retry_wave():
		assertion(false,who+" first-wave retry refused");return
	b=m.state.battle
	assertion(b.phase=="prep" and b.food==first_before.food and b.tool_events==first_before.tool_events and b.report.commands==first_before.report.commands,who+" W1 restores debit and empty receipt")
	assertion(m.active_skill_food_cost()==(1 if discount else 2) and m.equip_tools(["whistle_focus",""]),who+" W1 retry permits skill edit and original price")
func run()->void:
	var c:=SignedInput.read(self,"m11_skill_contract_probe")
	if c.is_empty() or DisplayServer.get_name()!="headless" or "--m11" not in OS.get_cmdline_user_args() or "--m11-skill-probe" not in OS.get_cmdline_user_args():quit(2);return
	for first in [true,false]:
		branch(c,first);await process_frame
	var out:=FileAccess.open(report_path,FileAccess.WRITE)
	if out==null:quit(2);return
	out.store_string(JSON.stringify({"scope":"controlled signed Godot battle model; synthetic coin-independent grain/wounds/terminal, not a natural win or player QA","id":c.id,"checks":log_rows,"failures":failures},"\t"))
	out.close()
	quit(0 if failures.is_empty() else 1)

