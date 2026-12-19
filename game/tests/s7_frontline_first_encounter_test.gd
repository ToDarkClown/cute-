extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Scout=preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
const STAGE="G010"
const FRONT: Array=[["bigmouth",5],["longneck",1],["bigmouth",0],["longneck",7]]
const REAR: Array=[["bigmouth",4],["longneck",7],["bigmouth",3],["longneck",2]]
var checks:=0
var errors:Array=[]
var samples:Array=[]
func _initialize() -> void: main.call_deferred()
func ck(ok:bool,note:String) -> void:
	checks+=1
	if not ok:
		errors.append(note);push_error(note)
func ready_for(m,id:String) -> void:
	for prev in m.campaign.predecessors(id):
		if not prev in m.state.profile.cleared:
			m.state.profile.cleared.append(prev)
			m.unlock_clear(prev)
	m.install_campaign_recruits(m.state.profile)
func battle(id:String=STAGE, legacy:bool=false):
	var m=Model.new()
	ready_for(m,id)
	if legacy:m.campaign.cached_levels[id]=m.campaign.base_level(id,5)
	ck(m.start_mission(false,id),"official source entry "+id)
	m.campaign.cached_levels.erase(id)
	return m
func catalogue() -> void:
	var m=Model.new()
	var prior:Dictionary=m.campaign.base_level(STAGE,5)
	var present:Dictionary=m.campaign.base_level(STAGE)
	ck(not prior.is_empty() and prior.get("content_revision")==5 and not prior.has("frontline_outpost"),"archived G010 has old revision and no actor")
	ck(present.get("content_revision")==6 and Model.Campaign.validate(present).is_empty(),"world catalog picks valid new revision")
	if not present.has("frontline_outpost"):return
	var without:Dictionary=present.duplicate(true)
	without.erase("frontline_outpost");without.content_revision=5
	ck(without==prior and present.team_cap==4 and present.recipe.variants[0].paths.size()==2,"other data, cap and lanes preserved")
	for k in ["lane","position_ratio","hp","block","power","period_ticks","bonus"]:
		var bad:Dictionary=present.duplicate(true)
		bad.frontline_outpost[k]=999
		ck(not Model.Campaign.validate(bad).is_empty(),"authored bound rejects "+k)
	var old=battle(STAGE,true)
	var legacy:Dictionary=old.state.battle
	ck(legacy.balance_level.get("content_revision")==5 and not legacy.has("outpost") and Scout.teaching_target(old).is_empty(),"legacy new-from-snapshot lacks actor and teaching anchor")
	var store=Store.new();store.folder="user://g010-revision-five"
	ck(store.save(old.state),"write old official mission snapshot: "+store.error)
	var loaded=store.load_state()
	ck(loaded is Dictionary and not loaded.get("battle",{}).has("outpost"),"read old snapshot without adopting mechanic")
	if loaded is Dictionary and not loaded.is_empty():
		old.state=old.migrate(loaded)
		ck(old.start_mission(false,STAGE,"",false,true) and not old.state.battle.has("outpost"),"old whole-level retry stays old data")
	var cur=battle()
	var b:Dictionary=cur.state.battle
	ck(b.has("outpost") and b.outpost.get("spec",{})==present.frontline_outpost and b.guardians.is_empty(),"new rev freezes config, no player slot used")
	if not b.has("outpost"):return
	var anchor:Dictionary=Scout.teaching_target(cur)
	ck(anchor.get("kind")=="frontline_outpost" and anchor.lane==1 and anchor.position==Scout.point(cur) and anchor.optional,"guide data is a valid board anchor")
	var now=Store.new();now.folder="user://g010-revision-six"
	ck(now.save(cur.state),"write new mission snapshot: "+now.error)
	var snapshot=now.load_state()
	ck(snapshot is Dictionary and snapshot.get("battle",{}).get("outpost",{}).get("spec",{})==present.frontline_outpost,"roundtrip authored independently of catalog")
	var changed:Dictionary=cur.state.duplicate(true)
	changed.battle.outpost.spec.bonus+=1
	ck(not now.valid(changed),"save validator rejects divergent frozen config")
	ck(not battle("G009").state.battle.has("outpost") and not battle("G011").state.battle.has("outpost"),"neighbors do not gain the actor")
	var revisit=battle("G028")
	var q:Dictionary=revisit.state.battle
	ck(q.outpost.hp==110 and Scout.reward(q.outpost)==900 and Scout.claim_key(q)==Scout.CLAIM and Scout.teaching_target(revisit).is_empty(),"G028 unchanged and independent")
	var old_revisit:Dictionary=revisit.state.duplicate(true)
	old_revisit.battle.outpost.erase("spec");old_revisit.battle.outpost.rev=1
	ck(now.valid(old_revisit),"legacy G028 rev1 continues validating")
func play(lineup:Array, mode:String) -> void:
	var m=battle(STAGE,mode=="before")
	var b:Dictionary=m.state.battle
	if mode!="before" and not b.has("outpost"):
		ck(false,"authored actor present")
		return
	var tick_count:=0
	var walls:=0
	var in_wave_gain:=0
	var states:Array=[]
	for _i in range(30000):
		if b.phase in ["victory","defeat"]:break
		match b.phase:
			"prep":
				for j in b.plots.size():
					if m.mature(j):m.farm(j)
					if b.plots[j]<0:m.farm(j)
				for placement in lineup:m.place(placement[0],placement[1])
				if not m.start_wave():break
			"wave_success":break
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			"battle":
				var before_hp: int=b.get("outpost",{}).get("hp",0)
				m.tick();tick_count+=1
				if b.phase=="battle":
					in_wave_gain+=maxi(0,int(b.get("outpost",{}).get("hp",0))-before_hp)
					walls=maxi(walls,b.enemies.filter(func(e):return e.get("outpost_held",false)).size())
				else:
					states.append({"wave":b.wave,"hp":b.get("outpost",{}).get("hp",0),"recovery":b.get("outpost",{}).get("recovery_amount",0),"goal":b.hp})
			_:break
	var gained: int=b.get("economy_quote",{}).get("outpost",0)
	samples.append({"mode":mode,"result":b.phase,"granary":b.hp,"outpost":b.get("outpost",{}).get("hp",-1),"waves":states,"ticks":tick_count,"award":gained,"contact_max":walls,"mid_wave_heal":in_wave_gain,"guards":b.guardians.map(func(g):return [g.actor,g.pad,g.hp])})
	ck(b.phase=="victory","four authored waves cleared "+mode)
	if mode=="protect":
		ck(gained==180 and m.state.profile.get(Scout.claim_key(b),false) and not m.state.profile.has(Scout.CLAIM),"separate bounded protection bonus")
		var coins: int=m.state.profile.coins
		ck(not m.settle() and m.state.profile.coins==coins,"repeating settlement does not credit")
		ck(m.start_mission(false,STAGE),"replay official stage")
		b=m.state.battle;b.phase="victory";b.goal.result="success"
		ck(m.settle() and b.economy_quote.get("outpost",0)==0,"protection replay gets no second bonus")
	if mode=="abandon":
		ck(gained==0 and b.outpost.hp==0 and b.hp>0,"normal warehouse clear after outpost falls")
	ck(walls<=1 and in_wave_gain==0,"single block and no in-wave heal")
func main() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args:quit(2);return
	catalogue()
	play(REAR,"before")
	play(FRONT,"protect")
	play(REAR,"abandon")
	var output:=FileAccess.open(args[0],FileAccess.WRITE)
	output.store_string(JSON.stringify({"checks":checks,"failures":errors,"samples":samples},"  "))
	output.close()
	print("G010 FRONTLINE ",checks," / ",errors," ",samples)
	quit(0 if errors.is_empty() else 1)
