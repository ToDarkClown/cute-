extends SceneTree
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Rule := preload("res://scripts/garden_guard/s7_counterraid.gd")
const EnemyLesson := preload("res://scripts/garden_guard/s7_enemy_encounter_guide.gd")
const MechanicLesson := preload("res://scripts/garden_guard/s7_mechanic_guide.gd")
var visible_run:=false
var results:Array=[]
var app:Node
var assertions:=0
var failures:Array=[]
var evidence:Dictionary={}
var path: String
func _initialize() -> void: run.call_deferred()
func ck(ok:bool,msg:String) -> void:
	assertions+=1
	if not ok:
		failures.append(msg)
		push_error(msg)
func frames(n:int) -> void:
	for _i in n: await process_frame

func enter(id: String) -> bool:
	app.close_modal()
	var level_plaque: Button = app.main_view.find_child("LevelPlaque",true,false)
	level_plaque.pressed.emit()
	await frames(3)
	if not preload("res://tests/s7_range_picker_driver.gd").select_for(app,id):
		return false
	await frames(3)
	var card := app.modal.find_child("CampaignLevel_"+id,true,false) as Button
	if card == null or card.disabled:
		return false
	card.pressed.emit()
	await frames(3)
	for i in 3:
		if app.model.state.battle.level == id:
			break
		var yes := app.modal.find_child("RestartConfirm",true,false) as Button
		if yes == null:
			for raw in app.modal_actions.find_children("*","Button",true,false):
				if raw.text in ["进入布阵","确认","继续出征"]:
					yes = raw
		if yes == null:
			break
		yes.pressed.emit()
		await frames(3)
	app.close_modal()
	await frames(4)
	return app.model.state.battle.level == id



func frame(label:String)->void:
	if not visible_run:return
	app.refresh_active_views();app.main_view.sync_actors()
	await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,"native screenshot "+label)

const LINEUPS := {
	"G032":[["longneck",6],["bigmouth",7],["longneck",9],["bigmouth",3],["healer",11],["longneck",2],["bigmouth",1]],
	"G064":[["mushroom",3],["bigmouth",4],["healer",8],["mushroom",11],["longneck",7],["longneck",4],["bigmouth",8],["healer",11],["longneck",10],["bigmouth",5],["healer",7]],
	"G104":[["mushroom",11],["bigmouth",3],["healer",9],["mushroom",9],["longneck",7],["longneck",3],["bigmouth",10],["healer",7],["mushroom",4],["longneck",2]],
	"G270":[["mushroom",5],["bigmouth",8],["healer",6],["healer",9],["longneck",7],["mushroom",4],["bigmouth",9],["longneck",6],["bigmouth",3],["longneck",2]],
	"G129":[["mushroom",10],["bigmouth",4],["healer",8],["mushroom",7],["bigmouth",11],["longneck",8],["healer",11],["longneck",3],["mushroom",5],["bigmouth",0]],
}
func prep(m,b)->void:
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]<0:m.farm(i)
	for pair in LINEUPS[b.level]:
		m.place(pair[0],pair[1])

func test_case(id:String,side:String)->void:
	var m=app.model
	var previous: String="G%03d"%(int(id.substr(1))-1)
	if not await enter(previous):
		ck(false,"actual prior stage "+previous);return
	if not await enter(id):
		ck(false,"actual campaign enter "+id);return
	var b:Dictionary=m.state.battle
	var sample:=id+"_"+side
	ck(b.has("counterraid_choice"),sample+" native marker, not editor override")
	if not b.has("counterraid_choice"):return
	var at:=Rule.wave_index(b)
	var selected:=Rule.target(b,side);var left:=Rule.target(b,Rule.other(side))
	var choice_done:=false;var issued:=false
	var spawned:Array=[]
	var expected:Array=[]
	var history:Array=[]
	var impact_cues:Dictionary={}
	var r:Dictionary={"id":id,"side":side,"rev":b.balance_level.content_revision,"type":selected.enemy,"left":left.enemy}
	for i in 20000:
		b=m.state.battle
		match b.phase:
			"prep":
				prep(m,b)
				if b.wave==at and not issued:
					issued=true
					app.refresh_active_views();app.focused=true
					var ui=app.main_view.raid_overlay
					ck(is_instance_valid(ui) and ui.north.visible and ui.south.visible,sample+" both actual target cards")
					ck(Rule.tutorial_event(b).is_empty(),sample+" revisit, not another beginner prompt")
					if selected.has("partner") or left.has("partner"):
						ck("果壳投手" in str(ui.north.tooltip_text) and "烤栗鼠" in str(ui.north.tooltip_text) and "鼹鼠" in str(ui.south.tooltip_text),sample+" real menu identifies all three threats")
					var raw:Array=m.wave_queue()
					var regulars: Array=raw.filter(func(row): return row.get("counterraid_group","")=="")
					var count_before:int=raw.size()
					var coins:int=m.state.profile.coins;var food:int=b.food
					if visible_run and (id=="G064" or side=="north"):
						await create_timer(.60).timeout
						await frame(sample+"_01-choice")
						if id=="G064" and side=="north":
							var normal_size:=root.size
							root.size=Vector2i(960,540)
							await frames(5)
							ck(root.size==Vector2i(960,540) and ui.paper.get_global_rect().encloses(ui.north.get_global_rect()) and ui.paper.get_global_rect().encloses(ui.south.get_global_rect()),"G064 official 960x540 choice remains fully inside dispatch note")
							await frame(sample+"_01b-small-choice")
							root.size=normal_size
							await frames(4)
					(ui.north if side=="north" else ui.south).pressed.emit()
					b=m.state.battle
					ck(b.get("counterraid_order","")==side and b.counterraid_choice=="" and m.wave_queue()==raw,sample+" dispatch authentic, no edits before arrival")
					if not b.has("counterraid_order"):break
					var underway=app.store.load_state()
					ck(underway is Dictionary and underway.battle.get("counterraid_order")==side,sample+" committed in-flight reload")
					ui.set_process(false);ui._process(3.2);ui.set_process(false)
					b=m.state.battle
					choice_done=b.counterraid_choice==side and not b.has("counterraid_order")
					ck(choice_done,sample+" arrival committed")
					if not choice_done:break
					var adjusted:Array=m.wave_queue()
					ck(adjusted==raw.filter(func(row):return row.get("counterraid_group","")!=side) and adjusted.size()==count_before-2,sample+" removes exactly the dispatched target IDs")
					ck(regulars==adjusted.filter(func(row):return row.get("counterraid_group","")==""),sample+" ordinary rows byte-equal after both alternatives")
					ck(adjusted.filter(func(row):return row.get("counterraid_group","")==left.id).size()==2,sample+" two surviving tagged reinforcements")
					ck(not Rule.choose(m,side) and not Rule.arrive(m) and m.state.profile.coins==coins and b.food==food,sample+" idempotent, no resources or bonuses")
					var arrived=app.store.load_state()
					ck(arrived is Dictionary and arrived.battle.get("counterraid_choice")==side,sample+" committed result reload")
					expected=adjusted.map(func(row):return [row.at_tick,row.lane,row.enemy])
					app.main_view.forecast.pressed.emit()
					var label=app.modal.find_child("CounterRaidForecast",true,false)
					ck(label!=null and (selected.name+"已拆") in label.text and left.name in label.text,sample+" actual forecast matches chosen road")
					if visible_run and (id=="G064" or side=="north"):await frame(sample+"_02-resolved")
					app.close_modal()
				var q:Array=m.wave_queue();history.append(q.size())
				app.close_modal();app.focused=true;app.main_view.refresh();app.main_view.start.pressed.emit();app.paused=true
				ck(m.state.battle.phase=="battle",sample+" launch actual wave "+str(b.wave+1))
				if m.state.battle.phase!="battle":break
			"battle":
				var tick_wave:int=b.wave;var cursor:int=b.spawn_cursor
				m.tick()
				if tick_wave==at:
					for event in m.events:
						var kind:=str(event.get("kind",""))
						if kind=="enemy_skill_cue" and event.get("effect","")=="burrow":
							kind="burrow_"+str(event.get("phase",""))
						if kind in ["s5_throw_hit","ember_impact","burrow_flight","burrow_cast"]:
							impact_cues[kind]=int(impact_cues.get(kind,0))+1
					for k in range(cursor,b.spawn_cursor):
						var row=m.combat.queue_cache[k]
						spawned.append([row.at_tick,row.lane,row.enemy])
			"reward":
				if b.reward_queue.is_empty():break
				m.decline_balance_reward(b.reward_queue[0].source)
			_:break
	b=m.state.battle
	r.merge({"target_wave_real_cues":impact_cues,"phase":b.phase,"hp":b.hp,"leaks":b.leaks,"waves":history,"spawned":spawned,"expected":expected,"guards":b.guardians.map(func(g):return [g.actor,g.pad,g.hp])})
	results.append(r)
	ck(choice_done and not spawned.is_empty() and spawned==expected,sample+" all real spawns match only selected clipping")
	ck(b.phase=="victory",sample+" full real victory; "+str(r))

func verify_archives()->void:
	var m=app.model
	var g32_old:Dictionary=m.campaign.base_level("G032",3)
	var g32_live:Dictionary=m.campaign.base_level("G032")
	var g32_pilot:Dictionary=m.campaign.base_level("G032",4)
	var g51:Dictionary=m.campaign.base_level("G051")
	var g50:Dictionary=m.campaign.base_level("G050")
	ck(g32_old.waves==g32_live.waves and not g32_live.has("counterraid"),"fresh G032 restores byte-equivalent regular combat rows")
	ck(not g50.has("counterraid") and g50.get("mechanics",{}).has("boss"),"G050 retains boss with no counterraid")
	ck(m.Campaign.validate(g51).is_empty(),"G051 authored configuration passes campaign validation")
	var bad:=g51.duplicate(true)
	bad.waves[1].spawns[4].counterraid_group="south"
	ck(not m.Campaign.validate(bad).is_empty(),"orphan/mismatched extra tag rejected")
	ck(await enter("G032") and not m.state.battle.has("counterraid_choice") and m.state.battle.balance_level.content_revision==5,"new live G032 through picker stays ordinary")
	await enter("G049")
	m.campaign.overrides["G032"]=g32_pilot
	ck(await enter("G032"),"archive fixture enters G032 r4")
	m.campaign.overrides.erase("G032")
	# Reconstruct a legacy marker on an isolated archive replay: r4 originally
	# authored its marker at mission start, before the new official map existed.
	var b:Dictionary=m.state.battle
	b.counterraid_choice=""
	var stopped:=false
	for _i in 4000:
		b=m.state.battle
		if b.wave==1 and b.phase=="prep":
			stopped=true;break
		if b.phase=="prep":
			prep(m,b)
			if not m.start_wave():break
		elif b.phase=="battle":m.tick()
		elif b.phase=="reward" and not b.reward_queue.is_empty():m.decline_balance_reward(b.reward_queue[0].source)
		else:break
	ck(stopped and b.balance_level.content_revision==4,"old G032 wave one really held")
	if not stopped:return
	ck(Rule.tutorial_event(b).is_empty() and Rule.choose(m,"north"),"legacy G032 dispatch usable without first-exposure tutorial")
	var saved=app.store.load_state()
	ck(saved is Dictionary and saved.battle.get("counterraid_order")=="north" and saved.battle.balance_level.content_revision==4,"old G032 in-flight persists under live r5")
	ck(Rule.arrive(m) and m.wave_queue().size()==8,"old G032 fallback matches old rule without tags")
	var saved_done=app.store.load_state()
	ck(saved_done is Dictionary and saved_done.battle.get("counterraid_choice")=="north" and saved_done.battle.balance_level.content_revision==4,"old G032 resolved persists under live r5")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	path=args[0].get_base_dir();visible_run=DisplayServer.get_name()!="headless"
	app=AppScene.instantiate();root.add_child(app);await frames(3)
	if app.get_script()==null or not is_instance_valid(app.main_view):
		push_error("source mirror could not initialize app");quit(2);return
	app.set_process(false);app.paused=true
	for i in range(1,270 if "--release-sample" in args else 130):
		var id:="G%03d"%i
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id);app.model.unlock_clear(id)
	app.model.install_campaign_recruits(app.model.state.profile)
	# This fixture models an established replay profile, keeping tutorial on and
	# recording only the already-read entries rather than disabling the feature.
	var cfg:Dictionary=app.model.state.settings
	for key: String in EnemyLesson.COPY:EnemyLesson.acknowledge(cfg,key)
	for key: String in EnemyLesson.BOSS_COPY:EnemyLesson.acknowledge(cfg,"boss."+key)
	for key: String in MechanicLesson.KEYS:MechanicLesson.acknowledge(cfg,key)
	ck(cfg.get("tutorial",true),"ordinary tutorial setting remains enabled")
	if "--release-sample" in args:await verify_archives()
	var scope: Array=["G064","G270"] if "--release-sample" in args else (["G064"] if "--g064" in args else ["G064","G104","G129"])
	for id in scope:
		for side in ["north","south"]:await test_case(id,side)
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":assertions,"failures":failures,"cases":results},"  "));file.close()
	app.queue_free();await frames(2);quit(0 if failures.is_empty() else 1)
