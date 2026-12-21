extends "res://tests/rework_play.gd"
## Runs two independently reconstructed C2 games with only the visual switch changed.
## Use tools/run_s5_runtime.py. No battle/economy fixture grants, no visible windows.
const RECRUITS=["bigmouth","mushroom","healer","longneck","mushroom","bigmouth","longneck","healer","mushroom"]
const CELL_PLAN=[72,100,71,42,56,73] # same warehouse/hay arm as the C2 replay test
const HUNT_ORDER=["box","hay","vault"]

func safe_paths(args:PackedStringArray)->bool:
	if args.is_empty() or not "--test-user" in args or not "--preview" in args or not "--rework" in args:
		return false
	if not "--m1=new-road" in args or not "--t10-waves" in args or not "--r2-hunt" in args:
		return false
	if DisplayServer.get_name()!="headless":return false
	var parent:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not p.is_absolute_path() or p.get_file().to_lower()!=str(k).to_lower() or not DirAccess.dir_exists_absolute(p):return false
		if parent!="" and p.get_base_dir()!=parent:return false
		parent=p.get_base_dir()
	if not parent.get_file().begins_with("s5_m2_g134_parity_test_") or parent.get_base_dir().nocasecmp_to(workspace_tmp())!=0:return false
	var out:=args[0].replace("\\","/").simplify_path()
	return out.to_lower().begins_with(workspace_tmp().to_lower().path_join("checks")+"/") and out.get_file()=="m2_g134_parity_test.json"

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not safe_paths(args):
		push_error("M2 parity requires the guarded isolated headless runner with C2, R2 hunt and T10 waves")
		quit(2);return
	report_path=args[0].replace("\\","/").simplify_path()
	var off:Dictionary=await play_arm(false)
	var on:Dictionary=await play_arm(true)
	var diff:=first_difference(off.get("lines",PackedStringArray()),on.get("lines",PackedStringArray()))
	verify(diff.is_empty(),"no timestamped combat/coordinate/economy delta between independent C2 runs")
	var arms:=[]
	for row in [[false,off],[true,on]]:
		var first:bool=not row[0]
		var result:Dictionary=row[1]
		var trace:PackedStringArray=result.get("lines",PackedStringArray())
		var filename:="m2-off.ndjson" if first else "m2-on.ndjson"
		var target:=report_path.get_base_dir().path_join(filename)
		var stream:=FileAccess.open(target,FileAccess.WRITE)
		verify(stream!=null,"write independent trace "+filename)
		if stream:
			for line in trace:stream.store_line(line)
			stream.close()
		result.erase("lines")
		result["trace"]=filename
		result["records"]=trace.size()
		result["trace_sha256"]="\n".join(trace).sha256_text()
		arms.append(result)
		verify(result.get("battle_ticks",0)>1000 and result.get("health_hits",0)>40 and result.get("attacks",0)>40,"non-vacuous real six-wave combat, damage and attacks: "+filename)
		verify(result.get("trained",0)>0 and result.get("harvests",0)>0,"actual evolution and harvest transactions: "+filename)
		verify(result.get("treasure_coins",0)>0 and result.get("phase","")=="victory","real chest break credited on victory: "+filename)
		verify(result.get("waves",[]).size()==6,"all six real C2 waves recorded: "+filename)
		verify(result.get("view_samples",0)>10 and result.get("guard_samples",0)>5,"real view exercised, not just duplicated pure model output: "+filename)
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if not f:
		push_error("Cannot write the M2 parity summary");quit(2);return
	f.store_string(JSON.stringify({"complete":true,"failures":failures,"first_difference":diff,"arms":arms,
		"scope":"C2 only, standard same-seed R2 actions. Separate fresh apps/models, model ticks fixed; real views receive combat events and sync actors every 12 ticks. No GUI input/fps claim."},"\t"))
	f.close()
	print("M2 parity: ",arms.map(func(r):return [r.records,r.get("phase",""),r.get("hit_hp",0),r.get("attacks",0),r.get("treasure_coins",0)])," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func first_difference(a:PackedStringArray,b:PackedStringArray)->Dictionary:
	for i in mini(a.size(),b.size()):
		if a[i]!=b[i]:
			return {"line":i+1,"off":JSON.parse_string(a[i]),"on":JSON.parse_string(b[i])}
	return {} if a.size()==b.size() else {"line":mini(a.size(),b.size())+1,"off_count":a.size(),"on_count":b.size()}

func construct(m,m2:bool)->bool:
	var has_switch:bool="m2_enabled" in m
	verify(has_switch,"model exposes a real M2 switch")
	if not has_switch:return false
	m.m1_mode="new-road"
	m.set("m2_enabled",m2)
	if not m.enable_trial_session():return false
	for prior in m.campaign.predecessors("G134"):
		m.state.profile.cleared.append(prior);m.unlock_clear(prior)
	Growth.install(m,"C",m.state.profile.cleared.size())
	m.state.settings.tutorial=false
	if not m.start_mission(false,"G134") or not m.active() or not m.m1_active():return false
	var layout:Dictionary=m.m1_layout()
	return m.get("m2_enabled")==m2 and str(layout.revision).ends_with("C2") and layout.props.size()==9 and layout.decors.size()==4

func point(id:int)->Vector2:
	return Vector2(60+56*(id%15),88+56*floori(float(id)/15.0))

func nearest(m,actor:String,p:Vector2)->int:
	var pick:=-1
	var best:=INF
	for i in m.map_data().pads.size():
		if not m.placement_error(actor,i).is_empty():continue
		var dist:float=p.distance_squared_to(m.pad_position(i))
		if dist<best:pick=i;best=dist
	return pick

func serial_state(m,stage:String,actions:Array=[])->String:
	var b:Dictionary=m.state.battle
	var stores:Array=[]
	var incoming:Array=[]
	var impacts:Array=[]
	for g:Dictionary in b.guardians:
		var foot:Vector2=m.pad_position(g.pad)
		stores.append([g.id,g.actor,g.pad,[foot.x,foot.y],g.hp,g.get("shield",0),g.get("cooldown",0),
			g.get("skill_in",0),g.get("attack_count",0),g.get("target",-1),m.route_for(g.id),m.tier(g.id)])
	for e:Dictionary in b.enemies:
		var at:Vector2=m.enemy_position(e)
		incoming.append([e.id,e.actor,e.lane,[at.x,at.y],e.hp,e.get("shield",0),
			e.get("target",-1),e.get("cooldown",0),e.get("burrow_state","")])
	for event:Dictionary in m.events:
		match str(event.get("kind","")):
			"hit":
				var receipt:Dictionary=event.get("t10_receipt",{})
				impacts.append(["hp",event.get("from",-1),event.get("to",-1),event.get("amount",0),event.get("shield_lost",0),
					receipt.get("hp",0),receipt.get("action",""),receipt.get("guardian_target",false)])
			"heal","aid","retreat","objective","leak","s5_throw_hit","s5_block","s5_skill","bell_pulse","mushroom_attack":
				impacts.append(event.duplicate(true))
	return JSON.stringify({"tag":stage,"actions":actions,"tick":b.tick,"wave":b.wave,"phase":b.phase,"guardian":stores,
		"enemy":incoming,"impact":impacts,"warehouse":b.hp,"grain":b.food,"plots":b.plots,"focus":b.focus_id,
		"route_count":m.route_events.size(),"target":m.order,"chest":m.left,"paid":m.paid,"claimed":m.claimed})

func play_arm(m2:bool)->Dictionary:
	var m=load("res://tests/m1_g134_session.gd").new()
	var out:Dictionary={"m2":m2,"lines":PackedStringArray(),"battle_ticks":0,"view_samples":0,"guard_samples":0,
		"trained":0,"harvests":0,"hit_hp":0,"health_hits":0,"attacks":0,"waves":[]}
	var ok:=construct(m,m2)
	verify(ok,"fresh C2 trial, correct switch, 9 physical props and 4 low decorations in "+str(m2))
	if not ok:return out
	var trace:=PackedStringArray()
	var b:Dictionary=m.state.battle
	out.seed=b.seed
	out.geometry=m.m1_layout().revision
	out.campaign_coins_before=m.state.profile.get("coins",0)
	app=AppScene.instantiate()
	app.model=m;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	root.add_child(app)
	app.set_process(false);app.set_physics_process(false)
	var ui=TrialUI.install(app)
	await frames(2)
	var view=app.main_view
	verify(is_instance_valid(view) and view.m1_on(),"actual AppScene constructed C2 view in "+str(m2))
	if not is_instance_valid(view):
		app.free();app=null;return out
	app.focused=true
	var view_switch:bool=view.has_method("m2_enabled") and bool(view.m2_enabled())==m2
	verify(view_switch,"actual renderer applies the requested M2 value "+str(m2))
	out.view_switch=view_switch
	var counted:Dictionary={}
	for wi in m.level().waves.size():
		b=m.state.battle
		if b.phase=="goal":m.complete_goal()
		if b.phase!="prep":break
		var actions:Array=[]
		for i in b.plots.size():
			if m.mature(i):
				var before:int=b.food
				m.farm(i)
				if b.food>before:
					out.harvests+=1;actions.append(["harvest",i,b.food-before])
			if b.plots[i]<0:
				var crop:="leafy" if m.battle_crop_open("leafy") else "daikon"
				m.farm(i,false,crop);actions.append(["plant",i,crop])
		var full:int=b.guardians.filter(func(g):return g.hp>0).size()
		for n in range(full,mini(3+maxi(0,wi-1),9)):
			var actor:String=RECRUITS[n]
			var pad:=nearest(m,actor,point(CELL_PLAN[n%CELL_PLAN.size()]))
			if pad>=0 and m.place(actor,pad):
				var added:Dictionary=b.guardians.back()
				actions.append(["recruit",actor,added.id,m.m1_layout().pad_to_cell[pad]])
		if wi>=1 and b.food>=4:
			for g:Dictionary in b.guardians:
				if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):
					out.trained+=1;actions.append(["evolve",g.id,m.route_for(g.id),m.tier(g.id)]);break
		# Exercise live real view geometry without a mouse-owned OS window. Hover is
		# presentation-only; every request uses the authoritative instance foot.
		view.refresh();view.sync_actors();out.view_samples+=1
		for g:Dictionary in b.guardians:
			if g.hp<=0:continue
			var at:Vector2=m.pad_position(g.pad)
			view.m1_set_hover(m.m1_cell_at(at))
			view._process(1.0/60.0)
			var found:Dictionary=view.guard_at(at)
			verify(found.get("id",-999)==g.id,"real view hits requested foot in wave "+str(wi+1)+" arm "+str(m2))
			out.guard_samples+=1
		view.m1_set_hover(-1)
		trace.append(serial_state(m,"prep",actions))
		verify(m.start_wave(),"native start wave "+str(wi+1)+" arm "+str(m2))
		var ticks:=0
		counted.clear()
		for g:Dictionary in b.guardians:counted[g.id]=g.get("attack_count",0)
		while b.phase=="battle" and ticks<6500:
			var orders:Array=[]
			if m.order=="" and ticks%30==0:
				for k in HUNT_ORDER:
					if m.left.get(k,0)>0 and m.command_box(b.id,b.wave,k):
						orders.append(k);break
			m.tick();ticks+=1;out.battle_ticks+=1
			for event:Dictionary in m.events.duplicate():
				if event.kind=="hit" and event.has("t10_receipt"):
					var lost:int=event.t10_receipt.get("hp",0)
					out.hit_hp+=lost;out.health_hits+=int(lost>0)
				view.present(event)
			for g:Dictionary in b.guardians:
				var amount:int=g.get("attack_count",0)
				out.attacks+=maxi(0,amount-int(counted.get(g.id,0)))
				counted[g.id]=amount
			if ticks%12==0:
				view.sync_actors()
				view._process(1.0/60.0)
				if is_instance_valid(ui):ui.sync()
				out.view_samples+=1
			trace.append(serial_state(m,"step",orders))
			if ticks%120==0:await frames(1) # flush real view work; app combat clock remains disabled
		verify(ticks<6500,"bounded completion of wave "+str(wi+1)+" arm "+str(m2))
		var picks:Array=[]
		for _pick in 8:
			if b.phase!="reward":break
			var source:String=b.reward_queue[0].source
			var options:Array=m.current_route_options()
			var choice:=""
			for actor in ["mushroom","bigmouth","longneck","healer"]:
				for id in options:
					if m.route_info(id).actor==actor:choice=id;break
				if not choice.is_empty():break
			if choice.is_empty():
				for ordinary in ["field_rations","repair","herbs"]:
					if ordinary in b.candidates:choice=ordinary;break
			if choice.is_empty() and not b.candidates.is_empty():choice=b.candidates[0]
			var picked:bool=m.choose_upgrade(choice,source) if not choice.is_empty() else m.decline_balance_reward(source)
			verify(picked,"legal same priority reward pick in "+str(m2))
			if not picked:break
			picks.append([source,choice])
		out.waves.append({"wave":wi+1,"ticks":ticks,"hp":b.hp,"grain":b.food,"picks":picks,"left":m.left.duplicate()})
		trace.append(serial_state(m,"wave_end",picks))
	m.settle_trial()
	out.treasure_coins=m.paid;out.phase=b.phase;out.final_warehouse=b.hp;out.final_grain=b.food
	out.campaign_coins_after=m.state.profile.get("coins",0)
	out.claimed=m.claimed.duplicate(true)
	trace.append(serial_state(m,"settled"))
	out.lines=trace
	app.free();app=null
	await frames(1)
	return out
