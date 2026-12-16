extends SceneTree
const Rules := preload("res://scripts/garden_guard/s5_onboarding.gd")
const Model := preload("res://scripts/garden_guard/s5_model.gd")
var checks := 0
var failures := []
var done := {}
var m := Model.new()
var evidence := {}

func check(ok: bool, key: String) -> void:
	checks += 1
	if not ok: failures.append(key)

func seen(mark: String) -> bool: return done.has(mark)

func step(selected := "") -> String:
	return Rules.prep(m,selected,seen).get("id","")

func _initialize() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	for number in range(1,7):
		var id := "G%03d" % number
		if number>1: m.state.profile.cleared.append("G%03d"%(number-1))
		check(m.start_mission(false,id),"start "+id)
		var b: Dictionary = m.state.battle
		var queue := Rules.lanes(m)
		var before := JSON.stringify(m.state)
		var choice := Rules.recommend(m,"bigmouth",queue)
		var early := step()
		evidence[id] = {"step":early,"food":b.food,"lanes":queue,"waves":m.level().waves.size(),"recommended":choice.pad,"seed":b.seed,"cards":b.campaign_recruits}
		check(choice.pad >= 0 and m.placement_error("bigmouth",choice.pad).is_empty(),"legal "+id)
		check(choice == Rules.recommend(m,"bigmouth",queue) and JSON.stringify(m.state)==before,"deterministic, no writes "+id)
		check(m.tool_open("whistle_focus") == (number>=3),"actual Q gate "+id)
		check(m.tool_open("radish_aid") == (number>=4),"actual W gate "+id)
		check(m.can_recruit("longneck") == (number==6),"actual longneck gate "+id)
		if number == 1:
			check(early=="M01" and queue.size()==1 and b.food==4 and m.level().waves.size()==3,"G001 first screen")
			check(step("healer")=="healer_first" and step("bigmouth")=="M02" and step()=="M01","choose or cancel")
			check(not m.start_wave() and step()=="M01","failed start does not advance")
			var spare := 1 if choice.pad == 0 else 0
			check(m.place("bigmouth",spare) and step()=="M03","other legal pad recognized")
			check(Rules.recommend(m,"bigmouth",queue).pad!=spare,"no occupied pad")
			check(m.recall(b.guardians[0].id) and step()=="M01","recall last attacker")
			b.food=0
			check(step()=="harvest","need food, mature crop")
			b.plots[0]=-1
			check(step()=="shortage","need food, no harvest")
		if number == 2:
			check(queue.size()==2 and early=="lanes","G002 introduces double lane")
			for i in 2:
				var lane := Rules.uncovered(m,queue)
				if lane < 0: break
				var best := Rules.recommend(m,"bigmouth",[lane])
				check(best.pad>=0 and m.place("bigmouth",best.pad),"can guard each lane")
			check(step()!="lanes","stop when covered")
			b.guardians[0].hp-=1
			b.food=6
			check(step()=="heal","actual injury and available healer")
		if number in [3,4]:
			check(m.place("bigmouth",choice.pad) and m.start_wave(),"new fight "+id)
			check(Rules.skill(m,seen).is_empty(),"no fake targets "+id)
			for i in 300:
				m.tick()
				if not b.enemies.is_empty(): break
			check(Rules.skill(m,seen).get("id")=="whistle_focus","Q has target "+id)
			if number == 4:
				done.whistle_focus=true
				b.guardians[0].hp-=1
				check(Rules.skill(m,seen).get("id")=="radish_aid","W has wound")
			b.commands_left=0
			check(Rules.skill(m,seen).is_empty(),"depleted "+id)
		if number == 6:
			done.harvest=true
			done.leafy=true
			check(step()=="longneck","first actual longneck")
			b.wave=1
			check(step()=="thrower","actual投手")
			b.wave=2
			check(step()!="thrower","past投手")
	done.heal=true
	for entry in [[11,"fog"],[31,"mushroom"],[41,"deepseek"],[61,"claude"],[81,"bell"]]:
		var id := "G%03d" % entry[0]
		for earlier in range(1,entry[0]):
			var previous := "G%03d" % earlier
			if previous not in m.state.profile.cleared: m.state.profile.cleared.append(previous)
		check(m.start_mission(false,id),"open "+id)
		var b:Dictionary=m.state.battle
		if entry[1]=="bell":
			check(m.place("bigmouth",Rules.recommend(m,"bigmouth",Rules.lanes(m)).pad),"bell has a peer")
		check(step()==entry[1],"newest available introduction "+id+" got "+step())
		if entry[1]=="bell" or entry[1]=="deepseek":
			b.form="bell_calm" if entry[1]=="bell" else "deepseek_pool"
			var actual: String=Rules.prep(m,"",seen).get("copy","")
			check(("护盾" if entry[1]=="bell" else "球印") in actual,"real form "+id)
	for bad in ["guide1.new",null,["guide1.new","guide1.new"],["guide1.M04"],["guide1.new","guide1.garbage"],["guide1.new",false],["x".repeat(65)]]:
		check(not Rules.valid_list(bad),"reject malformed tutorial list: "+str(bad))
	for former in [[],["unknown"],["guide2.new"]]:
		check(Rules.valid_list(former) and Rules.resume(former).is_empty(),"preserve unknown inactive")
	var all_steps:=Rules.KEYS.map(func(k):return "guide1."+k)
	check(Rules.valid_list(all_steps) and Rules.resume(all_steps).size()==Rules.KEYS.size(),"bounded full set")
	var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	var result := {"assertions":checks,"failures":failures,"evidence":evidence}
	out.store_string(JSON.stringify(result,"  "))
	out.close()
	print(JSON.stringify(result))
	quit(int(not failures.is_empty()))
