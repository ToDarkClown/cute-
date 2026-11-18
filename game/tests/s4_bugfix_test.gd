extends SceneTree
const Store=preload("res://scripts/garden_guard/save_store.gd")
var app: Node
var assertions=0
var failures=[]
var output=""
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func buttons(node: Node) -> Array:
	var result=[]
	if node is Button and not node.is_queued_for_deletion():result.append(node)
	for child in node.get_children():
		if not child.is_queued_for_deletion():result.append_array(buttons(child))
	return result
func press(title: String) -> Button:
	for btn in buttons(app.modal):
		if btn.text==title:btn.pressed.emit();return btn
	check(false,"missing action: "+title);return null
func capture(name: String) -> void:
	await process_frame;await process_frame
	root.get_texture().get_image().save_png(output+"/"+name+".png")
func run() -> void:
	var args=OS.get_cmdline_user_args();output=args[0].get_base_dir()+"/s4_bugfix_screenshots";DirAccess.make_dir_recursive_absolute(output)
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);app.set_process(false);app.preview=true
	app.model.state=app.model.fresh();app.model.state.settings.tutorial=false;app.new_mission(false,"L01")
	await process_frame
	# Real first-night combat and reward buttons, with no pre-unlocked progress.
	app.model.farm(0);app.model.place("bigmouth",0);app.model.place("bigmouth",1);app.model.place("healer",2)
	for wave in range(app.model.level().waves.size()):
		app.start_or_resume();check(app.model.state.battle.phase=="battle","wave starts from main action")
		var ticks=0
		while app.model.state.battle.phase=="battle" and ticks<10000:app.combat_step();ticks+=1
		check(ticks<10000,"wave terminates")
		while app.model.state.battle.phase=="reward":
			var b=app.model.state.battle;var selected=b.candidates[0];var spec=app.model.lookup(app.model.rules.forms,selected) if b.reward_kind=="form" else app.model.lookup(app.model.data.upgrades,selected)
			if selected=="field_rations":spec=app.model.lookup(app.model.rules.form_fallbacks,selected)
			await capture("wave_%d_reward" % wave)
			check(not buttons(app.modal).any(func(btn):return btn.text=="完成"),"reward cannot claim completion without selection")
			var old=press(spec.name);var state=JSON.stringify(app.model.state)
			old.pressed.emit();check(state==JSON.stringify(app.model.state),"double click cannot claim reward twice")
		if app.model.state.battle.phase=="prep":
			for i in range(app.model.state.battle.plots.size()):
				if app.model.mature(i):app.model.farm(i)
				if app.model.state.battle.plots[i]==-1:app.model.farm(i)
	check(app.model.state.battle.phase=="victory","first night reaches victory")
	check("L01" in app.model.state.profile.cleared,"victory unlock committed")
	check(Store.new().valid(app.model.state),"victory save valid")
	await capture("victory")
	app.close_modal();app.main_view.refresh();check(app.main_view.start.text=="下一关","dismissed victory keeps next-level action")
	app.main_view.start.pressed.emit();await capture("next_mission")
	check(app.s4_menu.pending_level=="L02","main action selects L02 rather than replaying L01")
	for btn in buttons(app.modal):
		if btn.text.ends_with("· 出征"):
			check(btn.get_parent() is Panel,"embark stays outside scrolling options")
			check(btn.get_global_rect().end.y<=720,"embark visible in viewport")
	press("不带补给 · 出征");await process_frame
	check(app.model.state.battle.level=="L02" and app.model.state.battle.phase=="prep","visible embark opens next mission preparation")
	app.model.farm(0);app.model.place("bigmouth",0);app.main_view.start.pressed.emit();check(app.model.state.battle.phase=="battle","next level starts from main button")
	# Verify all user-facing ordinary effects, including fractional percentages.
	var ascii=RegEx.new();ascii.compile("[A-Za-z_]")
	for upgrade in app.model.data.upgrades:
		var detail=app.s4_menu.reward_description(upgrade.id,"ordinary")
		check(detail!="本次出征有效。" and ascii.search(detail)==null,"Chinese effect: "+upgrade.id)
	check("10%" in app.s4_menu.reward_description("quick_leaf","ordinary"),"interval expressed as percent")
	for l in app.model.data.levels:
		if not l.id in app.model.state.profile.cleared:app.model.state.profile.cleared.append(l.id);app.model.unlock_clear(l.id)
	for id in ["L08","L09","C01","C03"]:
		app.new_mission(false,id);app.model.state.battle.phase="victory"
		check(app.next_level_id()==("L09" if id=="L08" else ""),"story/challenge next boundary "+id)
	app.s4_menu.pending_level="L09";app.s4_menu.pending_modifier="lean";app.s4_menu.pending_elite=true
	app.new_mission(false,"L02");check(app.model.state.battle.level=="L02" and app.model.state.battle.modifier=="" and not app.model.state.battle.elite,"stale mission options cannot block a different level")
	# Queue two rewards and replay an old signal while the next is open.
	var b=app.model.state.battle;b.after_rewards="prep";app.model.offer("bugfix_first");app.model.offer("bugfix_second");app.model.next_reward();app.show_reward()
	var old=press(app.model.lookup(app.model.data.upgrades,b.candidates[0]).name)
	var snapshot=JSON.stringify(b);old.pressed.emit();check(snapshot==JSON.stringify(b),"previous reward click cannot consume queued reward")
	var store=Store.new();store.folder="user://bugfix_roundtrip"
	check(store.save(app.model.state),"queued reward saves: "+store.error)
	var loaded=store.load_state();check(loaded!=null and loaded.battle.reward_queue==b.reward_queue,"queued reward survives restart")
	app.close_modal();app.s4_menu.encounter();await capture("queue_chinese");app.close_modal()
	app.model.state.settings.large_text=true;app.refresh_text_size();app.apply_mode();await process_frame
	app.main_view.cards[0].warp_mouse(Vector2(50,25));await create_timer(1.2).timeout
	await capture("tooltip_large_text")
	var fg=app.ui_theme.get_color("font_color","TooltipLabel");var bg=app.ui_theme.get_stylebox("panel","TooltipPanel").bg_color
	check((bg.srgb_to_linear().get_luminance()+.05)/(fg.srgb_to_linear().get_luminance()+.05)>7,"tooltip text contrast above 7:1")
	if "--keep-open" in args:
		app.model.state.battle.phase="victory";app.main_view.refresh();app.set_process(false)
	var report={"assertions":assertions,"failures":failures,"screenshots":output,"scope":"Real L01 combat through reward signals, dismissed victory, visible L02 embark/start, Chinese effects, duplicate clicks, queued reward disk roundtrip and tooltip rendering"}
	var file=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close();print(JSON.stringify(report))
	if not "--keep-open" in args:app.audio.stop_all();app.free();quit(0 if failures.is_empty() else 1)
