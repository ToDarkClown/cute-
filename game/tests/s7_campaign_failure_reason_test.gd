extends "res://tests/s7_campaign_ending_test.gd"
## Actual terminal ticks or goal decisions. Only preceding waves and travel are shortened.
const Summary = preload("res://scripts/garden_guard/s7_campaign_result.gd")

func sample_loss(stage: String) -> void:
	var b := await begin(stage,3,true)
	var m = app.model
	if b.level != stage or b.phase != "prep":
		check(false, "entry stopped at "+str(b.level)+": "+app.store.error+" / "+m.last_error)
		return
	var coins: int = m.state.profile.coins
	var expected := ""
	var pieces: Array = []
	if stage in ["G025","G075"]:
		b.phase = "goal"
		b.wave = m.level().waves.size()
		b.goal_deferred = true
		b.harvest_count = 1
		b.plots.fill(-1)
		if stage=="G075":
			b.goal.shipped = {}
			expected = "订单未交齐"
			pieces = ["末波结束时","0 / 5 株"]
		else:
			expected = "收获不足"
			pieces = ["收获了 1 株","还差 1 株"]
		app.start_or_resume()
	else:
		check(m.place("bigmouth", 0),stage+" deploy")
		if stage=="G300":
			b.wave = m.level().waves.find_custom(func(w): return w.spawns.any(func(s):return s.get("boss",false)))
		elif stage=="G067":
			b.wave = m.level().waves.size()-1
			# The real start button autosaves the start of the wave. Restore the
			# destination index *before* that save, not just before the last hit.
			b.goal.cart.stop_index = b.wave
			b.goal.cart.distance = m.path_length(m.escort_lane()) * b.mechanics.escort.stops[b.wave-1].progress
		elif stage=="G001":
			b.wave = 2
		app.start_or_resume()
		app.paused = true
		check(b.phase=="battle",stage+" wave started")
		b.shield = 0
		b.spawn_cursor = m.wave_queue().size()
		match stage:
			"G001":
				b.hp = 1
				m.combat.spawn({"enemy":"slime","lane":0,"distance":m.path_length(0)})
				expected = "萝卜仓失守"
				pieces = ["第 3 波","第 1 路漏防","最后 1 点"]
			"G125":
				b.goal.hp = [1,6]
				m.combat.spawn({"enemy":"slime","lane":0,"distance":m.path_length(0)})
				expected = "北粮筐失守"
				pieces = ["第 1 波","耐久归零","南粮筐还剩 6 点"]
			"G067":
				var cart: Dictionary = b.goal.cart
				cart.distance = m.path_length(m.escort_lane())
				cart.wait_left = 1
				cart.hp = 1
				b.guardians[0].hp = 0
				m.combat.spawn({"enemy":"slime","lane":m.escort_lane(),"distance":cart.distance-12.0,"cart_hunter":true})
				b.enemies[0].cooldown = 0
				expected = "运菜车被破坏"
				pieces = ["第 3 波","耐久归零","已完成 2 / 3 站"]
			"G300":
				var spawn: Dictionary = m.wave_queue().filter(func(s):return s.get("boss",false))[0]
				m.combat.spawn(spawn)
				b.enemies[0].distance = m.path_length(b.enemies[0].lane)
				expected = "首领突破防线"
				pieces = ["第 4 波","古根召集者抵达了终点"]
		app.combat_step()
	check(m.defeat_pending() and b.phase=="defeat" and not b.get("report_saved",false)
		and not app.modal_open and m.state.profile.coins==coins,stage+" uncommitted loss")
	var committed: bool = app.flush_save()
	check(committed and not app.save_failure,stage+" isolated save: "+app.store.error)
	if not committed or app.save_failure:
		return
	var evidence := Summary.field_evidence(b)
	for token in pieces:
		check(token in evidence,stage+" expected "+str(token)+" in "+evidence)
	if stage=="G001":
		var stale: Dictionary = b.duplicate(true)
		stale.report.leaks[0].tick -= 1
		check("第 1 路" not in Summary.field_evidence(stale),stage+" no stale lane accusation")
		stale.report.leaks[0].tick += 1
		stale.report.leaks[0].amount = 0
		check("漏防" not in Summary.field_evidence(stale),stage+" absorbed is not damage")
	if stage=="G300":
		var no_event: Dictionary = b.duplicate(true)
		no_event.report.mechanics = []
		check("古根" not in Summary.field_evidence(no_event) and "终点" not in Summary.field_evidence(no_event), "no boss named from roster alone")
		var mismatch: Dictionary = b.duplicate(true)
		mismatch.mechanics.boss.id = "iron_shell"
		check("古根" not in Summary.field_evidence(mismatch) and "厚壳" not in Summary.field_evidence(mismatch), "no boss named on conflict")
	var tips := Summary.field_tips(m, b)
	check(tips.size() in [2,3] and tips[0] != tips[1],stage+" two distinct tactics")
	if stage in ["G025","G075"]:
		check(tips.size() == 2 and ("交货" if stage == "G075" else "收") in tips[1],stage+" crop advice, not upgrades")
	if stage == "G125":
		check("北粮筐" in tips[0] and "南粮筐" not in tips[0],stage+" actual lost basket")
	if stage == "G067":
		check("车" in tips[0],stage+" escort hint")
	if stage == "G300":
		check("援军" in tips[1] and "蘑菇投手" in tips[1],"summon tactics")
		check(tips.size() == 3 and "扎根" in tips[2] and "下次出征" in tips[2],"affordable talent for a fresh build")
		var profile: Dictionary = m.state.profile
		profile.coins = 0
		check(Summary.field_tips(m,b).size() == 2,"no unaffordable advice")
		profile.coins = 50000
		var specialty := Summary.field_tips(m,b)
		check(specialty.size() == 3 and "专精" in specialty[2] and "屹立" in specialty[2],"deployed guard specialty")
		profile.coins = coins
		var alternate: Dictionary = b.duplicate(true)
		alternate.mechanics.boss.id = "iron_shell"
		check("张壳" in Summary.field_tips(m,alternate)[1],"shell tactics")
		alternate.mechanics.boss.id = "furrow_ram"
		check("冲锋" in Summary.field_tips(m,alternate)[1],"charge tactics")
		alternate.phase = "victory"
		check(Summary.field_tips(m,alternate).is_empty(),"no defeat advice on wins")
		check(m.state.profile.coins == coins and Summary.field_tips(m,b) == tips,"read-only deterministic advice")
	var fx = app.battle_result_effect
	var hidden := not native and root.mode == Window.MODE_MINIMIZED
	if hidden:
		check(fx==null,"no real modal while minimized")
		fx = app.BattleResultEffect.new()
		app.root.add_child(fx)
		fx.play(false,app.outcome_caption(b,false),app.main_view.board.get_rect(),app.outcome_targets(b,false),
			PackedVector2Array(),true,true,evidence,tips)
	check(is_instance_valid(fx),stage+" effect")
	if not is_instance_valid(fx):
		return
	await frames(4)
	check(fx.reduced_motion and fx.duration==5.0 and fx.heading.modulate.a==1.0 and fx.heading.position==fx.caption_at,stage+" static visible")
	var last := Rect2()
	var words := PackedStringArray()
	for id in ["Headline","Objective","FailureEvidence"]:
		var label := fx.heading.get_node_or_null(id) as Label
		check(label!=null,stage+" label "+id)
		if label==null:
			continue
		var bounds := label.get_global_rect()
		var ink := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size"))
		check(label.is_visible_in_tree() and fx.field.encloses(bounds) and not last.intersects(bounds)
			and ink.x <= bounds.size.x and not fx.skip_hint.get_global_rect().intersects(bounds),stage+" fit "+id+" "+str(bounds))
		words.append(label.text)
		last = bounds
	var card := fx.heading.get_node_or_null("FailureTips") as Panel
	check(card != null,stage+" advice present")
	if card != null:
		var box := card.get_global_rect()
		check(card.mouse_filter == Control.MOUSE_FILTER_IGNORE and fx.field.encloses(box)
			and not box.intersects(last) and not box.intersects(fx.skip_hint.get_global_rect()),stage+" advice clear "+str(box))
		for i in tips.size():
			var line := card.get_node_or_null("Tip%d" % i) as Label
			check(line != null and line.text == tips[i] and line.is_visible_in_tree()
				and box.encloses(line.get_global_rect()) and not last.intersects(line.get_global_rect())
				and line.get_visible_line_count() == 1,stage+" advice fit "+str(i))
			if line != null:
				last = line.get_global_rect()
	var text := " / ".join(words)
	trace.append({"stage":stage,"screen":str(root.size),"text":text,"tips":Array(tips)})
	check(expected in text and evidence in text,stage+" field matches terminal record")
	if stage=="G075":
		for crop in b.mechanics.orders:
			check(m.crop_name(crop) in text,"all missing crops named "+crop)
	if native:
		await capture(stage+"-reason")
		click(true)
		click(false)
		await frames()
		check(app.modal_open and is_same(b,m.state.battle) and m.defeat_pending(),stage+" original summary")
		app.close_modal()
	else:
		if hidden:
			fx.queue_free()
		else:
			app.clear_battle_result()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args:
		quit(2)
		return
	folder = args[0].get_base_dir()
	native = DisplayServer.get_name() != "headless"
	app=Scene.instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	await frames(16)
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty() and app.typing_input.worker==null and not app.store.blocked,"isolated profile")
	app.model.state.settings.tutorial = false
	app.set_main_window_scale(.75)
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	await frames(8)
	if native:
		check(root.size==Vector2i(960,540),"native 960x540")
	for stage in ["G001","G025","G067","G075","G125","G300"]:
		await sample_loss(stage)
		if not failures.is_empty():
			break
	app.audio.stop_all()
	app.queue_free()
	await frames(4)
	var report := FileAccess.open(args[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"mode":"native" if native else "headless / component","assertions":assertions,"failures":failures,"trace":trace},"\t"))
	report.close()
	print("FAILURE REASONS ",assertions," checks, failures ",failures)
	quit(0 if failures.is_empty() else 1)
