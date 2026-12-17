extends SceneTree
## V4.1 专项：语音静音、按格计拍的演出节奏、统一收尾、开火车音画同步与预生成音频。
##
## 只读已提交的开奖快照，不重新开奖、不改概率、不写任何正式存档。
## Run: godot --path game --headless --script res://tests/s5_fruit_pace_test.gd -- <report.json>

const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const Voice = preload("res://scripts/garden_guard/s5_slot_voice.gd")
const Show = preload("res://scripts/garden_guard/s5_fruit_show.gd")

class VoiceQueueView extends View:
	func fruit_audio_enabled() -> bool:
		return true

var assertions := 0
var failures := PackedStringArray()
var app: Node
var view: Control
var pool := 0
var timeline: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	pool = int(Slots.Fruit.config.jackpot.seed)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_pace_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.main_view.hide()
	app.model.state.mode = "pet"
	app.model.state.profile.coins = 900000
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Slots.FRUIT):
		check(false, "fruit cabinet starts")
		_finish()
		return
	view = VoiceQueueView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.set_process_unhandled_key_input(false)
	view.preview_enabled = true
	await frames(4)
	check_voice_gate()
	check_lamp_routes_and_music()
	await check_every_award_pace()
	await check_compound_pace()
	await check_zero_payout()
	await check_train_sync()
	check_audio()
	_finish()

func _finish() -> void:
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "timeline": timeline}))
	output.close()
	for row in timeline:
		print("TIMELINE ", JSON.stringify(row))
	print("fruit pace ", assertions, " assertions, ", failures.size(), " failures")
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)

func bonus_stop() -> int:
	return int(Slots.Fruit.bonus.front())

## 用已提交的结果直接驱动表现层：不扣款、不入账、不写历史。
func snapshot(id: String, stop: int, path: Array = [], bets: Array = []) -> Dictionary:
	var stake_bets: Array = Slots.Fruit.EMPTY_BETS.duplicate() if bets.is_empty() else bets
	var result := Slots.Fruit.resolve({"rng": 7}, stake_bets, pool, stop, id, path)
	var a := Slots.new_game(Slots.FRUIT, 1)
	a.round_revision = 1
	a.spun = true
	a.stake = Slots.bet_total(stake_bets)
	Slots.apply_fruit_result(a, result)
	a.sample_name = id
	return a

func play(a: Dictionary) -> void:
	view.fruit_preview = a
	view.motion = "spin"
	view.elapsed = 0.0
	view.begin_fruit_round(a)

func full_bets() -> Array:
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets.fill(Slots.FRUIT_BET_STEP)
	return bets

# ---------------------------------------------------------------- 语音

## 三条冗余播报永久静音：判定在播放层，配置被改回 true 也不出声。
func check_voice_gate() -> void:
	var narrator := Voice.new()
	for id in ["lucky_lamp", "bonus_trigger", "congratulations"]:
		check(not narrator.enabled(id), id + " is permanently muted")
		check(narrator.stream(id) == null, id + " has no announcement stream")
	check(narrator.line("lucky_lamp") == "幸运送灯", "the award keeps its formal name")
	check(narrator.line("bonus_trigger") == "幸运派奖", "the muted notice keeps its text for documentation")
	check(narrator.path("bonus_trigger").ends_with("bonus_trigger.wav"),
		"the muted notice keeps a documented file slot")
	check(not ResourceLoader.exists(narrator.path("bonus_trigger")), "the muted recording is outside the runtime")
	# 反向证明：把三份真实录音塞回配置，播放层依然拦得住。
	Voice.cache.clear()
	var saved := {}
	for group in [Slots.Fruit.config.awards, Slots.Fruit.config.notices]:
		for id in group:
			saved[id] = [str(group[id].voice_path), group[id].get("voice_enabled")]
	Slots.Fruit.config.awards.lucky_lamp.voice_path = narrator.path("train")
	Slots.Fruit.config.awards.lucky_lamp.voice_enabled = true
	Slots.Fruit.config.notices.bonus_trigger.voice_path = narrator.path("small_apple")
	Slots.Fruit.config.notices.bonus_trigger.voice_enabled = true
	Slots.Fruit.config.notices.congratulations.voice_path = "res://assets/audio/s5/fruit_machine_v3/voice/jackpot.wav"
	Slots.Fruit.config.notices.congratulations.voice_enabled = true
	narrator = Voice.new()
	Voice.cache.clear()
	for id in ["lucky_lamp", "bonus_trigger", "congratulations"]:
		check(not narrator.enabled(id) and narrator.stream(id) == null,
			id + " stays muted even if the config is switched back on")
	for id in saved:
		var group: Dictionary = Slots.Fruit.config.awards if Slots.Fruit.config.awards.has(id) \
			else Slots.Fruit.config.notices
		group[id].voice_path = saved[id][0]
		if saved[id][1] == null:
			group[id].erase("voice_enabled")
		else:
			group[id].voice_enabled = saved[id][1]
	Voice.cache.clear()
	# 其余 21 条正式奖项录音必须都在、都能加载。
	var loaded := 0
	for id in Slots.Fruit.config.awards:
		if narrator.enabled(id):
			var clip := narrator.stream(id)
			check(clip != null and clip.get_length() > .2, id + " loads its delivered announcement")
			loaded += 1
	check(loaded == 21, "21 formal award recordings stay in service (%d)" % loaded)
	# 旧版「随机大图」录音没有被任何奖项注册。
	var legacy := str(Slots.Fruit.config.voice_directory).path_join("fruit_voice_random_big.wav")
	check(not ResourceLoader.exists(legacy), "the legacy random-big recording is outside the runtime")
	for id in Slots.Fruit.config.awards:
		check(not str(Slots.Fruit.config.awards[id].voice_path).ends_with("fruit_voice_random_big.wav"),
			id + " never falls back to the legacy random-big recording")
	# 幸运送灯：没有提示音、没有专属语音，也就不留任何等待时间。
	var round := snapshot("lucky_lamp", bonus_stop())
	play(round)
	check(view.voice_cues.is_empty(), "a lone lucky lamp queues no announcement at all")
	check(is_equal_approx(view.awards_at, view.reveal_at + View.SPECIAL_TITLE_TIME),
		"a muted announcement leaves no extra wait before the chase")
	check(is_equal_approx(view.award_times[0].x, view.awards_at), "the chase starts right at the reveal hold")
	view.skip_fruit_win()
	# 有录音的奖项：揭晓停留 = 语音长度 + 尾巴，不会被压缩。
	var named := snapshot("large_triple", bonus_stop())
	play(named)
	var clip := narrator.stream("large_triple")
	check(view.voice_cues.size() == 1 and view.voice_cues[0][1] == clip, "the award queues its own name")
	check(is_equal_approx(view.awards_at - view.reveal_at, .09 + clip.get_length() + View.VOICE_TAIL),
		"the reveal hold waits for the real recording instead of truncating it")
	view.skip_fruit_win()

# ---------------------------------------------------------------- 逐格节奏

func check_lamp_routes_and_music() -> void:
	var count := Slots.TRACK.size()
	var victory := view.sounds.clip("fruit_victory") as AudioStream
	for stop in Slots.draw_cells():
		for target in range(count):
			var round := {"special": "lucky_lamp", "stop": stop, "gifts": [target]}
			var route: Vector2i = view.award_route(round, 0)
			var clockwise := posmod(target - int(stop), count)
			check(route.x == stop and posmod(route.x + route.y, count) == target
				and absi(route.y) == maxi(clockwise, count - clockwise), "long arc reaches the committed lamp")
		var bonus := snapshot("lightning", stop, [], full_bets())
		for paid in [1, Slots.bet_total(bonus.staked), Slots.bet_total(bonus.staked) + 1]:
			bonus.paid = paid
			check(view.fruit_settle_cue(bonus) == victory, "bonus music is independent of net payout")
		bonus.staked = [10000, 0, 0, 0, 0, 0, 0, 0]
		bonus.paid = 100
		check(view.fruit_settle_cue(bonus) == victory, "100 paid on 10000 staked plays music")
	var compound := {"special": "chain_award", "stop": 9, "gifts": [12, 10, 11],
		"fruit_result": {"events": [{"id": "lucky_lamp", "cells": [{}]}, {"id": "train", "cells": [{}, {}]}]}}
	check(view.award_route(compound, 0) == Vector2i(9, 3 - count)
		and view.award_route(compound, 1) == Vector2i(9, 1) and view.award_route(compound, 2) == Vector2i(10, 1),
		"compound train starts at the draw cell and proceeds one lamp at a time")
	var bets: Array = Slots.Fruit.EMPTY_BETS.duplicate()
	bets[0] = Slots.FRUIT_BET_STEP
	var miss := snapshot("", 8, [], bets)
	check(miss.special.is_empty() and miss.paid == 0 and view.fruit_settle_cue(miss) == view.sounds.clip("miss"),
		"no award and no payout plays only miss")
	for award in ["lucky_lamp", "lightning"]:
		var path := [8] if award == "lucky_lamp" else [8, 5, 1]
		var unbacked := snapshot(award, bonus_stop(), path, bets)
		check(unbacked.paid == 0 and view.fruit_settle_cue(unbacked) == view.sounds.clip("miss"),
			award + " plays no music when all awarded lamps are unbacked")
		var backed := bets.duplicate()
		backed[Slots.TRACK[8][0]] = Slots.FRUIT_BET_STEP
		check(view.fruit_settle_cue(snapshot(award, bonus_stop(), path, backed)) == victory,
			award + " plays music with just one backed lamp")
	for sample in [1, 2, 3, 4]:
		check(view.fruit_settle_cue(view.sample_round(sample)) == Sounds.FRUIT_WIN,
			"ordinary payouts keep the win jingle regardless of stake")
	for sample in [7, 8]:
		var train: Dictionary = view.sample_round(sample)
		play(train)
		check(not view.fruit_fanfare.playing, "the fanfare waits for train settlement")
		view.finish_motion()
		check(view.fruit_fanfare.stream == victory and view.fruit_fanfare.playing and not view.fruit_phase.playing,
			"both losing and profitable bonus trains start the same music at settlement")
		view.skip_fruit_win()
		check(not view.fruit_fanfare.playing, "skipping stops the bonus fanfare")

## 22 种奖项：格数从真实快照取，节奏按 0.60 / 0.70 s 一格，收尾统一 1.0 s。
func check_every_award_pace() -> void:
	var ids: Array = Slots.Fruit.catalog(Slots.Fruit.history_default()).map(func(entry): return str(entry.id))
	var clips: Array = Sounds.FRUIT_AWARDS[0]
	var lucky_core: float = ((clips[0].get_length() + clips[1].get_length())
		/ View.AWARD_CHASE_RATE) * View.LUCKY_LAMP_SCALE
	for id in ids:
		view.skip_fruit_win()
		await frames(1)
		var stop := int(Slots.Fruit.config.center_chicken) if id == "chicken_super" else bonus_stop()
		var path: Array = Slots.Fruit.crossing(stop, 24) if id == "chicken_super" else []
		var round := snapshot(id, stop, path, full_bets())
		check(view.fruit_settle_cue(round) == view.sounds.clip("fruit_victory"), id + " uses the bonus fanfare")
		play(round)
		var cells: int = 0
		for entry in round.fruit_result.events:
			for local in range(entry.path.size()):
				var route: Vector2i = view.award_route(round, cells + local)
				var target := int(entry.path[local])
				var count := Slots.TRACK.size()
				var clockwise := posmod(target - stop, count)
				var continuous: bool = entry.id in ["train", Slots.CHICKEN_SUPER]
				var distance := 1 if continuous else maxi(clockwise, count - clockwise)
				check(posmod(route.x + route.y, count) == target and absi(route.y) == distance,
					id + " takes the correct route to each committed lamp")
			cells += entry.path.size()
		check(view.award_times.size() == cells, id + " schedules exactly its real cells")
		var core := 0.0
		var step_ok := true
		for index in range(view.award_times.size()):
			var timing: Vector3 = view.award_times[index]
			var step := timing.z - timing.x
			var expected: float = View.AWARD_CELL_STEP
			if id == "train" or id == "chicken_super":
				expected = View.AWARD_PATH_STEP
			elif id == "lucky_lamp":
				expected = lucky_core
			step_ok = step_ok and is_equal_approx(step, expected)
			core += step
		check(step_ok, id + " keeps one uniform per-cell beat")
		var compound: bool = bool(round.fruit_result.events[0].compound)
		var tail := 0.0
		var span := 0.0
		if not view.award_times.is_empty():
			span = view.award_times[-1].z - view.award_times[0].x
			tail = view.duration - view.award_times[-1].z
			var expected_tail: float = View.AWARD_HOLD + View.AWARD_DISSIPATE
			if id == "lucky_lamp":
				expected_tail = View.AWARD_HOLD
			check(is_equal_approx(tail, expected_tail),
				id + " finishes its last hit before settling (%.3f s)" % tail)
			if compound:
				# 复合奖的每个子奖项各自计拍，段与段之间只多一段名称与过渡。
				check(span >= cells * expected_step(id) - .001,
					id + " never compresses a child cell to fit a total")
			else:
				check(is_equal_approx(span, cells * expected_step(id)),
					id + " plays %d cells at the documented beat" % cells)
		elif id == "jackpot":
			span = View.JACKPOT_LIGHT + View.JACKPOT_TAIL
			tail = View.JACKPOT_TAIL
			check(is_equal_approx(view.duration - view.direct_at, View.JACKPOT_TAIL),
				"the jackpot keeps a short settle after the money lands")
			check(is_equal_approx(view.direct_at - view.awards_at, View.JACKPOT_LIGHT),
				"the jackpot runs a three-second light path")
		# 单格也不许短于一个完整节拍：不能为了总时长去压缩最后一格。
		if cells > 0:
			check(core >= cells * minf(View.AWARD_CELL_STEP, View.AWARD_PATH_STEP) - .001,
				id + " never compresses its cells")
		timeline.append({
			"id": id, "cells": cells,
			"step": snappedf(expected_step(id), .001),
			"span": snappedf(span, .001),
			"tail": snappedf(tail, .001),
			"title": snappedf(view.awards_at - view.reveal_at, .001),
			"total": snappedf(view.duration, .001),
		})
		view.skip_fruit_win()
	# 普通跑灯与全局时间缩放保持不变。
	check(is_equal_approx(Engine.time_scale, 1.0), "the global time scale is untouched")
	check(is_equal_approx(View.SPIN_TIME, 4.20), "the ordinary spin keeps its original length")
	# 用户点名的四个奖项：格数与时长要对得上。
	var named := {"large_triple": [3, 1.8], "lightning": [3, 1.8], "nine_lotus": [9, 5.4], "small_slam": [7, 4.2]}
	for id in named:
		var row := {}
		for entry in timeline:
			if str(entry.id) == id:
				row = entry
		check(int(row.cells) == int(named[id][0]), id + " runs %d cells" % int(named[id][0]))
		check(is_equal_approx(float(row.span), float(named[id][1])),
			id + " spans %.1f s of cell time" % float(named[id][1]))

## 独立触发与复合子奖用同一套节奏：不再有父级整体乘 2。
func expected_step(id: String) -> float:
	if id == "train" or id == "chicken_super":
		return View.AWARD_PATH_STEP
	if id == "lucky_lamp":
		var clips: Array = Sounds.FRUIT_AWARDS[0]
		return (clips[0].get_length() + clips[1].get_length()) / View.AWARD_CHASE_RATE * View.LUCKY_LAMP_SCALE
	return View.AWARD_CELL_STEP

func check_compound_pace() -> void:
	view.skip_fruit_win()
	await frames(1)
	check(view.preview_award("chain_award"), "chain award preview starts")
	var round: Dictionary = view.fruit_round()
	check(round.fruit_result.events.size() == 3, "the chain award keeps its committed snapshot")
	var cells := 0
	for entry in round.fruit_result.events:
		if entry.compound:
			continue
		cells += entry.path.size()
	check(cells > 0, "the chain award resolves child cells")
	check(view.award_times.size() == cells, "the chain award lands exactly its child cells")
	# 每个子奖项自己的格数决定它自己的时长；父级只占标题段。
	var steps_ok := true
	for timing in view.award_times:
		var step: float = timing.z - timing.x
		steps_ok = steps_ok and (is_equal_approx(step, View.AWARD_CELL_STEP)
			or is_equal_approx(step, View.AWARD_PATH_STEP)
			or is_equal_approx(step, expected_step("lucky_lamp")))
	check(steps_ok, "every child of a compound award keeps its own per-cell beat")
	var segments: Array = []
	for segment in view.director.plan:
		if not segment.title_only:
			segments.append(segment)
	check(segments.size() == 2, "the chain award shows two child segments")
	var first_end: float = float(segments[0].to)
	var second_start: float = float(segments[1].from)
	check(second_start >= first_end - .001, "the second child starts after the first one finishes")
	view.skip_fruit_win()
	await frames(1)
	# 复合奖的语音顺序：父级 → 每个有录音的子奖 → 下一段，没有「幸运派奖」。
	check(view.preview_award("double_award"), "double award preview starts")
	var narrator := Voice.new()
	var queued := 0
	for cue in view.voice_cues:
		check(cue[1] != narrator.stream("bonus_trigger"), "no muted prompt is queued inside a compound award")
		queued += 1
	var expected_cues := 1
	for entry in view.fruit_round().fruit_result.events:
		if int(entry.order) > 0 and narrator.enabled(str(entry.id)):
			expected_cues += 1
	check(queued == expected_cues,
		"a compound award queues its parent and every recorded child (%d)" % queued)
	check(str(view.voice_kind) == "double_award", "the compound keeps its own formal name")
	view.skip_fruit_win()

## 零派彩：奖项演出长度与真实派彩无关，必须完整播完。
func check_zero_payout() -> void:
	for id in ["large_triple", "nine_lotus", "lucky_lamp"]:
		view.skip_fruit_win()
		await frames(1)
		var rich := snapshot(id, bonus_stop(), [], full_bets())
		play(rich)
		var rich_total: float = view.duration
		var rich_cells: int = view.award_times.size()
		view.skip_fruit_win()
		await frames(1)
		var broke := snapshot(id, bonus_stop(), [], Slots.Fruit.EMPTY_BETS.duplicate())
		play(broke)
		check(int(broke.paid) == 0, id + " can pay nothing at all")
		check(view.fruit_settle_cue(broke) == view.sounds.clip("miss"), id + " has no music without a backed lamp")
		check(is_equal_approx(view.duration, rich_total),
			id + " plays the same full show when it pays nothing")
		check(view.award_times.size() == rich_cells, id + " still lands every cell with a zero payout")
		var last: Vector3 = view.award_times[-1]
		check(view.duration - last.z >= View.AWARD_HOLD - .001,
			id + " keeps the completion hold even at zero payout")
		view.skip_fruit_win()

# ---------------------------------------------------------------- 开火车

## 2 / 12 / 24 格：匀速 0.70 s 一节，灯位与整段音轨共用同一份落点。
func check_train_sync() -> void:
	for count in [2, 12, 24]:
		var stop := 9
		var path: Array = Slots.Fruit.crossing(stop, count)
		var a := snapshot("train", stop, path, full_bets())
		play(a)
		check(view.award_times.size() == count, "the 24-cell board runs a %d-car train" % count)
		var landings := View.train_landings(count)
		check(landings.size() == count, "%d-car landings are generated" % count)
		check(is_equal_approx(landings[-1], float(count) * View.AWARD_PATH_STEP),
			"%d cars take %.2f s in total" % [count, float(count) * View.AWARD_PATH_STEP])
		var segment_start: float = view.awards_at
		var sync := true
		for index in range(count):
			var expected := segment_start + float(landings[index])
			sync = sync and is_equal_approx(view.award_times[index].z, expected)
			check(view.award_times[index].x <= view.award_times[index].z,
				"car %d of %d never lands before it departs" % [index, count])
			check(is_equal_approx(view.award_times[index].z - view.award_times[index].x, View.AWARD_PATH_STEP),
				"car %d of %d keeps the 0.70 s beat" % [index, count])
			if index > 0:
				check(view.award_times[index].x >= view.award_times[index - 1].z - .0001,
					"car %d of %d starts only after the previous car" % [index, count])
		check(sync, "%d-car lamps follow the same landings as the soundtrack" % count)
		var track := 0
		var track_start := 0.0
		var track_stream: AudioStreamWAV = null
		for event in view.fruit_events:
			if is_equal_approx(float(event[0]), segment_start):
				track += 1
				track_stream = event[1]
				track_start = float(event[0])
		check(track == 1, "%d-car train keeps one continuous soundtrack" % count)
		check(track_stream != null and track_stream.get_length() >= float(landings[-1]) + .2,
			"%d-car soundtrack covers every landing" % count)
		check(is_equal_approx(track_start, view.award_times[0].x),
			"%d-car soundtrack starts with the first car" % count)
		for event in view.fruit_events:
			if is_equal_approx(float(event[0]), segment_start):
				check(is_equal_approx(float(event[2]), 1.0), "%d-car hit keeps its original pitch" % count)
		check(is_equal_approx(view.duration - view.award_times[-1].z, View.AWARD_HOLD + View.AWARD_DISSIPATE),
			"%d-car train holds the last car before settling" % count)
		view.skip_fruit_win()

# ---------------------------------------------------------------- 音频

## 预生成的资源必须与实时合成逐字节相同，并且第一次取用不再逐样本合成。
func check_audio() -> void:
	var sounds := Sounds.new()
	var started := Time.get_ticks_usec()
	var victory := sounds.clip("fruit_victory")
	var spent := (Time.get_ticks_usec() - started) / 1000.0
	check(victory != null and victory.get_length() > 4.0, "the victory fanfare keeps its full length")
	check(spent < 60.0, "the first victory trigger reads a prepared asset (%.1f ms)" % spent)
	var generated := sounds.fruit_victory()
	check(generated.data == victory.data, "the prepared fanfare is byte-identical to the synthesized one")
	for count in [2, 13, 24]:
		var landings := View.train_landings(count)
		var prepared := sounds.train_track(count, true, landings)
		check(prepared.data == sounds.train_run(landings).data,
			"%d-car soundtrack is byte-identical to the synthesized one" % count)
	var super_landings := View.train_landings(24)
	var super_track := sounds.train_track(24, false, super_landings)
	check(super_track.data == sounds.train_run(super_landings).data,
		"the super-award lap soundtrack matches its own landings")
	check(super_track.get_length() >= 24 * View.AWARD_PATH_STEP,
		"the super-award lap covers all 24 cars")
	# 幸运送灯只保留跑灯：演出表里不能还有横跨机台的连线引擎。
	var engines: Array = Show.SHOWS.lucky_lamp.engines
	check(engines == ["lamp"], "the lucky lamp keeps the chase only, without a connecting beam")
