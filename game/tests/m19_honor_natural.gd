extends SceneTree
## No forced wave, changed HP, gifted food, coins, talents or items. Seed only G001-003 access.
const Factory=preload("res://scripts/garden_guard/m14/factory.gd")
const Save=preload("res://scripts/garden_guard/m14/save_store.gd")
const Policy=preload("res://tests/m32_test_policy.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
var report:=""
var checks:Array=[]
var failures:Array=[]
var trace:Array=[]
var s=Save.new()
var m
func verify(v:bool,n:String)->bool:
	checks.append({"pass":v,"name":n})
	if not v:failures.append(n)
	return v
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()!="headless":quit(2);return
	for a:String in args:
		if a.is_absolute_path():report=a;break
	s.player_profile=true
	if report.is_empty() or s.Paths.roots(true).has("error"):quit(2);return
	Engine.set_meta("garden_guard_player",true)
	Engine.set_meta("garden_guard_m14_campaign",true)
	call_deferred("run")
func seed(mdl,gid:String)->bool:
	for prev in mdl.campaign.predecessors(gid):
		if prev not in mdl.state.profile.cleared:mdl.state.profile.cleared.append(prev)
		mdl.unlock_clear(prev)
	return true
func persist()->bool:return s.commit_model(m,str(m.state.battle.level))
func pad_for(actor:String)->int:
	if actor!="longneck":return Policy.score_pad(m,actor,"spread",0)
	var radius:float=m.stats(actor).radius
	var max_score:=-INF
	var best:=-1
	var roads:Array=[]
	for path:Array in m.m1_layout().paths:roads.append(Routes.expand(path))
	for pad:int in m.m1_layout().pad_to_cell.size():
		if not m.placement_error(actor,pad).is_empty():continue
		var pos:Vector2=m.pad_position(pad)
		var score:=0.0
		for road:Array in roads:
			for c:Array in road:
				if pos.distance_to(Policy.cell_(c))<=radius:score+=1
		for key:String in m.points:
			if int(m.left.get(key,0))>0 and pos.distance_to(m.points[key])<=radius-2:
				score+=13+250.0/maxf(1.0,float(m.left[key]))
		if score>max_score:max_score=score;best=pad
	return best
func normal()->void:
	var slot:Dictionary=s.open_slot("m19-natural")
	if not verify(slot.ok and not slot.exists,"isolated fresh bank"):return
	m=Factory.build("G004",seed)
	if not verify(m!=null,"real G004 loads"):return
	m.economy_persist=persist
	var b:Dictionary=m.state.battle
	var before:Dictionary=m.m19_honor_snapshot()
	var claimed_before:int=before.treasure.owned
	var prep_food:int=b.food
	var initial_coins:int=m.state.profile.coins
	for wi:int in m.level().waves.size():
		if b.phase!="prep":break
		var actions:Array=[]
		Policy.tend(m,wi,"spread",actions)
		# Cover one cache and the approach using an early real ranged recruit, then hold both roads.
		for step in 12:
			var live:Array=b.guardians.filter(func(g):return g.hp>0)
			var ranger_count:int=live.filter(func(g):return g.actor=="longneck").size()
			var front_count:int=live.filter(func(g):return g.actor=="bigmouth").size()
			var priorities:Array=["bigmouth","longneck"] if front_count<2 and ranger_count>0 else ["longneck","bigmouth"]
			var got:=false
			for actor:String in priorities:
				if actor not in m.state.profile.unlocked or not m.can_recruit(actor) or int(m.definition(actor).cost)>int(b.food):continue
				var pad:=pad_for(actor)
				if pad>=0 and m.place(actor,pad):actions.append(["recruit",actor,pad]);got=true;break
			if not got:break
		if not verify(m.start_wave(),"start real wave "+str(wi+1)):break
		var ticks:=0
		while b.phase=="battle" and ticks<8000:
			if ticks%25==0 and m.order=="":
				for key:String in ["box","hay","vault"]:
					if m.left.has(key) and m.left[key]>0 and m.command_box(b.id,b.wave,key):break
			m.tick();ticks+=1
		trace.append({"wave":wi+1,"actions":actions,"ticks":ticks,"phase":b.phase,"base_hp":b.hp,"food":b.food,"left":m.left.duplicate()})
		Policy.cards(self,m,"spread")
		b=m.state.battle
		if b.phase=="goal":
			Policy.tend(m,wi,"spread",actions);m.complete_goal()
	trace.append({"opening_food":prep_food,"coins_start":initial_coins,"final_phase":b.phase,"base_hp":b.hp,"coins_before_explicit_settle":m.state.profile.coins})
	if not verify(b.phase=="victory","normal G004 win (no forced outcomes)"):return
	# Some base model paths settle before tick() returns. Do not let an explicit duplicate redeem anything.
	if "G004" not in m.state.profile.cleared:m.settle()
	var after:Dictionary=m.m19_honor_snapshot()
	var count:int=after.treasure.owned-claimed_before
	var rows:Dictionary=m.state.profile.get("m14_rewards",{}).get("awards",{})
	var legitimate:Array=[]
	for key:String in rows:
		if key.begins_with("treasure/G004/"):legitimate.append({"id":key,"total":rows[key].total,"credited":rows[key].credited})
	trace.append({"honor_delta":count,"signed":legitimate,"coins_after":m.state.profile.coins,"cleared":after.graduation.cleared})
	verify("G004" in m.state.profile.cleared,"G004 actually recorded as clear")
	verify(count>0 and count==legitimate.size(),"cache actually broken, won, matched formal signed receipts")
	verify(persist(),"journal persisted")
	s.close_slot()
	slot=s.open_slot("m19-natural")
	if not verify(slot.ok and slot.exists,"reopen saved natural result"):return
	var fresh=Factory.build("G004",func(mdl,_gid):return s.apply_persistent(mdl,slot.payload))
	if verify(fresh!=null,"new model cold-read"):
		var cold:Dictionary=fresh.m19_honor_snapshot()
		verify(cold.treasure.owned==after.treasure.owned and cold.graduation.cleared==after.graduation.cleared,"earned collection survives fresh model and store reopen")
func run()->void:
	normal()
	s.close_slot()
	var f:=FileAccess.open(report,FileAccess.WRITE)
	if not f:quit(3);return
	f.store_string(JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"metrics":{"kind":"normal-grain G004 real battle, zero talents, only previous 3 level clears seeded","waves":trace}},"  "));f.close()
	print("M19 NATURAL ",checks.size()," / ",failures)
	quit(0 if failures.is_empty() else 1)
