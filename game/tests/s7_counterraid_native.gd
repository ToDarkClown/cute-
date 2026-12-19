extends SceneTree
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Rule := preload("res://scripts/garden_guard/s7_counterraid.gd")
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

func prep(m,b)->void:
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]<0:m.farm(i)
	var lineup: Array=[["mushroom",3],["bigmouth",11],["healer",4],["longneck",4],["bigmouth",4],["longneck",10],["bigmouth",1],["healer",8],["mushroom",7],["longneck",0],["bigmouth",9]]
	if b.level=="G032":lineup=[["longneck",6],["bigmouth",7],["longneck",9],["bigmouth",3],["healer",11],["longneck",2],["bigmouth",1]]
	for pair in lineup:
		m.place(pair[0],pair[1])

func run_case(side:String,legacy:bool)->void:
	var m=app.model
	if legacy:m.campaign.overrides["G051"]=m.campaign.base_level("G051",3)
	else:m.campaign.overrides.erase("G051")
	if not await enter("G051"):
		ck(false,"G051 through actual picker");return
	var b:Dictionary=m.state.battle
	var r={"requested":side,"legacy":legacy,"revision":b.balance_level.content_revision,"waves":[],"actual":{}}
	results.append(r)
	ck(b.balance_level.content_revision==(3 if legacy else 4),"revision "+str(r))
	ck(b.has("counterraid_choice")!=legacy,"historical stage does not get custom state")
	if not legacy:
		m.state.settings.reduced_motion=side=="south"
	var cast:=false;var touched:=false;var real:Array=[]
	for _i in 10000:
		b=m.state.battle
		match b.phase:
			"prep":
				prep(m,b)
				if not legacy and b.wave==0 and side=="north":
					app.main_view.refresh()
					await frame("G051-01-hold-first-wave")
				if b.wave==1 and not legacy:
					app.focused=true;app.main_view.refresh()
					ck(Rule.tutorial_event(b)=="campaign_counterraid_choose","onboarding signal only before dispatch")
					var ui=app.main_view.raid_overlay
					ck(is_instance_valid(ui) and ui.north.visible and ui.south.visible,"two real UI dispatch buttons available")
					ck(ui.winter_art and ui.badges[1].text.begins_with("中窝"),"winter prop palette and actual middle-lane name")
					app.main_view.start.pressed.emit()
					ck(m.state.battle.phase=="prep" and not m.start_wave(),"start cannot bypass dispatch")
					var old_food:int=b.food;var old_coins:int=m.state.profile.coins

					var impact_before:int=ui.impact_count
					ck(ui.dens.size()==2 and ui.dens[0].resource_path.ends_with("counterraid_acorn_den.png") and ui.dens[1].resource_path.ends_with("counterraid_leaf_den.png"),"source role holds two authored prop textures")
					ck(ui.impact_age<0 and ui.impact_side<0,"no hits before dispatch")
					for button in [ui.north,ui.south]:
						var face:TextureRect=button.get_node("Portrait")
						ck(face.size==Vector2(32,32) and button.get_global_rect().encloses(face.get_global_rect()),"portrait stays inside clickable card")
					if side=="north":
						if visible_run:await create_timer(1.28).timeout
						await frame("G051-02-choose-a-nest")
						if visible_run:
							var prior_size:=root.size
							root.size=Vector2i(960,540)
							await frames(5)
							ck(root.size==Vector2i(960,540) and ui.paper.get_global_rect().encloses(ui.north.get_global_rect()) and ui.paper.get_global_rect().encloses(ui.south.get_global_rect()),"native 960x540 with both contained targets")
							await frame("G051-02b-small-choice")
							root.size=prior_size
							await frames(4)
					var q_before:Array=m.wave_queue()
					ck(q_before.size()==15 and q_before.count(null)==0,"before arrival both scheduled packs exist")
					(ui.north if side=="north" else ui.south).pressed.emit()
					b=m.state.battle
					ck(b.get("counterraid_order")==side and b.counterraid_choice=="" and m.wave_queue()==q_before,"dispatch saved but nest has not fallen")
					if not b.has("counterraid_order"):break
					ck(Rule.tutorial_event(b).is_empty(),"onboarding suppressed after dispatch")
					var saved=app.store.load_state()
					ck(saved is Dictionary and saved.get("battle",{}).get("counterraid_order","")==side,"in-flight order survives isolated disk reload")
					ck(not Rule.choose(m,"south" if side=="north" else "north") and not m.start_wave(),"cannot dispatch twice or start during march")
					ui.set_process(false)
					ui._process(.99 if side=="north" else .15)
					ck(ui.impact_count==impact_before and ui.impact_side<0,"unresolved helpers never play collapse")
					if side=="north":await frame("G051-03-squad-on-road")
					ui.set_process(false);ui._process(2.1);ui.set_process(false)
					b=m.state.battle
					ck(ui.impact_count==impact_before+(1 if side=="north" else 0),"one shot on committed arrival; reduced motion stays static")
					if side=="north":
						ck(ui.impact_side==0 and ui.impact_age==0.0,"impact origin exactly selected northern nest")
						ui._process(.265)
						await frame("G051-03b-nest-collapse")
						ui.set_process(false)
						ui._process(1.0)
						await frame("G051-03c-nest-remains")
					else:ck(ui.impact_age<0 and ui.impact_side<0,"reduced motion: no shake/dust/particles")
					ck(ui.impact_age<0 and ui.impact_side<0 and "已拆" in ui.badges[Rule.SIDES.find(side)].text and "已拆" not in ui.badges[1-Rule.SIDES.find(side)].text,"only chosen ruin remains after visual")
					var cold:Control=ui.get_script().new()
					app.main_view.board.add_child(cold);cold.setup(app.main_view);cold.sync(b)
					ck(cold.impact_count==0 and cold.impact_side<0 and "已拆" in cold.badges[Rule.SIDES.find(side)].text,"independent re-open from persisted choice draws static ruin only")
					cold.free()
					ck(b.counterraid_choice==side and not b.has("counterraid_order"),"arrival destroys only chosen nest")
					if b.counterraid_choice!=side:break
					var q_after:Array=m.wave_queue()
					ck(q_after.size()==13 and q_after==q_before.filter(func(row):return row.get("counterraid_group","")!=side),"effective forecast removes exactly the two selected reinforcements")
					ck(not Rule.arrive(m) and not Rule.choose(m,side) and m.state.profile.coins==old_coins and b.food==old_food,"no double-dispatch, rewards or food loss")
					saved=app.store.load_state()
					ck(saved is Dictionary and saved.get("battle",{}).get("counterraid_choice","")==side and not saved.battle.has("counterraid_order"),"arrived choice saved separately")
					app.main_view.forecast.pressed.emit()
					var card=app.modal.find_child("CounterRaidForecast",true,false)
					ck(card!=null and ("北窝已拆" if side=="north" else "中窝已拆") in card.text,"real details panel identifies remaining reinforcements")
					if side=="north":await frame("G051-04-remaining-reinforcements")
					app.close_modal();app.main_view.refresh();cast=true
				var q:Array=m.wave_queue();r.waves.append(q.size())
				app.close_modal();app.focused=true;app.main_view.refresh();app.main_view.start.pressed.emit();app.paused=true
				ck(m.state.battle.phase=="battle","start via main HUD "+str(b.wave+1))
				if m.state.battle.phase!="battle":break
			"battle":
				var wave:int=b.wave;var old:int=b.spawn_cursor
				m.tick()
				if wave==1:
					for idx in range(old,b.spawn_cursor):
						var row=m.combat.queue_cache[idx]
						real.append([row.at_tick,row.enemy,row.lane])
					for e in b.enemies:
						if e.actor in ["shell_thrower","wind_hare"]:r.actual[str(e.id)]=[e.actor,e.lane]
				if wave==1 and legacy and not touched and b.tick>30 and b.phase=="battle":
					touched=true
					var wrote:=bool(app.persist_economy())
					ck(wrote,"historical active wave2 writes ordered isolated snapshot: "+app.store.error)
					var resumed=app.store.load_state()
					ck(resumed is Dictionary and resumed.get("battle",{}).get("balance_level",{}).get("content_revision")==3 and not resumed.battle.has("counterraid_choice"),"resume historical active wave2 still revision3")
					if resumed is Dictionary:
						var copy=m.get_script().new()
						copy.state=resumed
						ck(copy.wave_queue().size()==15,"old wave2 spawn cursor uses historical schedule")
				if wave==1 and not legacy and not touched and b.tick>70 and b.phase=="battle":
					touched=true
					var boundary:Dictionary=m.WaveCheckpoint.decode(m,b)
					ck(not boundary.is_empty(),"wave two has real sealed retry boundary")
					# Deployment boundary may precede the dispatch, but must never remove BOTH nests.
					if not boundary.is_empty():
						ck(boundary.get("counterraid_choice","") in ["",side],"retry preserves either untouched boundary or locked selection")
					var clone=m.get_script().new()
					clone.state=m.state.duplicate(true)
					# An explicit isolated defeat fixture: the warehouse has only one HP left.
					# Existing entrance timing, pathing and leak adjudication are unchanged.
					clone.state.battle.hp=1
					for g in clone.state.battle.guardians:g.hp=0
					for _step in 2400:
						if clone.state.battle.phase!="battle":break
						clone.tick()
					ck(clone.state.battle.phase=="defeat" and clone.can_retry_wave(),"real leak at 1HP enters retryable defeat")
					if clone.state.battle.phase=="defeat" and clone.can_retry_wave():
						ck(clone.retry_wave() and clone.state.battle.wave==1 and clone.state.battle.phase in ["prep","reward"],"retry returns to second-wave boundary")
						var restored:String=clone.state.battle.get("counterraid_choice","")
						ck(clone.wave_queue().size()==(15 if restored=="" else 13),"retry cannot remove both enemy packs")
					clone=null
			"reward":
				if b.reward_queue.is_empty():break
				m.decline_balance_reward(b.reward_queue[0].source)
			_:break
	b=m.state.battle;r.phase=b.phase;r.hp=b.hp;r.actual_sequence=real
	ck(b.phase=="victory","five-wave pilot/legacy clear · "+str(r))
	if legacy:
		ck(real.size()==15 and not cast,"revision 3 unfiltered fifteen spawns")
	else:
		var north_rows:=real.filter(func(row):return row[1]=="shell_thrower" and row[2]==0)
		var mid_rows:=real.filter(func(row):return row[1]=="wind_hare" and row[2]==1)
		var third_rows:=real.filter(func(row):return row[2]==2)
		var mid_regular:=real.filter(func(row):return row==[80,"shell_thrower",1])
		var old_third:Array= m.campaign.base_level("G051",3).waves[1].spawns.filter(func(row):return row.lane==2).map(func(row):return [row.at_tick,row.enemy,row.lane])
		ck(cast and real.size()==13 and north_rows.size()==(0 if side=="north" else 2) and mid_rows.size()==(0 if side=="south" else 2),"exactly the opposite two tagged reinforcements really spawn "+side)
		ck(third_rows==old_third and mid_regular.size()==1,"third regular lane exact and untagged enemy preserved")
		ck(r.waves.size()==5,"all other waves still start as ordinary")
		if side=="south":
			ck(m.restart_campaign() and m.state.battle.wave==0 and m.state.battle.counterraid_choice=="","full restart clears one-run dispatch")
	m.campaign.overrides.erase("G051")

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
	app.set_process(false);app.paused=true
	for i in range(1,51):
		var id:="G%03d"%i
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id);app.model.unlock_clear(id)
	app.model.install_campaign_recruits(app.model.state.profile)
	app.model.state.settings.tutorial=false
	await verify_archives()
	for side in ["north","south","legacy"]:
		if not await enter("G031"):ck(false,"enter ordinary neighbor");break
		ck(not app.model.state.battle.has("counterraid_choice"),"adjacent ordinary stage remains unchanged")
		await run_case(side,side=="legacy")
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":assertions,"failures":failures,"cases":results},"  "));file.close()
	app.queue_free();await frames(2);quit(0 if failures.is_empty() else 1)
