extends SceneTree
var failures: Array = []
var assertions = 0
func check(value: bool, text: String) -> void:
	assertions += 1
	if not value: failures.append(text); push_error(text)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	await process_frame
	root.visible = true
	app.model.state=app.model.fresh(); app.model.start_mission()
	app.model.farm(0); app.model.place("bigmouth",0); app.model.place("healer",2)
	check(app.model.start_wave(),"production battle starts")
	for i in range(240): app.model.tick()
	var snapshot=JSON.stringify(app.model.state.battle,"",true,true)
	app.on_focus_exited()
	check(app.paused,"main focus loss pauses controller")
	app.focused=true
	check(app.paused,"regaining focus does not resume")
	app.switch_mode("desktop")
	check(app.model.state.mode=="desktop" and app.paused,"desktop mode freezes battle")
	check(JSON.stringify(app.model.state.battle,"",true,true)==snapshot,"switch preserves complete battle snapshot")
	app.model.camp_farm()
	app.focused=false
	app._process(1.0)
	check(app.model.state.camp.remaining<180,"desktop focus loss keeps crop active")
	check(JSON.stringify(app.model.state.battle,"",true,true)==snapshot,"desktop clock never advances main battle")
	var remaining=app.model.state.camp.remaining
	root.mode=Window.MODE_MINIMIZED
	app._process(.2)
	check(app.model.state.camp.remaining==remaining,"real minimized window freezes desktop clock")
	root.mode=Window.MODE_WINDOWED
	app._process(.2)
	check(app.model.state.camp.remaining<remaining,"restored window resumes desktop clock")
	remaining=app.model.state.camp.remaining
	app._process(3.0)
	check(app.model.state.camp.remaining==remaining,"suspend-sized frame discarded")
	app.switch_mode("main")
	check(app.paused and JSON.stringify(app.model.state.battle,"",true,true)==snapshot,"return requires explicit continue and retains all entities")
	app.start_or_resume()
	check(not app.paused,"explicit continue resumes")
	app.focused=true; app._process(.05)
	check(app.model.state.battle.tick>240,"resumed controller advances fixed ticks")
	app.open_settings(); check(app.paused and app.modal_open,"settings pauses main battle")
	app.close_modal()
	app.model.state.battle.phase="reward"; app.model.state.battle.wave=1; app.model.state.battle.candidates=["bite","herbs","food_bonus"]
	app.show_reward(); check(app.modal.get_child_count()>0,"reward view builds")
	app.close_modal(); app.model.state.battle.phase="victory"; app.show_result(); check(app.modal_open,"victory view builds")
	app.close_modal(); app.model.state.battle.phase="defeat"; app.show_result(); check(app.modal_open,"defeat view builds")
	app.close_modal(); app.switch_mode("desktop"); app.open_settings(); check(app.modal_open,"desktop settings builds")
	app.close_modal()
	app.model.state=app.model.fresh();app.model.state.profile.unlocked=["bigmouth","healer","longneck","fog"];app.model.state.profile.crops=["daikon","leafy","edamame"];app.model.state.profile.third_plot=true
	for l in app.model.data.levels:app.model.state.profile.cleared.append(l.id);app.model.unlock_clear(l.id)
	app.switch_mode("main")
	for id in ["L01","L04","L09"]:
		app.new_mission(false,id)
		check(app.main_view.cards.size()==4 and app.main_view.plot_buttons.size()==3,"all four cards and three plots render "+id)
		check(app.model.map_data().pads.size()==(4 if id=="L01" else 6),"active map pads "+id)
	app.show_levels();check(app.modal_open,"nine-level selection opens")
	app.close_modal();app.choose_seed(1,false);check(app.modal_open,"main crop selection opens")
	app.close_modal();app.model.state.battle.phase="victory";app.model.state.battle.wave=7;app.show_result();check(app.modal_open,"full ending opens")
	await process_frame
	for child in app.modal.get_child(1).get_children():
		if child is Label and child.autowrap_mode!=TextServer.AUTOWRAP_OFF:check(child.size.x<=692,"long ending text fits modal width")
	app.close_modal();app.switch_mode("desktop");app.camp_customization();check(app.modal_open,"all guardian and decor choices open")
	app.close_modal()
	for actor in ["bigmouth","healer","longneck","fog"]:
		app.model.state.camp.guardian=actor;app.desktop_view.refresh();app.model.state.camp.raid_elapsed=3.2;app.desktop_view._process(.05)
		check(app.desktop_view.guard.actor==actor,"desktop duty actor visible "+actor)
		check(app.desktop_view.guard.current_pose==("heal" if actor=="healer" else "aura" if actor=="fog" else "attack"),"desktop duty action "+actor)
	for i in range(1,9):
		app.model.state.camp.decor="camp_decor_%02d" % i;app.desktop_view.refresh();check(app.desktop_view.decor.visible and app.desktop_view.decor.texture!=null,"decor appears "+str(i))
	app.audio.stop_all()
	await create_timer(.15).timeout
	var report={"assertions":assertions,"failures":failures,"scope":"production AppController, views and mode/focus event routing; real Windows input is recorded separately"}
	var args=OS.get_cmdline_user_args()
	if "--report" in args:
		var file=FileAccess.open(args[args.find("--report")+1],FileAccess.WRITE); file.store_string(JSON.stringify(report,"\t")); file.close()
	print(JSON.stringify(report))
	app.free()
	quit(0 if failures.is_empty() else 1)
