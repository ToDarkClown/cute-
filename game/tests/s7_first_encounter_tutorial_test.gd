extends SceneTree
const Scene=preload("res://scenes/garden_guard/app.tscn")
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Enemy=preload("res://scripts/garden_guard/s7_enemy_encounter_guide.gd")
const Mode=preload("res://scripts/garden_guard/s7_mechanic_guide.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding:Array,_window:Window)->void:pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported()->bool:return false

var app
var checks:=0
var failures:Array[String]=[]
var screenshot_dir: String
func _initialize()->void:run.call_deferred()
func ck(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures.append(message);print("FAIL ",message)
func snap(key:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(screenshot_dir.path_join(key+".png"))==OK,"native screenshot "+key)

func open(id:String,wave:int)->void:
	app.close_modal()
	app.new_mission(false,id)
	var b:Dictionary=app.model.state.battle
	b.wave=wave;b.grown_waves=range(wave)
	app.main_view.refresh()
	app.clear_notice();app.focused=true
	app.field_guide.update_guide(.05)
	ck(b.level==id and b.phase=="prep","real campaign entry "+id)

func start(id:String)->void:
	var m:RefCounted=app.model
	if m.mature(0):m.farm(0)
	var pad:=0
	if not m.GrainPads.sealed(m.state.battle).is_empty():
		for i in m.map_data().pads.size():
			if not i in m.GrainPads.sealed(m.state.battle):pad=i;break
	ck(m.place("bigmouth",pad),"normal placement "+id)
	app.main_view.refresh()
	app.main_view.start.pressed.emit()
	ck(m.state.battle.phase=="battle" and not app.paused,"green button starts "+id)

func sync_ui()->void:
	app.main_view.sync_actors()
	app.field_guide.update_guide(.05)

func save_contract()->void:
	var m:=Model.new()
	var store:=Store.new()
	var old:=m.state.duplicate(true)
	old.settings.erase(Enemy.SETTING)
	old.settings.erase(Mode.SETTING)
	old.settings.seen_enemies=["sprout_slime"]
	ck(store.valid(old),"old schedule-only save accepted: "+store.error)
	ck(not Enemy.acknowledged(old.settings,"sprout_slime"),"old pre-scheduled seen flag does not acknowledge")
	ck(not Mode.acknowledged(old.settings,"mechanic.grain_pads"),"old settings do not pre-complete mechanisms")
	ck(Enemy.family({"actor":"slimelet"})=="sprout_slime","child shares explicitly explained parent")
	ck(Enemy.family({"actor":"roller","boss":{"id":"furrow_ram"}})=="boss.furrow_ram","boss differs from ordinary roller")
	ck(Enemy.family({"actor":"slime","throw_damage":7})=="shell_thrower","legacy real throw skill covered")
	ck(Enemy.family({"actor":"missing"})=="","no invented unit")
	var valid:=old.duplicate(true)
	ck(Enemy.acknowledge(valid.settings,"slime"),"accepted explicit family")
	ck(not Enemy.acknowledge(valid.settings,"slime"),"no duplicate family")
	ck(Mode.acknowledge(valid.settings,"mechanic.frontline"),"accepted explicit prep hint")
	ck(store.valid(valid),"updated settings validate: "+store.error)
	store.folder="user://phase3_encounter_roundtrip"
	ck(store.save(old),"write actual legacy fixture without new keys: "+store.error)
	var legacy: Variant=store.load_state()
	ck(legacy is Dictionary and not Enemy.acknowledged(legacy.settings,"sprout_slime"),"legacy disk read preserves old discovery semantics")
	if legacy is Dictionary:valid.save_sequence=legacy.save_sequence
	ck(store.save(valid),"actual confirmed keys save: "+store.error)
	var roundtrip: Variant=store.load_state()
	ck(roundtrip is Dictionary and Enemy.acknowledged(roundtrip.settings,"slime") and Mode.acknowledged(roundtrip.settings,"mechanic.frontline"),"both ledgers survive actual disk reload")
	ck(roundtrip is Dictionary and legacy is Dictionary and roundtrip.profile.coins==legacy.profile.coins and roundtrip.battle==legacy.battle,"ledger disk round-trip leaves balance and battle intact")
	var bogus:=valid.duplicate(true);bogus.settings[Enemy.SETTING].append("encounter1.dragon")
	ck(not store.valid(bogus),"unknown encounter key rejected")
	bogus=valid.duplicate(true);bogus.settings[Mode.SETTING].append("mechanic1.mechanic.frontline")
	ck(not store.valid(bogus),"duplicate mechanic key rejected")

func mode_samples()->void:
	var cases: Dictionary={"G010":[0,"mechanic.frontline"],"G017":[0,"mechanic.grain_pads"],
		"G018":[1,"mechanic.route_turn"],"G037":[1,"mechanic.escort"],
		"G048":[4,"mechanic.paired_telegraph"],"G051":[1,"mechanic.counterraid"],"G101":[0,"mechanic.auto_sluice"]}
	app.guide_flags={}
	for id in cases:
		open(id,cases[id][0])
		var g=app.field_guide
		app.paused=false
		g.update_guide(.1)
		ck(g.current==cases[id][1],"prep guidance "+id+" got "+g.current)
		ck(g.visible and g.anchor.has_area() and not app.paused,"real visible target without pausing "+id)
		ck(not Mode.acknowledged(app.model.state.settings,cases[id][1]),"not written merely from shown "+id)
		if id in ["G017","G051","G101"]:await snap(id+"_mode_real")
		g.close_button.pressed.emit()
		g.update_guide(.05)
		ck(Mode.acknowledged(app.model.state.settings,cases[id][1]) and g.current!=cases[id][1],"explicit one-time close "+id)
		ck(not app.paused,"never changes pause "+id)

func measured_encounters()->void:
	var m:RefCounted=app.model
	var g=app.field_guide
	app.guide_flags={}
	m.state.settings[Enemy.SETTING]=[]
	open("G001",0)
	start("G001")
	var b:Dictionary=m.state.battle
	ck(not g.owns_encounter_pause() and b.enemies.is_empty(),"no pause just because in authored spawn queue")
	ck(not app.combat_step() and g.owns_encounter_pause() and app.paused and b.enemies.size()==1,"first real slime stops clock")
	sync_ui()
	ck(g.encounter_blocker.visible and g.encounter_anchor.has_area(),"live first slime has visible tutorial")
	ck(not Enemy.acknowledged(m.state.settings,"slime"),"no write before continue")
	app.main_view.start.pressed.emit()
	ck(app.paused,"generic start/continue cannot steal lesson pause")
	await snap("G001_first_slime")
	g.encounter_ok.pressed.emit()
	ck(not app.paused and not g.owns_encounter_pause() and Enemy.acknowledged(m.state.settings,"slime"),"continue writes once and resumes owned pause")
	# Seen family at next real spawn does not block; retry keeps the setting.
	var reached:=false
	for _i in 171:
		if b.phase!="battle":break
		app.combat_step()
		if b.spawn_cursor>=2:reached=true;break
	ck(reached and not g.owns_encounter_pause(),"second slime never re-teaches")
	open("G001",0);start("G001")
	app.combat_step()
	ck(not g.owns_encounter_pause(),"restart/retry keeps completed introduction")
	# G039 W2 ships a rabbit and slime on the same actual first tick.
	m.state.settings[Enemy.SETTING]=[]
	open("G039",1);start("G039")
	b=m.state.battle
	app.speed=3.0
	ck(not app.combat_step() and g.owns_encounter_pause(),"3x same real spawn tick raises one lesson sequence")
	ck(g.encounters.pending.size()==2,"simultaneous actual families queued together")
	var tick:int=b.tick
	ck(not app.combat_step() and b.tick==tick,"even direct extra 3x step cannot advance owned lesson pause")
	sync_ui();await snap("G039_two_families")
	g.encounter_ok.pressed.emit();sync_ui()
	ck(app.paused and b.tick==tick and g.encounters.pending.size()==1,"continue does not wake up between cards")
	g.encounter_ok.pressed.emit()
	ck(not app.paused and g.encounters.pending.is_empty() and m.state.settings[Enemy.SETTING].size()==2,"exactly two acknowledged")
	# Restoring an in-progress wave uses living enemies, not scheduled entries.
	m.state.settings[Enemy.SETTING]=[]
	g.encounters.battle={}
	app.paused=true
	ck(not g.check_encounter() and app.paused,"manual pause isn't taken over or woken")
	app.paused=false
	app.modal_open=true
	ck(not g.check_encounter() and not app.paused,"another modal retains its own input")
	app.modal_open=false
	ck(g.check_encounter(),"live current enemies can still be taught on legacy resume")
	ck(not Enemy.acknowledged(m.state.settings,g.encounters.pending[0].key),"unacknowledged record stays unwritten")
	m.state.settings.tutorial=false
	g.check_encounter();g.update_guide(.05)
	ck(not app.paused and not g.owns_encounter_pause() and not g.encounter_blocker.visible,"turning off guidance releases only its own presentation")
	m.state.settings.tutorial=true

func skill_priority()->void:
	var m:RefCounted=app.model
	var g=app.field_guide
	m.state.profile.cleared.erase("G003")
	app.guide_flags={"new":true,"skill.equip":true}
	m.state.settings.s5_tutorials=["guide1.new","guide1.skill.manual","guide1.skill.equip"]
	m.state.settings[Enemy.SETTING]=[]
	Enemy.acknowledge(m.state.settings,"slime")
	open("G003",0)
	ck(m.equip_tools(["whistle_focus",""]),"G003 uses equipped skill")
	start("G003")
	var b:Dictionary=m.state.battle
	var n:=0
	while b.phase=="battle" and not app.paused and n<180:
		app.combat_step();n+=1
	sync_ui()
	ck(g.owns_skill_pause() and not g.owns_encounter_pause(),"actual second spawn gives G003 course priority")
	ck(g.encounters.pending.size()==1 and g.encounters.pending[0].key=="armadillo","same tick first enemy kept for after practice")
	g.finish_skill_practice(false)
	ck(g.check_encounter() and g.owns_encounter_pause() and not g.owns_skill_pause(),"queued enemy only opens after pause hand-off")
	sync_ui();await snap("G003_after_skill_handoff")
	g.encounter_ok.pressed.emit()
	ck(not app.paused and Enemy.acknowledged(m.state.settings,"armadillo"),"end of encounter releases battle successfully")

func boss_first()->void:
	var g=app.field_guide
	var m:RefCounted=app.model
	app.guide_flags={}
	m.state.settings[Enemy.SETTING]=[]
	for key in Enemy.COPY:Enemy.acknowledge(m.state.settings,key)
	open("G050",2);start("G050")
	var b:Dictionary=m.state.battle
	for _i in 180:
		if b.phase!="battle" or app.paused:break
		app.combat_step()
	ck(g.owns_encounter_pause() and b.enemies.any(func(e):return e.has("boss")),"only actual iron shell boss produces its introduction")
	ck(not g.encounters.pending.is_empty() and g.encounters.pending[0].key=="boss.iron_shell","base and boss are independent")
	sync_ui()
	ck(g.encounter_blocker.visible and g.encounter_copy.text.contains("大嘴能稳稳拦住"),"first boss explains correct hold, not breakthrough")
	ck(g.encounter_art.texture.resource_path.ends_with("/g050/idle.png"),"boss prompt uses the regional art not base-family art")
	await snap("G050_boss_ability")
	g.encounter_ok.pressed.emit()
	ck(Enemy.acknowledged(m.state.settings,"boss.iron_shell") and not app.paused,"actual boss lesson marked and releases")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:quit(2);return
	screenshot_dir=args[0].get_base_dir()
	save_contract()
	app=Scene.instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	for _i in 10:await process_frame
	app.set_process(false)
	app.preview=false
	app.focused=true
	if DisplayServer.get_name()!="headless":
		root.size=Vector2i(960,540)
	var m:RefCounted=app.model
	m.state.settings.tutorial=true;m.state.settings.large_text=true;m.state.settings.reduced_motion=true
	app.refresh_text_size()
	for i in range(1,101):
		var id:="G%03d"%i
		if not id in m.state.profile.cleared:
			m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	if not "--boss-only" in args:
		await mode_samples()
		await measured_encounters()
		await skill_priority()
	await boss_first()
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures},"  "));f.close()
	app.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
