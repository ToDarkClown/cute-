extends SceneTree
## Matched archived vs shipped battle, same real campaign action, ordinary legal preparation.
const App = preload("res://scenes/garden_guard/app.tscn")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const CASES := {"G093":3,"G073":4}
const CREWS := {
	"G093":{"split":[["bigmouth",4],["bigmouth",2],["deepseek",7],["longneck",0],["mushroom",9],["healer",10],["bigmouth",5],["longneck",11],["healer",6],["mushroom",8],["longneck",3]],"cross":[["bigmouth",9],["bigmouth",5],["mushroom",4],["deepseek",7],["healer",10],["longneck",11],["longneck",6],["bigmouth",2],["healer",8],["mushroom",3],["longneck",0]]},
	"G073":{"split":[["bigmouth",8],["bigmouth",11],["deepseek",4],["longneck",10],["mushroom",5],["healer",1],["bigmouth",9],["longneck",6],["healer",3]],"cross":[["bigmouth",4],["bigmouth",9],["mushroom",5],["deepseek",8],["healer",1],["longneck",10],["longneck",6],["bigmouth",11],["healer",3]]},
}
var app: Node
var cases: Array = []
var failures: Array[String] = []
var checks := 0
func _initialize() -> void: run.call_deferred()
func expect(ok: bool, label: String) -> void:
	checks+=1
	if not ok: failures.append(label); print("FAIL ",label)

func retry_fixture(m: RefCounted, id: String, rev: int, wave: int) -> void:
	# Clone the actual final-wave checkpoint; only this separate fixture injects a loss.
	var temp := Store.new()
	temp.folder="user://trim_boundary_"+id+"_"+str(rev)
	expect(temp.save(m.state),"write real final prep "+id+"/"+str(rev)+" "+temp.error)
	var current: Variant=temp.load_state()
	expect(current is Dictionary,"reload real final prep "+id+"/"+str(rev)+" "+temp.error)
	if not current is Dictionary:return
	var clone := Model.new()
	clone.state=current
	var b: Dictionary=clone.state.battle
	expect(b.balance_level.waves.size()==wave and b.campaign_snapshot.level.content_revision==rev and b.wave==wave-1,"keep pinned count and revision "+id+"/"+str(rev))
	var before: Dictionary=clone.WaveCheckpoint.decode(clone,b)
	expect(not before.is_empty(),"final prep checkpoint decodes "+id+"/"+str(rev))
	if not clone.start_wave():
		expect(false,"start cloned final wave "+id+"/"+str(rev));return
	var coins: int=clone.state.profile.coins
	clone.state.battle.hp=0;clone.tick()
	expect(clone.retry_wave_number()==wave and clone.retry_wave(),"retry exact final wave "+id+"/"+str(rev))
	expect(clone.state.battle.wave==wave-1 and clone.state.battle.balance_level.waves.size()==wave and clone.state.profile.coins==coins,"retry retains revision / no coins "+id+"/"+str(rev))

func prep(m: RefCounted, id: String, policy: String, row: Dictionary) -> void:
	var b: Dictionary=m.state.battle
	for i in b.plots.size():
		if m.mature(i):
			var before: int=b.food;m.farm(i)
			row.farms.append([b.wave+1,i,b.food-before])
		if b.plots[i]==-1:
			m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
	for g in b.guardians.duplicate():
		if g.hp<=0:m.recall(g.id)
	for pair in CREWS[id][policy]:
		if m.place(pair[0],pair[1]):
			row.places.append([b.wave+1,pair[0],pair[1]])
	if b.hp<8:
		m.repair()

func play(id: String, old: bool, profile: String, policy: String, grain: int = 0) -> Dictionary:
	var m=app.model
	var previous := "G%03d"%(int(id.substr(1))-1)
	var origin: int=CASES[id]
	var rev: int=origin if old else origin+1
	m.campaign.overrides.erase(id)
	if old:m.campaign.overrides[id]=m.campaign.base_level(id,origin)
	elif grain!=0:
		var candidate: Dictionary=m.campaign.base_level(id,rev).duplicate(true)
		if grain>0:
			candidate.initial_food+=grain
		else:
			# Candidate B: keep the necessary recovery prep, skip only the second swarm.
			var archived: Dictionary=m.campaign.base_level(id,origin)
			var middle: Dictionary=archived.waves[2].duplicate(true)
			candidate.waves.insert(2,middle)
			candidate.threat_budget.insert(2,archived.threat_budget[2])
			for i in candidate.waves.size():candidate.waves[i].wave=i+1
		m.campaign.overrides[id]=candidate
	expect(m.start_campaign_preview(previous,false,false,profile if profile!="A" else ""),"fresh earlier profile "+id)
	m.state.profile.cleared.append(previous);m.unlock_clear(previous)
	m.state.mission_counter=int(id.substr(1))-1
	m.state.settings.tutorial=false
	app.close_modal();app.mission_prompt(id);app.close_modal();app.clear_notice()
	var b: Dictionary=m.state.battle
	expect(b.level==id and b.campaign_snapshot.level.content_revision==rev and not b.assist_used,"official card/revision "+id+"/"+str(rev))
	var initial := {"targets":b.hp,"food":b.food,"coins":m.state.profile.coins,"tools":b.tools.duplicate(),"ranks":m.state.profile.growth_ranks.duplicate()}
	var clock := Time.get_ticks_msec()
	var row := {"level":id,"rev":rev,"old":old,"grain_candidate":grain,"profile":profile,"policy":policy,"seed":b.seed,"initial":initial,"result":"","ticks":0,"peak_live":0,"no_hostile_ticks":0,"waves":[],"farms":[],"places":[],"reward":[],"tools_cast":0,"wall_ms":0}
	if b.level!=id:return row
	var record := {}
	var original_hold: int = 6 if old else 4
	for _i in 10800:
		match b.phase:
			"prep":
				var boundary: Dictionary={"hp":b.hp,"food":b.food,"plots":b.plots.duplicate(),"tools":b.commands_left,"guards":b.guardians.size()}
				if grain==0 and OS.get_environment("GARDEN_TRIM_TUNE").is_empty() and profile=="A" and policy=="split" and b.wave==original_hold-1:
					retry_fixture(m,id,rev,original_hold)
				prep(m,id,policy,row)
				var q: Array=m.wave_queue()
				record={"wave":b.wave+1,"last_spawn":q[-1].at_tick,"authored":q.size(),"start_boundary":boundary,"field":{"food":b.food,"tools":b.commands_left,"guards":b.guardians.map(func(g):return [g.actor,g.pad,g.hp])},"ticks":0,"peak_live":0,"no_hostile_ticks":0}
				if not m.start_wave():break
			"reward":
				if b.reward_queue.is_empty():break
				var queued: Dictionary=b.reward_queue[0]
				row.reward.append({"after":b.wave,"kind":queued.kind,"options":queued.candidates.duplicate()})
				# No route or random perk required to finish either plan.
				if not m.decline_balance_reward(queued.source):break
			"battle":
				var before_wave: int=b.wave
				record.ticks+=1;row.ticks+=1
				if b.enemies.is_empty() and not b.pending.size():record.no_hostile_ticks+=1;row.no_hostile_ticks+=1
				m.tick()
				var count: int=b.enemies.size()
				record.peak_live=maxi(record.peak_live,count);row.peak_live=maxi(row.peak_live,count)
				if b.wave!=before_wave or b.phase=="defeat" or b.phase=="victory":
					record["end"]={"health":b.hp,"grain":b.food,"guards":b.guardians.size(),"plots":b.plots.duplicate(),"available_skill":b.commands_left}
					row.waves.append(record)
			_:break
	row.result=b.phase;row["hp"]=b.hp;row["leaks"]=b.report.leaks.size();row["coin_gain"]=m.state.profile.coins-initial.coins
	row.wall_ms=Time.get_ticks_msec()-clock
	print(id," ",rev," ",profile," ",policy," ",row.result," HP=",row.hp," sec=",row.ticks*.05," peak=",row.peak_live)
	return row

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name()!="headless":quit(2);return
	app=App.instantiate();root.add_child(app);await process_frame;app.set_process(false)
	var tune := OS.get_environment("GARDEN_TRIM_TUNE")
	if not tune.is_empty():
		for x in tune.split(","):
			var tested := play("G093",false,"A","split",-1 if x=="keep" else int(x))
			cases.append(tested)
		await _write(args[0])
		return
	var target := OS.get_environment("GARDEN_TRIM_STAGE")
	var evidence := OS.get_environment("GARDEN_TRIM_REUSE_BASELINES")
	var old_cases: Array = []
	if not evidence.is_empty():
		var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(evidence))
		if not archive is Dictionary or not archive.get("cases") is Array:
			expect(false,"baseline file unavailable")
			await _write(args[0])
			return
		old_cases=archive.cases
	for id: String in CASES:
		if not target.is_empty() and target!=id:continue
		for profile in ["A","C"]:
			for strategy in ["split","cross"]:
				var matches := old_cases.filter(func(c):return c.old and c.level==id and c.profile==profile and c.policy==strategy and c.rev==CASES[id])
				var original: Dictionary = play(id,true,profile,strategy) if matches.is_empty() else app.model.normalize(matches[0])
				var shorter := play(id,false,profile,strategy)
				var identical: Dictionary=original.initial.duplicate(true)
				if id=="G093":identical.food+=1
				expect(original.seed==shorter.seed and identical==shorter.initial,"matched seed / recorded local food exception "+id+"/"+profile+"/"+strategy)
				expect(shorter.result=="victory" and shorter.waves.size()==4,"ordinary short route remains winnable "+id+"/"+profile+"/"+strategy)
				expect(shorter.ticks<original.ticks and shorter.peak_live<=original.peak_live,"cut time without added crowding "+id+"/"+profile+"/"+strategy)
				if original.result=="victory":expect(original.coin_gain==shorter.coin_gain,"same grant "+id+"/"+profile+"/"+strategy)
				cases.append(original);cases.append(shorter)
	await _write(args[0])

func _write(path: String) -> void:
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"cases":cases},"  "));f.close()
	app.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
