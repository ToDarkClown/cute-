extends "res://tests/s7_guard_preview_test.gd"
## First five wins run the official authored waves at the original tick rate.
## Only the clock is driven directly. No fabricated victories, ranks or currency.
var trace := []

func finish_wave_live() -> bool:
	var m = app.model
	var b: Dictionary = m.state.battle
	if not m.start_wave():
		return false
	for i in 6000:
		if b.phase != "battle":
			break
		m.tick()
	for i in 8:
		if b.phase != "reward":
			break
		if not m.choose_upgrade(b.candidates[0], b.reward_queue[0].source):
			return false
	return b.phase in ["victory", "prep"]

func actual_progression() -> void:
	var m = app.model
	var routes := [[0,4,3,6],[2,3,0,1],[7,9,0,5],[9,7,0,1],[2,7,0,6]]
	for number in range(1,6):
		var id := "G%03d" % number
		app.new_mission(false,id)
		app.clear_notice()
		app.close_modal()
		await frames(4)
		var b: Dictionary = m.state.battle
		check(b.level == id and b.phase == "prep" and not m.can_recruit("longneck") and card("longneck").disabled, id + " locked on entry")
		if number == 5:
			check(m.state.profile.cleared.filter(func(s):return s.begins_with("G")).size() == 4 and "第5关" in card("longneck").get_node("RecruitCost").text.replace(" ", ""), "G005 still locked with four prior wins: " + str(m.state.profile.cleared) + card("longneck").tooltip_text)
			await shot("G005-before")
		for wave in 5:
			if b.phase != "prep":
				break
			for j in b.plots.size():
				if m.mature(j):
					m.farm(j)
				if b.plots[j] == -1:
					m.farm(j)
			for slot in routes[number-1]:
				if b.food >= 2 and b.guardians.size() < m.team_cap() and not b.guardians.any(func(unit): return unit.pad == slot):
					m.place("bigmouth",slot)
			if not finish_wave_live():
				break
		trace.append([id,b.phase,b.hp,b.leaks,b.wave,m.state.profile.coins])
		check(b.phase == "victory" and b.first_clear and id in m.state.profile.cleared and b.id in m.state.profile.settled and b.tree.is_empty(),id+" actual first victory, no talents "+str(trace.back()))
		if b.phase != "victory":
			return
	check(not m.can_recruit("longneck") and "longneck" in m.state.profile.campaign_recruits, "permission on profile only before continuing")
	app.show_result()
	await frames(8)
	var next: Button = app.modal_actions.find_child("ResultContinue", true, false)
	check(next != null and next.text == "下一关", "normal settlement next button")
	if next == null:
		return
	await shot("G005-cleared")
	await click(next)
	await frames(8)
	for btn in app.modal.find_children("*","Button",true,false):
		if btn.is_visible_in_tree() and btn.text == "进入布阵":
			await click(btn)
			break
	await frames(8)
	var b: Dictionary = m.state.battle
	check(b.level == "G006" and b.phase == "prep" and not card("longneck").disabled and m.can_recruit("longneck") and not m.can_recruit("fog"), "G006 via Next: longneck yes, fog no")
	if b.level != "G006":
		return
	var food: int = b.food
	var cost: int = m.stats("longneck").cost
	check(food == 6 and cost == 5, "G006 can afford five-food sentinel with six food")
	app.clear_notice()
	await shot("G006-available")
	await click(card("longneck"))
	await click_at(app.main_view.MAP_ORIGIN + m.pad_position(1))
	check(b.guardians.size()==1 and b.guardians[0].actor=="longneck" and b.food == food-cost and not b.started, "click recruits sentinel before first wave and charges once")
	await shot("G006-deployed")
	if b.guardians.is_empty():
		return
	var store = preload("res://scripts/garden_guard/save_store.gd").new()
	store.folder = "user://guard_curve_before_throw"
	check(store.save(m.state),"save normal first G006 preparation")
	var resumed = store.load_state()
	check(resumed is Dictionary and "longneck" in resumed.battle.campaign_recruits and resumed.battle.guardians[0].actor=="longneck" and resumed.profile.guardian_gate_carry_v1.is_empty(), "fresh eligibility and deployed unit survive reload")
	if resumed is Dictionary:
		m.state = resumed
		b = m.state.battle
	app.main_view.cancel_drag()
	check(finish_wave_live() and b.phase == "prep" and b.wave == 1, "G006 first wave before the first thrower")
	check(m.start_wave(), "start G006 second wave")
	var first := -1
	var launch := -1
	for i in 3600:
		if b.phase != "battle":
			break
		m.tick()
		if first < 0 and b.enemies.any(func(e):return e.actor=="shell_thrower"):
			first = b.tick
		if b.get("seed_projectiles",[]).size() > 0:
			launch = b.tick
			break
	trace.append(["G006",food,cost,first,launch])
	check(first >= 0 and launch > first and b.guardians[0].actor=="longneck","actual G006 wave 2 throw recorded "+str(trace.back()))

func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args() or not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/s5_s7_guard_curve_flow_test_"):
		quit(2)
		return
	output = OS.get_cmdline_user_args()[0]
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://guardian_unlock_flow"
	root.add_child(app)
	await frames(9)
	app.close_modal()
	app.model.state = app.model.fresh()
	app.model.state.settings.tutorial = false
	await actual_progression()
	var report := FileAccess.open(output, FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":checks.size(),"checks":checks,"failures":failures,"trace":trace}, "\t"))
	report.close()
	print("Guard flow ", trace, " failures ",failures)
	app.audio.stop_all()
	app.queue_free()
	await frames(3)
	quit(0 if failures.is_empty() else 1)
