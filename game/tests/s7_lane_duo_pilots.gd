extends SceneTree
## Matched original-vs-current, through actual campaign-card action and prep UI. Fresh prior-gate profile, no added HP, food or damage.
const App=preload("res://scenes/garden_guard/app.tscn")
var app
var failures:Array[String]=[]
var rows:Array=[]
var checks:=0
var report: String
var rendered:=false
func _initialize()->void: run.call_deferred()
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok: failures.append(msg)
func capture(label:String)->void:
	if not rendered:return
	app.refresh_active_views();app.main_view.sync_actors()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(report.get_base_dir().path_join(label+".png"))==OK,"native frame "+label)

func gate(stage:String,policy:String,old:bool)->Dictionary:
	var m=app.model
	var prev="G%03d"%(int(stage.substr(1))-1)
	m.campaign.overrides.erase(stage)
	if old:m.campaign.overrides[stage]=m.campaign.base_level(stage,4)
	m.start_campaign_preview(prev)
	m.state.profile.cleared.append(prev);m.unlock_clear(prev)
	m.state.mission_counter=int(stage.substr(1))-1
	m.state.settings.tutorial=false
	app.close_modal();app.mission_prompt(stage);app.close_modal();app.clear_notice()
	var b:Dictionary=m.state.battle
	var r={"stage":stage,"policy":policy,"old":old,"seed":b.seed,"rev":b.campaign_snapshot.level.content_revision,"phase":"","hp":0,"swaps":[],"queues":[],"entrances":[],"launches":[],"digs":[],"mole_blocks":[],"shots":[],"casts":[],"kills":0,"placements":[],"clock":0}
	ck(b.level==stage and r.rev==(4 if old else 5) and not b.assist_used,"actual entry and pinned revision "+stage)
	if b.level!=stage:return r
	if stage=="G048":r["equipped"]=m.equip_tools(["grass_hedge","whistle_focus"])
	var mole_id:=-1;var throw_id:=-1;var saw_states:={}
	for iteration in 11000:
		match b.phase:
			"prep":
				for i in b.plots.size():
					if m.mature(i):m.farm(i)
					if b.plots[i]==-1:m.farm(i)
				var lineup: Array
				if stage=="G018":
					var primary=int(b.wave)%2
					lineup=[["bigmouth",0 if primary==0 else 5],["longneck",6 if primary==0 else 4],["healer",4 if primary==0 else 9],["bigmouth",9]] if policy=="follow" else [["bigmouth",4],["longneck",9],["healer",6],["bigmouth",7],["longneck",10]]
					if policy=="follow" and b.wave>0:
						for role in [0,1]:
							var actor: String=lineup[role][0]
							for g in b.guardians:
								if g.actor==actor and g.hp>0:
									if m.swap_guardian(g.id,lineup[role][1]):r.swaps.append([b.wave+1,g.id,lineup[role][1]])
									break
				else:
					lineup=[["bigmouth",2],["longneck",3],["healer",9],["longneck",1],["bigmouth",4],["bigmouth",8]]
				for pair in lineup:
					if m.place(pair[0],pair[1]):r.placements.append([b.wave+1,pair])
				if stage=="G048" and b.wave==4:
					var pads: Array=[]
					for i in range(m.map_data().pads.size()):
						var spot: Vector2=m.pad_position(i)
						var lane: Dictionary=m.CampaignSkills.lane_at(m,spot,2)
						var closest: Dictionary=m.CampaignSkills.lane_at(m,spot)
						pads.append({"pad":i,"near":lane.distance,"gap":lane.gap,"valid":lane.gap<=closest.gap+2.0})
					r["pad_map"]=pads
					var tanks=b.guardians.filter(func(g):return g.actor=="bigmouth" and g.hp>0)
					var choices=pads.filter(func(p):return p.valid and p.gap<=m.guardian_stats(tanks[0]).radius and p.near>10) if not tanks.is_empty() else []
					choices.sort_custom(func(x,y):return x.near<y.near)
					if not choices.is_empty():
						tanks.sort_custom(func(x,y):return x.hp>y.hp)
						m.swap_guardian(tanks[0].id,choices[1 if policy=="sweep" and choices.size()>1 else 0].pad)
						if policy=="rear" and tanks.size()>1:
							var late=choices.filter(func(p):return p.near>choices[0].near+120)
							if not late.is_empty():m.swap_guardian(tanks[1].id,late[0].pad)
					r["inputs"]=[b.food,b.commands_left,b.tools.duplicate()]
					r["final_garrison"]=b.guardians.map(func(g):return [g.actor,g.pad,g.hp,g.id])
				app.refresh_active_views();app.main_view.update_entry_light(0.0)
				var q:Array=m.wave_queue()
				var counts: Array=[]
				for lane in m.map_data().paths.size():counts.append(q.filter(func(s):return s.lane==lane).size())
				var actual_lanes=Array(app.main_view.entry_lanes)
				r.queues.append(counts);r.entrances.append(actual_lanes)
				if stage=="G018" and not old:
					ck(actual_lanes==[int(b.wave)%2] and counts[int(b.wave)%2]==q.size(),"real prep arrows "+stage+" wave "+str(b.wave+1))
				if rendered and stage=="G018" and b.wave<2:
					app.main_view.forecast.pressed.emit()
					await capture(stage+"_wave"+str(b.wave+1)+"_forecast")
					app.close_modal()
					await capture(stage+"_wave"+str(b.wave+1)+"_prep")
				if rendered:
					app.focused=true
					app.main_view.start.pressed.emit()
					if b.phase!="battle":break
				elif not m.start_wave():break
			"reward":
				if b.reward_queue.is_empty():break
				m.decline_balance_reward(b.reward_queue[0].source)
			"battle":
				var focus:bool=stage=="G048" and b.wave==4
				if focus:
					for e in b.enemies:
						if e.actor=="shell_thrower":throw_id=e.id
						if e.actor!="burrow_mole":continue
						if e.target>=0 and (r.mole_blocks.is_empty() or r.mole_blocks[-1][1]!=e.target):r.mole_blocks.append([b.tick,e.target])
						mole_id=e.id
						var mode:String=e.get("burrow_state","")
						if not saw_states.has(mode):
							if rendered and mode=="warning":await capture(stage+"_mole_warning")
							saw_states[mode]=true;r.digs.append([b.tick,e.lane,mode,e.hp,e.target,e.get("mole_guard",-1)])
						if mode=="warning" and policy=="sweep" and r.casts.is_empty():
							var p:Vector2=m.enemy_position(e)
							if m.use_tool("grass_hedge",p):r.casts.append([b.tick,"sweep",p.x,p.y,m.events.any(func(ev):return ev.kind=="burrow_interrupt")])
				m.tick()
				r.clock+=1
				if focus:
					for ev in m.events:
						if ev.kind=="s5_block" and ev.get("to")==mole_id:r.mole_blocks.append([b.tick,ev.from])
						if ev.kind=="s5_throw_hit" and ev.get("from")==throw_id:r.shots.append([b.tick,ev.to,ev.hp_lost])
			_:break
	r.phase=b.phase;r.hp=b.hp;r.kills=b.report.get("killed",b.report.get("kills",0))
	return r
func run()->void:
	var args=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	report=args[0]
	rendered=DisplayServer.get_name()!="headless"
	app=App.instantiate();root.add_child(app);await process_frame;app.set_process(false)
	for stage in ["G018","G048"]:
		var policies:Array=["follow","cross"] if stage=="G018" else ["rear","sweep"]
		for original in [true,false]:
			for policy in policies:
				if rendered and (original or policy in ["cross","sweep"]):continue
				var r=await gate(stage,policy,original)
				rows.append(r)
				ck(r.phase=="victory","real full low-growth victory "+stage+"/"+policy+"/"+str(original))
	for v in rows:
		if v.stage=="G018" and not v.old and v.policy=="follow":ck(v.swaps.size()>=3,"reposition between attacks")
		if v.stage=="G048" and not v.old:
			if v.policy=="sweep":ck(not v.shots.is_empty(),"unblocked paired throw actually hits")
			if v.policy=="sweep":ck(v.casts.any(func(c):return c[-1]) and not v.digs.any(func(x):return x[2]=="underground"),"player interrupts actual dig")
			if v.policy=="rear":ck(v.digs.any(func(x):return x[2]=="underground") and not v.mole_blocks.is_empty(),"mole gets past front but rear catches it")
	var data={"checks":checks,"failures":failures,"rows":rows}
	var file=FileAccess.open(report,FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"  "));file.close()
	app.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
