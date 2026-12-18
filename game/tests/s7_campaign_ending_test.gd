extends SceneTree
## Test-only AppScene. Only our own viewport, our generated PCM and an isolated profile.
const Scene = preload("res://scenes/garden_guard/app.tscn")
const BasketTerminal = preload("res://scripts/garden_guard/s7_basket_terminal.gd")
const Cadence = preload("res://scripts/garden_guard/s7_campaign_cadence.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app: Node
var assertions := 0
var failures := []
var trace := []
var folder := ""
var native := false
var retry_point := Vector2.ZERO

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		print("FAIL: ", message)
		failures.append(message)

func frames(n := 3) -> void:
	for i in n:
		await process_frame

func capture(tag: String) -> void:
	if not native:
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(tag+".png")) == OK, tag+" on app viewport")

func key(pressed: bool, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = pressed
	e.echo = echo
	root.push_input(e, true)

func click(pressed: bool, point := Vector2(690,420)) -> void:
	var e := InputEventMouseButton.new()
	e.position = point
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	root.push_input(e, true)

func sample(won: bool) -> void:
	var name := "home" if won else "dusk"
	var pair := Cadence.streams(won)
	var mix := PackedFloat32Array()
	mix.resize(pair[1].data.size() >> 1)
	for i in 2:
		var voice: AudioStreamWAV = pair[i]
		var pcm := voice.data
		var peak := 0
		var n := pcm.size() >> 1
		var gain := .72 if i == 0 else .84
		for j in n:
			var value := pcm.decode_s16(j*2)
			peak = maxi(peak, absi(value))
			mix[j] += gain * value / 32768.0
		check(voice.loop_mode == AudioStreamWAV.LOOP_DISABLED and not voice.stereo and voice.mix_rate == 24000, name+" one-shot")
		check(peak > 1024 and peak < 31784 and absi(pcm.decode_s16(pcm.size()-2)) < 42, name+" clean tail and no clipping")
		if i == 1:
			check(is_equal_approx(voice.get_length(), 1.45 if won else 5.0), name+" music duration")
			if not won:
				# Every quarter-second carries signal, including the part after
				# the old cadence and the final release. No silence padding.
				var bins := []
				for section in 20:
					var energy := 0
					for frame in range(section*6000,(section+1)*6000):
						if frame < n:
							energy = maxi(energy,absi(pcm.decode_s16(frame*2)))
					bins.append(energy)
					check(energy>128, "Dusk audible PCM bin "+str(section))
				trace.append({"quarter_second_peaks":bins})
		check(voice.save_to_wav(folder.path_join(name+str(i)+".wav")) == OK, name+" local sample")
		trace.append({"voice":name+str(i),"peak":peak,"seconds":voice.get_length()})
	var mix_peak := 0.0
	for sample_value in mix:
		mix_peak = maxf(mix_peak, absf(sample_value))
	check(mix_peak > .1 and mix_peak < .98, name+" cue headroom")
	trace.append({"pair":name,"mix_peak":mix_peak})

func begin(id: String, index: int, reduced := false) -> Dictionary:
	var m = app.model
	for stage in m.campaign.ids().slice(0,m.campaign.positions[id]):
		if stage not in m.state.profile.cleared:
			m.state.profile.cleared.append(stage)
			m.unlock_clear(stage)
	m.state.settings.reduced_motion = reduced
	m.state.settings.main_speed_index = index
	m.state.settings.global_mute = reduced
	app.update_audio_mix()
	app.new_mission(false,id)
	app.clear_notice()
	await frames(4)
	check(m.state.battle.level == id and m.state.battle.phase == "prep" and not app.modal_open, "player entry "+id)
	check(app.speed == [1.0,1.5,2.0,3.0][index], "actual speed selector")
	return m.state.battle

# Keep the real last combat tick, loss accounting, wallet, card dispatcher and persistence.
# Only the setup is shortened: no prior waves and no waiting for the full spawn list.
func last_tick(b: Dictionary, won: bool) -> void:
	var m = app.model
	check(m.place("bigmouth", 0), "place on "+b.level)
	if won:
		b.wave = m.level().waves.size()-1
	app.start_or_resume()
	app.paused = true
	check(b.phase == "battle", "real wave started")
	if won:
		b.spawn_cursor = m.wave_queue().size()
	else:
		b.shield = 0
		b.goal.hp = [6,1]
		m.combat.spawn({"enemy":m.wave_queue()[0].enemy,"lane":1,"distance":m.path_length(1)})
	app.combat_step()
	# The genuine live victory transition now leaves the battlefield on screen
	# before the existing result cadence. Advance only this short presentation.
	if won and app.wave_outro_active():
		for frame in 20:
			app.advance_wave_outro(.10)
			if not app.wave_outro_active():break
	for choice in 4:
		if b.phase != "reward":
			break
		app.reward_ready_at = 0
		app.s4_menu.select_reward("",b.reward_queue[0].source)

func silence() -> bool:
	for voice in app.audio.outcome_tracks:
		if voice.playing:
			return false
	return true

func matrix(won: bool, index: int, shots := false) -> void:
	var id := "G003" if won else "G125"
	var b := await begin(id,index)
	var m = app.model
	var prior: int = m.state.profile.coins
	last_tick(b,won)
	var tag := id+"-"+str(app.speed)
	var fx = app.battle_result_effect
	var hidden := not native and root.mode == Window.MODE_MINIMIZED
	if hidden:
		# Dummy's headless window reports MINIMIZED. Keep production's visibility gate.
		# Exercise the isolated field component with exact campaign data, never a fake window.
		check(fx == null and not app.modal_open and not m.terminal_payment_pending,tag+" suppressed while minimized")
		fx = app.BattleResultEffect.new()
		app.root.add_child(fx)
		var points := PackedVector2Array()
		for guard in b.guardians:
			if guard.hp > 0:
				points.append(app.main_view.board.position + m.pad_position(guard.pad) - Vector2(0,25))
		fx.play(won, app.outcome_caption(b,won), app.main_view.board.get_rect(), app.outcome_targets(b,won),points,false,false)
	check(is_instance_valid(fx) and not app.modal_open,tag+" battle first, phase="+str(b.phase))
	if not is_instance_valid(fx):
		return
	var start: int = fx.started_usec
	var final := {}
	if native:
		# Production hides the field *before* synchronously constructing the sheet.
		# Observe that independent boundary instead of charging UI layout to the cue.
		fx.visibility_changed.connect(func():
			if not fx.visible and fx.closed:
				final.hidden = Time.get_ticks_usec()
				final.hidden_frame = Engine.get_process_frames()
		, CONNECT_ONE_SHOT)
	fx.finished.connect(func():
		final.elapsed = fx.elapsed
		final.ready = Time.get_ticks_usec()
		final.ready_frame = Engine.get_process_frames()
	, CONNECT_ONE_SHOT)
	var expected := 1.32 if won else 5.0
	var balance: int = m.state.profile.coins
	check(fx.won == won and fx.duration == expected and fx.targets.size()==1,tag+" field focus")
	var detail: String = fx.heading.get_node("Objective").text
	if won:
		check(b.phase=="victory" and b.report_saved and balance==prior+b.coins_earned and m.state.profile.settled.count(b.id)==1,tag+" credited before animation")
		check(fx.guards.size()>0 and detail.contains("守住全部"),tag+" actual survivors")
	else:
		check(m.defeat_pending() and b.goal.hp==[6,0] and balance==prior and not b.get("report_saved",false),tag+" real dual leak, no payout")
		var south: Vector2 = app.main_view.board.position + m.enemy_position({"lane":1,"distance":m.path_length(1)}) + BasketTerminal.FOCUS
		check(detail.contains("南粮筐") and fx.focus_point.distance_to(south)<.1,tag+" south only")
	if native:
		for i in 2:
			var player = app.audio.outcome_tracks[i]
			check(player.playing and player.stream == Cadence.streams(won)[i] and player.bus == app.audio.window_bus() and is_equal_approx(player.volume_linear,.72 if i == 0 else .84),tag+" cue bus "+str(i))
	else:
		check(silence(),"headless no output")
		fx.set_process(false)
	if not won:
		check(fx.heading.modulate.a == 1.0 and fx.heading.get_node("Objective").visible, tag+" reason starts on first frame")
	if not hidden:
		if not won:
			click(true)
			check(app.battle_result_effect == fx and not app.modal_open,tag+" click that led to defeat cannot skip")
		key(true,true)
		click(false)
		app.play_battle_result()
		check(app.battle_result_effect == fx and not app.modal_open,tag+" no held repeat, release or duplicate creation")
	var frame_dt := 0.0
	var elapsed := 0.0
	var observed := false
	var late := false
	for n in 1800:
		if not is_instance_valid(fx) or fx.closed:
			break
		if not native:
			fx.advance_to(fx.elapsed + 1.0/60.0)
		else:
			await process_frame
		if not is_instance_valid(fx):
			break
		frame_dt = maxf(frame_dt,fx.elapsed-elapsed)
		elapsed = fx.elapsed
		if not observed and elapsed >= .49:
			observed = true
			check(fx.heading.modulate.a>.95 and not app.modal_open and (hidden or not app.resource_badges.visible),tag+" field headline before receipt; no wallet float")
			if native:
				check(app.audio.duck_db < -9.5,tag+" music ducking")
			if shots:
				await capture(id+"-focus")
		if not won and not late and elapsed >= 4.66:
			late = true
			check(fx.heading.modulate.a == 1.0 and fx.heading.get_node("Objective").text == detail and not app.modal_open
				and m.defeat_pending() and m.state.profile.coins==prior, tag+" unchanged late reason and decision")
			if native:
				var tune: AudioStreamPlayer = app.audio.outcome_tracks[1]
				check(tune.playing and tune.stream == Cadence.streams(false)[1] and app.audio.duck_db < -9.5, tag+" late Dusk track and dip")
				trace.append({"late":elapsed,"speed":app.speed,"position":tune.get_playback_position()})
				if shots:
					await capture(id+"-late")
	check(won or late, tag+" late sample captured")
	var seconds: float = (final.get("hidden",start) - start)*.000001
	var sheet: float = (final.get("ready",start) - start)*.000001
	frame_dt = maxf(frame_dt,final.get("elapsed",elapsed)-elapsed)
	elapsed = final.get("elapsed",elapsed)
	trace.append({"level":id,"shots":shots,"speed":app.speed,"sim":elapsed,"wall":seconds if native else null,"sheet_ready":sheet if native else null,"layout_ms":(sheet-seconds)*1000.0 if native else null,"max_frame":frame_dt,"objective":detail})
	check(observed and elapsed >= expected - .001 and elapsed <= expected + frame_dt + .001,tag+" unscaled duration")
	if native:
		check(final.has("hidden") and seconds <= sheet and final.hidden_frame == final.ready_frame,tag+" sheet built on curtain frame")
	if native and not shots:
		check(seconds >= expected - .00001 and seconds <= expected + frame_dt + .012 and absf(seconds-elapsed)<.012,tag+" wall clock within one frame")
	if hidden:
		fx.queue_free()
		app.start_or_resume()
	check(app.modal_open and not is_instance_valid(app.battle_result_effect) and m.state.profile.coins == balance,tag+" one sheet")
	if shots:
		await frames()
		await capture(id+"-sheet")
		if not won:
			var retry = app.modal_actions.find_child("ResultRetryWave",true,false)
			if is_instance_valid(retry):
				retry_point = retry.get_global_rect().get_center()
	app.close_modal()
	app.start_or_resume()
	await frames(2)
	check(app.modal_open and app.battle_result_effect==null and m.state.profile.coins==balance,tag+" re-open without replay")
	app.close_modal()

func order(won: bool, reduced := false) -> void:
	var b := await begin("G035",3,reduced)
	var m = app.model
	var prior: int = m.state.profile.coins
	b.phase = "goal"
	b.goal_deferred = true
	b.wave = m.level().waves.size()
	b.harvest_count = 1
	b.plots.fill(-1)
	b.goal.shipped = b.mechanics.orders.duplicate()
	b.goal.shipped.leafy -= 1
	b.plot_crops[0] = "leafy"
	b.plots[0] = m.crop("leafy").main_waves
	app.start_or_resume()
	check(b.phase=="goal" and not app.modal_open and app.battle_result_effect==null and not b.get("report_saved",false),"last delivery still possible")
	if won:
		app.main_view.ship_plot(0)
	else:
		b.plots[0] = -1
		app.start_or_resume()
	var fx = app.battle_result_effect
	check(is_instance_valid(fx) and not app.modal_open,"G035 delivery resolved "+str(won))
	if not is_instance_valid(fx):
		return
	var detail: String = fx.heading.get_node("Objective").text
	if won:
		check(b.phase=="victory" and m.state.profile.coins==prior+b.coins_earned and detail.contains("已交齐"),"G035 actual shipment credited")
	else:
		check(m.defeat_pending() and m.state.profile.coins==prior and detail.contains(m.crop_name("leafy")+" 1 株") and fx.targets.is_empty(),"G035 shortage only, no arbitrary plot")
	var current: int = m.state.profile.coins
	if reduced:
		check(silence() and fx.reduced_motion and fx.duration==(.64 if won else 5.0) and fx.guardian_lift(1)==0,"static reduced, muted")
		await frames(3)
		check(fx.heading.position==fx.caption_at and fx.heading.scale==Vector2.ONE,"steady motion")
	else:
		await create_timer(.51).timeout
		await capture("G035-delivered" if won else "G035-short")
	if won:
		key(true)
		key(true,true)
		key(false)
	else:
		click(true)
		click(false)
	check(app.modal_open and fx.skipped and fx.closed and not is_instance_valid(app.battle_result_effect),"fresh press skips; release does not change action")
	fx.complete(false)
	app.finish_battle_result(b,b.phase,fx)
	await frames()
	if not won and not reduced:
		await create_timer(.17).timeout
		check(silence(), "early click releases the long loss track")
	check(app.modal_open and is_same(b,m.state.battle) and m.state.profile.coins==current,"redundant finish cannot settle twice")
	app.close_modal()

func click_retry_bounds() -> void:
	var b := await begin("G125",3,true)
	last_tick(b,false)
	var fx = app.battle_result_effect
	if not is_instance_valid(fx):
		check(false,"reduced loss click setup")
		return
	await frames(4)
	check(fx.reduced_motion and fx.duration==5.0 and fx.heading.position==fx.caption_at and silence(), "reduced loss stays static and muted")
	# Aim at the retry button measured on this exact level, not empty scenery.
	check(retry_point!=Vector2.ZERO,"valid real retry bounds")
	click(true,retry_point)
	check(app.modal_open and fx.skipped and app.battle_result_effect==null,"new press skips now")
	await frames()
	var action = app.modal_actions.find_child("ResultRetryWave",true,false)
	check(is_instance_valid(action) and action.get_global_rect().has_point(retry_point), "press hit the future retry footprint")
	click(false,retry_point)
	await frames()
	check(is_same(b,app.model.state.battle) and app.model.defeat_pending() and app.modal_open and not app.skip_release_click,"release must not press retry")
	app.close_modal()

func stale() -> void:
	var b := await begin("G125",0)
	last_tick(b,false)
	var fx = app.battle_result_effect
	if not is_instance_valid(fx):
		check(false,"stale setup")
		return
	check(app.model.retry_wave(),"retry same ID")
	var fresh: Dictionary = app.model.state.battle
	check(fresh.id == b.id and not is_same(fresh,b),"distinct battle object")
	fx.complete(false)
	check(not app.modal_open and app.battle_result_effect==null and silence(),"old callback cannot open a sheet over replay")
	await frames()
	last_tick(fresh,false)
	check(is_instance_valid(app.battle_result_effect),"new loss with same id plays on its own")
	# Change the snapshot before the animation can send its own completion.
	check(app.model.retry_wave(),"second live retry")
	await frames(2)
	check(app.battle_result_effect==null and app.played_ending.is_empty() and silence() and not app.modal_open,"new snapshot cancels old audio and animation")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args:
		quit(2)
		return
	folder = args[0].get_base_dir()
	native = DisplayServer.get_name() != "headless"
	sample(true)
	sample(false)
	app=Scene.instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	await frames(16)
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty() and app.typing_input.worker==null and not app.store.blocked,"isolated profile")
	app.model.state.settings.tutorial = false
	for won in [true,false]:
		for index in [0,1,3]:
			await matrix(won,index)
			if not failures.is_empty():
				break
		if not failures.is_empty():
			break
	if native and failures.is_empty():
		# Do not block the six timed runs on PNG compression and disk I/O.
		await matrix(true,0,true)
		await matrix(false,0,true)
		await order(true)
		await order(false)
		await order(true,true)
		await order(false,true)
		await click_retry_bounds()
		await stale()
	app.audio.stop_all()
	app.queue_free()
	await frames(4)
	var report := FileAccess.open(args[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"mode":"native / Dummy" if native else "headless / manual component clock","assertions":assertions,"failures":failures,"trace":trace},"\t"))
	report.close()
	print("ENDING ", assertions," checks, failures ",failures)
	quit(0 if failures.is_empty() else 1)
