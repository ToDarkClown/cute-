extends SceneTree

const Model := preload("res://scripts/garden_guard/model.gd")
const Sound := preload("res://scripts/garden_guard/audio_service.gd")
var failures: Array[String] = []
var assertions := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func run() -> void:
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var audio := Sound.new()
	root.add_child(audio)
	audio.set_window_mix("main", .65, false)
	audio.main_story_active = true
	audio.select_garden_loop("main")
	var workspace := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var policy := FileAccess.get_file_as_string(workspace.path_join("tools/policy_garden_guard_opentracks.json"))
	var records: Dictionary = JSON.parse_string(policy)
	for item in records.tracks:
		check(FileAccess.get_sha256(item.file) == item.sha256 and ResourceLoader.exists(item.file),
			"Private project sync: missing or different music " + item.file)
	for pair in [[Sound.SUMMER_MUSIC, 121.26], [Sound.SNOW_MUSIC, 201.06], [Sound.BOSS_MUSIC, 90.0]]:
		var stream := load(pair[0]) as AudioStreamMP3
		check(stream != null and absf(stream.get_length() - pair[1]) < .6, "Complete track " + pair[0])
	var bosses := {"G050":3, "G100":3, "G150":4, "G156":3, "G200":3, "G250":3, "G266":4, "G300":4}
	for id in ["G001", "G050", "G051", "G100", "G101", "G150", "G156", "G200", "G201", "G250", "G251", "G266", "G300"]:
		var m := Model.new()
		for prior in m.campaign.predecessors(id):
			if prior not in m.state.profile.cleared:
				m.state.profile.cleared.append(prior)
				m.unlock_clear(prior)
		check(m.start_mission(false, id), id + " start")
		var b: Dictionary = m.state.battle
		for wave in m.level().waves.size():
			b.wave = wave
			audio.current = "battle"
			audio.select_campaign_music(m)
			audio._process(1.0)
			var expected := audio.default_battle_loop.resource_path
			if wave + 1 == bosses.get(id, -1):
				expected = Sound.BOSS_MUSIC
			elif id in ["G051", "G100"]:
				expected = Sound.SUMMER_MUSIC
			elif id in ["G201", "G250"]:
				expected = Sound.SNOW_MUSIC
			check(audio.battle.stream.resource_path == expected, "%s wave %d: %s" % [id, wave+1, audio.battle.stream.resource_path])
			check(audio.battle.volume_db > -20 and audio.garden.volume_db <= -79, id + " battle mix")
			audio.current = "garden"
			audio._process(1.0)
			check(audio.battle.volume_db <= -79 and audio.garden.volume_db > -20, id + " preparation mix")
	audio.free()
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures}))
	file.close()
	quit(0 if failures.is_empty() else 1)
