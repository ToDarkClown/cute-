extends "res://tests/s7_first_encounter_tutorial_test.gd"
## Fresh isolated review: only current missions. A second OS window is an empty
## focus target in the SAME test process, not another game or another app.
var sink: Window
var native := false
var passed: Array[String]=[]
func ck(ok:bool,message:String)->void:
	super.ck(ok,message)
	if ok:passed.append(message)

func focus_to_game(wanted: bool)->bool:
	if not native:
		if wanted:app.focused=true
		else:app.on_focus_exited()
		return true
	var target: Window=root if wanted else sink
	if not wanted:target.show()
	target.grab_focus()
	for attempt in 90:
		await process_frame
		if target.has_focus() and root.has_focus()==wanted and app.focused==wanted:
			return true
	return false

func clear_through(last: int)->void:
	var m:RefCounted=app.model
	for i in range(1,last+1):
		var stage:="G%03d"%i
		if stage not in m.state.profile.cleared:
			m.state.profile.cleared.append(stage);m.unlock_clear(stage)
	m.install_campaign_recruits(m.state.profile)

func labels(node: Node)->String:
	var lines: PackedStringArray=[]
	for item in node.find_children("*","Label",true,false):lines.append(item.text)
	return "\n".join(lines)

func check_copy()->void:
	var m:RefCounted=app.model
	clear_through(1);open("G002",1)
	ck(not m.tool_open("quiet_whistle"),"G002 before G018 clear: whistle genuinely locked")
	app.s4_menu.wave_details()
	var early:=labels(app.modal)
	ck(early.contains("医师离来路远些") and not early.contains("收声哨"),"G002 W2 real wave card advises spacing, no locked whistle")
	clear_through(41);open("G042",1)
	ck(m.tool_open("quiet_whistle"),"current expedition offers unlocked whistle")
	app.s4_menu.wave_details()
	var ordinary:=labels(app.modal)
	ck(ordinary.contains("救自己") and ordinary.contains("准备时可装备收声哨") and not ordinary.contains("诱饵") and not ordinary.contains("草墙"),"ordinary clover wave card: self-save, real counter, not equipped wording")
	app.close_modal()
	var group2:=VBoxContainer.new()
	app.root.add_child(group2)
	app.build_codex_content(group2)
	ck(not labels(group2).contains("诱饵和草墙"),"real atlas does not expose historical counter")
	ck(m.equip_tools(["quiet_whistle",""]),"equip unlocked whistle using campaign API")
	ck(m.Balance.codex_enemy_counter("shell_thrower","",m).contains("蓄力时用收声哨"),"equipped current skill gets actionable wind-up wording")
	group2.queue_free()

func background_pair(remove_one: bool)->void:
	var m:RefCounted=app.model
	var g=app.field_guide
	m.state.settings[Enemy.SETTING]=[]
	app.guide_flags={}
	open("G039",1);start("G039")
	var b:Dictionary=m.state.battle
	ck(not g.check_encounter() and g.encounters.restored,"initial foreground recovery exhausted before real spawn")
	ck(await focus_to_game(false),"actual focus leaves before spawn" if native else "headless focus leaves before spawn")
	if app.focused:return
	g.check_encounter()
	app.combat_step()
	var pair:PackedStringArray=[]
	for e in b.enemies:pair.append(Enemy.family(e))
	ck(pair.size()==2 and pair[0]!=pair[1],"authored G039 W2 produces two actual same-tick families")
	if pair.size()!=2:return
	if remove_one:
		b.enemies[0].hp=0 # deterministic death before return; second remains in route.
	app.combat_step()
	g.update_guide(.05)
	ck(not app.paused and not g.encounter_blocker.visible and m.state.settings[Enemy.SETTING].is_empty(),"background battle advances without showing, seizing input or recording 'seen'")
	var hidden_tick:int=b.tick
	ck(await focus_to_game(true),"real focus returns before display" if native else "headless focus returns before display")
	ck(g.check_encounter() and g.owns_encounter_pause() and b.tick==hidden_tick,"living arrivals pause before another simulation tick")
	sync_ui()
	var expected:Array=Array(pair)
	if remove_one:expected.pop_front()
	ck(g.encounters.pending.map(func(row):return row.key)==expected,"recovery uses actual living spawn order")
	for key in expected:
		sync_ui()
		if g.encounters.pending.is_empty():ck(false,"missing "+key);break
		ck(g.encounters.pending[0].key==key and g.encounter_blocker.visible,"visible row matches "+key)
		g.encounter_ok.pressed.emit()
	if remove_one:ck(not Enemy.acknowledged(m.state.settings,pair[0]),"unit gone before return not shown/acknowledged")
	ck(not app.paused and g.encounters.pending.is_empty() and m.state.settings[Enemy.SETTING].size()==expected.size(),"only acknowledged living entries consumed once")
	ck(not g.check_encounter(),"no repeated presentation on next frame")
	if native:sink.hide()

func behind_skill()->void:
	var m:RefCounted=app.model
	var g=app.field_guide
	m.state.profile.cleared.erase("G003")
	app.guide_flags={"new":true,"skill.equip":true}
	m.state.settings.s5_tutorials=["guide1.new","guide1.skill.manual","guide1.skill.equip"]
	m.state.settings[Enemy.SETTING]=[]
	Enemy.acknowledge(m.state.settings,"slime")
	open("G003",0);ck(m.equip_tools(["whistle_focus",""]),"G003 equip from normal skill API");start("G003")
	var b:Dictionary=m.state.battle
	g.check_encounter()
	ck(await focus_to_game(false),"G003 leaves foreground before training trigger")
	if app.focused:return
	for step in 180:
		g.check_encounter();app.combat_step()
		if b.phase!="battle" or app.paused or b.spawn_cursor>=2:break
	ck(not app.paused and not g.owns_skill_pause() and b.spawn_cursor>=2,"second spawn in background does not force training pause")
	ck(await focus_to_game(true),"G003 foreground restored")
	g.check_encounter();sync_ui()
	ck(g.owns_skill_pause() and not g.owns_encounter_pause(),"G003 missed second-spawn exercise has priority on return")
	g.finish_skill_practice(false)
	ck(g.check_encounter() and g.owns_encounter_pause(),"living first-armadillo card follows skill tutorial")
	sync_ui();g.encounter_ok.pressed.emit()
	ck(Enemy.acknowledged(m.state.settings,"armadillo") and not app.paused,"G003 returns to play")
	if native:sink.hide()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:quit(2);return
	screenshot_dir=args[0].get_base_dir()
	native=DisplayServer.get_name()!="headless"
	app=Scene.instantiate()
	app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	root.add_child(app)
	for _i in 12:await process_frame
	app.set_process(false);app.preview=false
	app.model.state.settings.tutorial=true
	if native:
		sink=Window.new()
		sink.visible=false;sink.force_native=true;sink.title="首遇复验 · 临时焦点窗口";sink.size=Vector2i(240,125)
		root.add_child(sink)
		ck(await focus_to_game(true),"native test owns its own game window")
	check_copy()
	await background_pair(false);await background_pair(true)
	await behind_skill()
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"native_focus":native,"passed":passed,"failures":failures},"  "));f.close()
	if native:sink.queue_free()
	app.queue_free();await process_frame
	quit(0 if failures.is_empty() else 1)
