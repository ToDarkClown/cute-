extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Rule=preload("res://scripts/garden_guard/s7_counterraid.gd")
var checks:=0
var failures:Array=[]
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures.append(msg)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name()!="headless":quit(2);return
	var m:=Model.new()
	var store:=Store.new()
	store.folder="user://s7_g270_r4_replay"
	var old:Dictionary=m.campaign.base_level("G270",4)
	ck(not old.is_empty() and m.Campaign.validate(old)=="","archived r4 loads as an original configuration")
	for i in range(1,270):
		var id:="G%03d"%i
		m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	m.campaign.cached_levels["G270"]=old
	ck(m.start_mission(false,"G270"),"replay archived official level as normal mission")
	m.campaign.cached_levels.erase("G270")
	var b:Dictionary=m.state.battle
	# Fixture is an older active mission initialized from the shipped r4
	# snapshot. Reconstruct its old already-installed marker, not r5 entries.
	b.counterraid_choice=""
	for wave in 2:
		var controls:=[["mushroom",5],["bigmouth",8],["healer",6],["healer",9],["longneck",7],["mushroom",4],["bigmouth",9],["longneck",6],["bigmouth",3],["longneck",2]]
		for i in b.plots.size():
			if m.mature(i):m.farm(i)
			if b.plots[i]<0:m.farm(i)
		for pair in controls:m.place(pair[0],pair[1])
		ck(m.start_wave(),"start old wave "+str(wave+1))
		for i in 5000:
			if b.phase!="battle":break
			m.tick()
		while b.phase=="reward" and not b.reward_queue.is_empty():m.decline_balance_reward(b.reward_queue[0].source)
		b=m.state.battle
	ck(Rule.awaiting(b) and b.wave==2,"reached actual third wave from r4")
	ck(Rule.choose(m,"north"),"send to old north")
	ck(store.save(m.state),"persist archived r4 in flight: "+store.error)
	var loaded:Variant=store.load_state()
	var kept:Array=[]
	ck(loaded is Dictionary and loaded.get("battle",{}).get("counterraid_order")=="north" and loaded.battle.balance_level.content_revision==4,"reload retained old order and content revision: "+store.error)
	if loaded is Dictionary and loaded.has("battle") and loaded.battle.get("counterraid_order","")=="north":
		m.state=loaded
		ck(Rule.arrive(m),"archived team arrives from reloaded order")
		kept=m.wave_queue().filter(func(row):return row.get("counterraid_group","")=="south").map(func(row):return row.enemy)
		ck(kept==["clover_medic","clover_medic"],"archived queue keeps two medicine foes, not new moles")
		ck(store.save(m.state),"persist original dispatch resolution: "+store.error)
		var after:Variant=store.load_state()
		ck(after is Dictionary and after.get("battle",{}).get("counterraid_choice")=="north" and after.battle.balance_level.content_revision==4,"resolved old revision reloads: "+store.error)
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"retained_south":kept},"  "));f.close()
	quit(0 if failures.is_empty() else 1)
