extends SceneTree
## Controlled (no wallet progression assertions): exercise the exact independent
## actual-born diagnostic through production G003 W1, with ordinary app coach hook.
const Factory=preload("res://scripts/garden_guard/m14/factory.gd")
const InputCourse=preload("res://tests/m16r_course_input.gd")
var mock_coach:Array=[]
func _initialize()->void:call_deferred("run")
func notice_birth(b:Dictionary,e:Dictionary)->void:
	mock_coach.append([b.tick,e.id])
func seed(m,gid:String)->bool:
	# Controlled prerequisite unlocking only; no resource/HP injection.
	for old in m.campaign.predecessors(gid):
		if old not in m.state.profile.cleared:m.state.profile.cleared.append(old)
		m.unlock_clear(old)
	return true
func run()->void:
	if "--test-user" not in OS.get_cmdline_user_args():quit(2);return
	Engine.set_meta("garden_guard_player",true)
	var m=Factory.build("G003",seed)
	if m==null:printerr(Factory.last_error);quit(3);return
	var theme=load("res://scripts/garden_guard/m14/generated/core/m12_theme.gd")
	var book=load("res://scripts/garden_guard/m14/generated/core/campaign_codex/catalog.gd").new()
	book.bind_m11(m)
	var row:Dictionary=theme.entry("G003")
	var info:Dictionary=book.campaign_index.levels.G003
	if row.wave_names.size()!=4 or not row.intro.contains("四波") or info.waves.size()!=4:
		printerr("G003 theme or handbook still uses the previous course");quit(6);return
	for actor in ["slime","armadillo"]:
		if info.by_actor[actor]!=[1,2,3,4]:
			printerr("G003 handbook mismatch: "+actor);quit(7);return
	if info.waves[3]!={"slime":5,"armadillo":2}:
		printerr("G003 final wave mismatch");quit(8);return
	var b:Dictionary=m.state.battle
	for cell in [53,71]:
		var pad:int=m.m1_layout().cell_to_pad.get(cell,-1)
		if pad<0 or not m.place("bigmouth",pad):printerr("Controlled normal purchase failed "+str(cell));quit(4);return
	var records:Dictionary={}
	m.combat._m10_metrics=InputCourse.Births.new(records)
	m.combat._m10_probe_requested=true
	var n:int=m.wave_queue().size()
	if not m.start_wave():printerr("controlled start failed");quit(5);return
	for i in 2600:
		if b.phase!="battle":break
		m.combat.spawn_observer=notice_birth
		m.tick()
		m.combat.spawn_observer=Callable()
	var out:Dictionary=m.combat.m10_spacing_report()
	var seen:Dictionary=records.get("1",{}).get("seen",{})
	var ok:bool=n==5 and seen.size()==5 and mock_coach.size()==5 and out.get("defects",[]).is_empty() and out.raw_successful_births.get("1",{}).size()==5
	print(JSON.stringify({"passed":ok,"scope":"controlled actual G003 first-wave production births with per-tick transient tutorial observer, not proof of fresh profile","born":records,"temporary_coach_births":mock_coach,"diagnostic":out,"queue_size":n,"phase":b.phase}))
	quit(0 if ok else 1)
