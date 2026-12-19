extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Scout=preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
var n:=0
var bad:Array=[]
var runs:Array=[]
func _initialize() -> void: run.call_deferred()
func ck(ok:bool,msg:String) -> void:
	n+=1
	if not ok: bad.append(msg);push_error(msg)
func stage(id:String="G028"):
	var m=Model.new()
	m.state.profile.cleared.assign(m.campaign.predecessors(id));m.install_campaign_recruits(m.state.profile)
	ck(m.start_mission(false,id),"start "+id)
	return m
func direct() -> void:
	var m=stage();var b:Dictionary=m.state.battle;var s:Dictionary=b.outpost
	ck(not stage("G027").state.battle.has("outpost"),"G027 unaffected")
	ck(not stage("G029").state.battle.has("outpost"),"G029 unaffected")
	ck(b.guardians.is_empty() and b.team_cap==m.level().team_cap,"free ally does not fill a slot or change cap")
	var old=m.state.duplicate(true);old.battle.erase("outpost");old.battle.erase("wave_checkpoint")
	var store=Store.new();store.folder="user://outpost-disk"
	ck(store.valid(old),"legacy save with no field remains legal: "+store.error)
	var legacy=Model.new();legacy.state=legacy.migrate(old)
	ck(legacy.start_mission(false,"G028","",false,true) and not legacy.state.battle.has("outpost"),"legacy restart stays legacy")
	ck(m.place("bigmouth",3),"placed player first");m._remember_wave_start()
	ck(m.start_wave(),"start pilot wave")
	for x in [0,1,2]:
		m.combat.spawn({"enemy":"slime","lane":1,"distance":s.at-10+x})
	var ground:Array=b.enemies.duplicate()
	m.combat.spawn({"enemy":"slime","lane":0,"distance":s.at})
	m.combat.spawn({"enemy":"slime","lane":1,"distance":s.at})
	b.enemies.back().burrow_state="underground"
	var attacks:Array=[]
	Scout.step(m.combat,b,attacks)
	ck(b.enemies.filter(func(e):return e.get("outpost_held",false)).size()==2,"exactly two of three nearby allies held")
	ck(not b.enemies[-1].get("outpost_held",false) and not b.enemies[-2].get("outpost_held",false),"other lane and underground are untouched")
	var prior:int=ground[0].hp
	for _t in range(Scout.HIT_FRAME):Scout.step(m.combat,b,attacks)
	ck(attacks.size()==2,"impact frame releases two genuine attacks")
	for a in attacks:m.combat.apply_attack(a,{})
	ck(ground[0].hp<prior,"melee reduces real enemy HP")
	var first:int=s.start
	for _t in range(Scout.PERIOD-Scout.HIT_FRAME):Scout.step(m.combat,b,[])
	ck(s.start-first==Scout.PERIOD,"fixed 26-tick cadence")
	var saved=m.state.duplicate(true);saved.battle.enemies.clear()
	ck(store.save(saved),"save through production store at outpost tick: "+store.error)
	var from_disk=store.load_state()
	ck(from_disk is Dictionary and from_disk.battle.outpost==saved.battle.outpost,"disk preserves hp/attack clock")
	var invalid:Dictionary=saved.duplicate(true);invalid.battle.outpost.hp=-1
	ck(not store.valid(invalid),"reject invalid health")
	s.hp=1;ground[0].outpost_swing=0;ground[1].outpost_swing=0
	Scout.receive(m.combat,b)
	ck(s.hp==0 and b.phase=="battle" and b.hp==10 and b.enemies.all(func(e):return not e.get("outpost_held",false)),"fall releases all, does not fail")
	b.hp=0;m.tick()
	ck(m.can_retry_wave() and m.retry_wave() and m.state.battle.outpost.hp==Scout.HP and m.state.battle.outpost.recovery_wave==0,"wave retry restores initial HP without new recovery")
func economic() -> void:
	var m=stage();var b:Dictionary=m.state.battle;var p:Dictionary=m.state.profile
	var opening:int=p.coins; b.outpost.hp=0;b.outpost.fell=b.outpost.clock;b.phase="victory";b.goal.result="success"
	ck(m.settle() and not p.has(Scout.CLAIM) and b.coins_earned==b.economy_quote.base+b.economy_quote.chapter+b.economy_quote.replay,"lost outpost still pays regular base")
	ck(m.start_mission(false,"G028"),"return to win bonus after a normal clear");b=m.state.battle
	b.outpost.hp=1;b.phase="victory";b.goal.result="success"
	ck(m.settle() and p.get(Scout.CLAIM,false) and b.economy_quote.outpost==Scout.BONUS and b.coins_earned==b.economy_quote.base+b.economy_quote.chapter+b.economy_quote.replay+Scout.BONUS,"1 HP gives full incremental bonus")
	opening=p.coins;ck(not m.settle() and p.coins==opening,"same result cannot pay twice")
	var store=Store.new();store.folder="user://outpost-claim"
	ck(store.save(m.state),"settlement ledger writes to production store: "+store.error)
	var saved=store.load_state();ck(saved is Dictionary and saved.profile.get(Scout.CLAIM,false),"claim survives reload")
	if saved is Dictionary and not saved.is_empty():m.state=m.migrate(saved)
	ck(m.start_mission(false,"G028"),"new replay after disk reload")
	b=m.state.battle;b.phase="victory";b.goal.result="success"
	ck(m.settle() and not b.economy_quote.has("outpost"),"replay gives no duplicate bonus")
func payment_failure() -> void:
	var m=stage();var b:Dictionary=m.state.battle
	b.phase="victory";b.goal.result="success"
	var initial:int=m.state.profile.coins
	m.economy_persist=func():return false
	ck(not m.settle() and not m.state.profile.has(Scout.CLAIM) and m.state.profile.coins==initial,"failed disk transaction rolls both regular award and bonus back")
	m.economy_persist=Callable()
	ck(m.settle() and m.state.profile.get(Scout.CLAIM,false) and m.state.battle.economy_quote.outpost==900,"same failed settlement can retry and credit once")
func healing_rules() -> void:
	var m=stage()
	var b: Dictionary=m.state.battle
	var scout: Dictionary=b.outpost
	ck(m.place("healer",5) and m.place("bigmouth",11) and m.place("healer",1),"two medics and a regular guardian")
	if b.guardians.size()!=3:return
	var medic: Dictionary=b.guardians[0]
	var guard: Dictionary=b.guardians[1]
	if not "radish_aid" in m.state.profile.tools:m.state.profile.tools.append("radish_aid")
	ck(m.equip_tools(["radish_aid",""]) and m.start_wave(),"equip real soup and start wave")
	b.food=12
	scout.hp=40
	var queued: Array=[]
	m.combat.guardians([],queued)
	ck(queued.is_empty() and scout.hp==40 and medic.cooldown==0,"live healthy medics ignore wounded front outpost")
	guard.hp-=8
	m.combat.guardians([],queued)
	ck(queued.any(func(h):return h.to==guard.id),"normal guard treatment still queued")
	var hurt: int=guard.hp
	m.combat.settle_heals(queued)
	ck(guard.hp>hurt and scout.hp==40,"both physicians still heal team but not outpost")
	ck(not m.use_tool("radish_aid",Scout.point(m),Scout.NPC_ID) and scout.hp==40,"soup cannot select outpost")
	guard.hp-=9
	hurt=guard.hp
	ck(m.use_tool("radish_aid",m.pad_position(guard.pad),guard.id) and guard.hp>hurt and scout.hp==40,"soup still heals own guard")
	Scout.recover_after_wave(b)
	ck(scout.hp==40 and scout.recovery_wave==0,"running or failed wave may not self-heal")
	var old:Dictionary=m.state.duplicate(true)
	old.battle.outpost.erase("recovery_wave")
	old.battle.outpost.erase("recovery_amount")
	old.battle.outpost.heal_left=4
	old.battle.outpost.healed=0
	var store=Store.new();store.folder="user://outpost-rest"
	ck(store.valid(old) and store.save(old),"old medic-budget save still valid")
	var legacy: Dictionary=store.load_state()
	ck(legacy.get("battle",{}).get("outpost",{}).get("hp",0)==40 and not legacy.battle.outpost.has("recovery_wave"),"old active save stays at existing health")
	m.finish_wave()
	ck(b.wave==1 and b.phase!="battle" and scout.hp==49 and scout.recovery_wave==1 and scout.recovery_amount==9,"successful wave heals exactly once before next checkpoint")
	m.finish_wave()
	Scout.recover_after_wave(b)
	ck(scout.hp==49,"duplicate transition may not heal again")
	ck(b.phase in ["prep","reward"],"wave rest is eligible for the next-boundary checkpoint")
	Scout.recover_after_wave(b)
	ck(scout.hp==49,"resuming an intermission cannot stack recovery")
	if b.phase=="reward":ck(m.choose_upgrade(b.candidates[0],b.reward_queue[0].source),"pick real wave reward")
	ck(m.start_wave() and scout.hp==49,"starting following wave does not also heal")
	scout.hp=1
	b.hp=0
	m.tick()
	Scout.recover_after_wave(b)
	ck(b.phase=="defeat" and scout.hp==1 and scout.recovery_wave==1,"actual defeat never triggers recovery")
	ck(m.retry_wave() and m.state.battle.outpost.hp==49 and m.state.battle.outpost.recovery_wave==1,"wave retry restores exact post-wave HP without second heal")
	var broken: Dictionary=m.state.duplicate(true)
	broken.battle.outpost.recovery_wave=99
	ck(not store.valid(broken),"impossible future recovery ledger rejected")
func final_recovery() -> void:
	for hp in [0,100,108,110]:
		var m=stage();var b: Dictionary=m.state.battle
		ck(m.place("bigmouth",5) and m.start_wave(),"final wave transition fixture")
		b.wave=m.level().waves.size()-1
		for i in b.wave:b.grown_waves.append(i)
		b.outpost.hp=hp
		if hp==0:b.outpost.fell=0
		m.finish_wave()
		var gain:=mini(Scout.REST_HP,Scout.HP-hp) if hp>0 else 0
		ck(b.phase=="victory" and b.outpost.hp==hp+gain and b.outpost.recovery_amount==gain,"final wave caps and never revives "+str(hp))
		ck((b.economy_quote.get("outpost",0)==Scout.BONUS)==(hp>0),"final healing cannot affect survivor bonus "+str(hp))
		var earned: int=m.state.profile.coins
		Scout.recover_after_wave(b);m.finish_wave()
		ck(not m.settle() and m.state.profile.coins==earned and b.outpost.hp==hp+gain,"no duplicate final wave recovery or payout "+str(hp))
func natural(front:bool, use_healer:bool = true, custom: Array = [], label: String = "") -> void:
	var m=stage();var b:Dictionary=m.state.battle
	var lineup:Array=[["longneck",1],["bigmouth",3],["healer",5],["longneck",7],["bigmouth",0],["longneck",6]] if front else [["longneck",7],["bigmouth",3],["healer",2],["longneck",9],["bigmouth",6],["longneck",10]]
	if not custom.is_empty():lineup=custom
	if not use_healer:lineup=lineup.filter(func(a):return a[0]!="healer")
	var gain_total:=0
	var mid_wave_gain:=0
	var waves: Array=[]
	var tracking_wave: int=-1
	var low: int=b.outpost.hp
	var elapsed:=0;var safety:=0;var actual:Array=[]
	while b.phase not in ["victory","defeat"] and safety<60000:
		safety+=1
		match b.phase:
			"prep":
				for i in range(b.plots.size()):
					if m.mature(i):m.farm(i)
					if b.plots[i]<0:m.farm(i)
				for pair in lineup:
					if m.place(pair[0],pair[1]):actual.append(pair)
				if not m.start_wave():break
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			"battle":
				if tracking_wave!=b.wave:
					tracking_wave=b.wave
					low=b.outpost.hp
				var before: int=b.outpost.hp
				m.tick();elapsed+=1
				if b.phase=="battle":
					low=mini(low,b.outpost.hp)
					mid_wave_gain+=maxi(0,b.outpost.hp-before)
				else:
					var restored: int=b.outpost.get("recovery_amount",0) if b.outpost.get("recovery_wave",0)==tracking_wave+1 else 0
					gain_total+=restored
					low=mini(low,b.outpost.hp-restored)
					waves.append({"wave":tracking_wave+1,"healed":restored,"min_hp":low,"end_hp":b.outpost.hp})
					if label=="mouth first" and tracking_wave==0 and b.phase in ["prep","reward"]:
						var store=Store.new();store.folder="user://outpost-rest-after-real-wave"
						var did_save: bool=store.save(m.state)
						ck(did_save,"persist real first wave intermission: "+store.error)
						if did_save:
							var saved: Dictionary=store.load_state()
							ck(saved.get("battle",{}).get("outpost",{}).get("recovery_wave")==1 and saved.battle.outpost.hp==b.outpost.hp,"disk records restored HP and wave")
							if not saved.is_empty():
								var a_hp: int=saved.battle.outpost.hp
								Scout.recover_after_wave(saved.battle)
								ck(saved.battle.outpost.hp==a_hp,"loaded recovery is not applied a second time")
			_:break
	runs.append({"front":front,"phase":b.phase,"outpost":b.outpost.hp,"landed":b.outpost.landed,"clock":elapsed,"granary":b.hp,"lineup":actual,"label":label,"medic":use_healer,"healed_total":gain_total,"mid_wave_gain":mid_wave_gain,"waves":waves})
	if custom.is_empty():
		ck(b.phase=="victory","actual 5-wave familiar plans can clear: "+str(front))
		if not front:ck(b.outpost.hp==0 and b.hp==10,"optional failure keeps full warehouse")
	ck(mid_wave_gain==0 and waves.all(func(w):return w.healed<=Scout.REST_HP),"recovery only at wave end, "+label)
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args:quit(2);return
	direct();economic();payment_failure();healing_rules();final_recovery()
	natural(true)
	natural(false)
	natural(true,false)
	natural(true,false,[["bigmouth",5],["longneck",1],["bigmouth",3],["longneck",11],["longneck",7],["bigmouth",8]],"mouth first")
	natural(true,false,[["longneck",5],["longneck",1],["bigmouth",3],["longneck",11],["longneck",7],["bigmouth",8]],"double fire")
	natural(true,true,[["longneck",5],["bigmouth",1],["bigmouth",3],["healer",11],["longneck",7],["longneck",6]],"close fire")
	natural(true,true,[["longneck",5],["bigmouth",3],["healer",1],["longneck",11],["longneck",7],["bigmouth",8]],"fire + late healer")
	natural(true,true,[["longneck",1],["healer",5],["bigmouth",10],["healer",11],["longneck",5],["longneck",7]],"stacked medics")
	natural(true,true,[["bigmouth",5],["bigmouth",0],["longneck",1],["healer",11],["longneck",7],["longneck",6]],"intercept ahead + supporting medic")
	natural(true,false,[["bigmouth",5],["bigmouth",0],["longneck",1],["bigmouth",11],["longneck",7],["longneck",6]],"intercept ahead without medic")
	var by_label: Dictionary={}
	for run_data in runs:by_label[run_data.label]=run_data
	var protected_plan: Dictionary=by_label["mouth first"]
	ck(protected_plan.phase=="victory" and protected_plan.outpost>0 and protected_plan.healed_total>0 and protected_plan.mid_wave_gain==0,"active coverage can preserve outpost without a medic")
	ck(runs[1].phase=="victory" and runs[1].outpost==0 and runs[1].granary==10,"pure warehouse plan stays successful without protecting scout")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":n,"failures":bad,"runs":runs},"\t"));f.close()
	print("OUTPOST ",n," checks / ",bad.size()," failures; ",runs);quit(0 if bad.is_empty() else 1)
