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
	audio.load_main_story_music()
	audio.set_window_mix("main", .65, false)
	audio.main_story_active = true
	audio.select_garden_loop("main")
	var workspace := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var policy := FileAccess.get_file_as_string(workspace.path_join("tools/policy_garden_guard_opentracks.json"))
	var records: Dictionary = JSON.parse_string(policy)
	for item in records.tracks:
		check(FileAccess.get_sha256(item.file) == item.sha256 and ResourceLoader.exists(item.file),
			"Private project sync: missing or different music " + item.file)
	for pair in [[Sound.SUMMER_MUSIC, 121.26], [Sound.SNOW_MUSIC, 201.06], [Sound.BOSS_MUSIC, 90.0], [Sound.AUTUMN_MUSIC, 146.14], [Sound.FOREST_MUSIC, 211.25], [Sound.ANCIENT_MUSIC, 199.95], [Sound.LOBBY_MUSIC, 197.65]]:
		var stream := load(pair[0]) as AudioStreamMP3
		check(stream != null and absf(stream.get_length() - pair[1]) < .6, "Complete track " + pair[0])
	var spring_playback: AudioStreamPlayback
	var bosses := {"G050":3, "G100":3, "G150":4, "G156":3, "G200":3, "G250":3, "G266":4, "G300":4}
	var m := Model.new()
	var tracks := [Sound.MAIN_STORY_MUSIC, Sound.SUMMER_MUSIC, Sound.AUTUMN_MUSIC, Sound.FOREST_MUSIC, Sound.SNOW_MUSIC, Sound.ANCIENT_MUSIC]
	var waves := 0
	for day in range(1, 301):
		var id := "G%03d" % day
		for prior in m.campaign.predecessors(id):
			if prior not in m.state.profile.cleared:
				m.state.profile.cleared.append(prior)
				m.unlock_clear(prior)
		check(m.start_mission(false, id), id + " start")
		var b: Dictionary = m.state.battle
		for wave in m.level().waves.size():
			b.wave = wave
			var boss: bool = wave + 1 == bosses.get(id, -1)
			waves += 1
			var expected: String = tracks[floori((day - 1) / 5.0) % tracks.size()]
			var label: String = "%s wave %d" % [id, wave + 1]
			for phase in ["prep", "battle", "victory"]:
				b.phase = phase
				audio.current = "garden" if phase == "prep" else ("battle" if phase == "battle" else "result")
				audio.select_campaign_music(m)
				audio._process(1.0)
				var chapter: AudioStream = audio.main_story_music.stream
				if id == "G001" and wave == 0 and phase == "prep":
					audio.main_story_music.play()
					spring_playback = audio.main_story_music.get_stream_playback()
				if day <= 5:
					check(spring_playback != null and audio.main_story_music.get_stream_playback() == spring_playback,
						label + " same playback across waves and missions")
				var playing_boss: bool = boss and phase != "victory"
				check((chapter.resource_path if chapter != null else "") == expected, label + " chapter")
				check(audio.garden.volume_db <= -79, label + " no fallback")
				check((audio.battle.volume_db > -79) == playing_boss, label + " boss mix " + phase)
				if playing_boss:
					check(audio.battle.stream.resource_path == Sound.BOSS_MUSIC, label + " shared boss")
				check((audio.main_story_music.volume_db > -79) == (not expected.is_empty() and not playing_boss), label + " chapter mix " + phase)
	audio.free()
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"waves": waves, "assertions": assertions, "failures": failures}))
	file.close()
	quit(0 if failures.is_empty() else 1)
