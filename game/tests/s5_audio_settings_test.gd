extends SceneTree

const AppScene := preload("res://scenes/garden_guard/app.tscn")

var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func slider_is(slider: HSlider, gain: float, editable: bool) -> bool:
	var caption := slider.get_parent().get_child(slider.get_index() - 1) as Label
	return is_equal_approx(slider.value, gain) and slider.editable == editable \
		and caption.text.ends_with("%d%%" % roundi(gain * 100.0))

func bus_has_gain(bus: int, gain: float) -> bool:
	return not AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(gain))

func window_music_silenced(audio: Node) -> bool:
	for music in audio.music_players():
		if music.bus != audio.WINDOW_BUS or music.has_stream_playback() or music.volume_db > -79.9:
			return false
	return true

# Use actual audio-server playback even with the headless Dummy driver: gain
# alone can be correct while a paused voice never consumes another sample.
func verify_hub_round_trips(app: Node, spring: AudioStreamPlayer, lobby: AudioStreamPlayer) -> void:
	if DisplayServer.get_name() == "headless":
		lobby.play() # Production intentionally does not start music in headless.
	var spring_voice := spring.get_stream_playback()
	var lobby_voice := lobby.get_stream_playback()
	var enter: Button = app.main_view.get_node("ArcadeMenuButton")
	var leave: Button = app.arcade_hub.back
	for cycle in range(3):
		leave.pressed.emit()
		app.audio._process(1.0)
		check(not app.arcade_hub_open and spring.playing and not spring.stream_paused and lobby.stream_paused,
			"Settled return to spring resumes its voice and parks the lobby, cycle %d" % cycle)
		var spring_at := spring.get_playback_position()
		await create_timer(0.24).timeout
		check(spring.get_playback_position() > spring_at + 0.015 and spring.get_stream_playback() == spring_voice,
			"Spring playback clock advances on the original voice, cycle %d" % cycle)
		enter.pressed.emit()
		app.audio._process(1.0)
		check(app.arcade_hub_open and lobby.playing and not lobby.stream_paused and spring.stream_paused,
			"Settled lobby re-entry resumes its voice and parks spring, cycle %d" % cycle)
		var lobby_at := lobby.get_playback_position()
		await create_timer(0.24).timeout
		check(lobby.get_playback_position() > lobby_at + 0.015 and lobby.get_stream_playback() == lobby_voice,
			"Lobby playback clock advances on the original voice, cycle %d" % cycle)
	# Reverse before the fade reaches silence. Neither route may restart or stick.
	leave.pressed.emit()
	app.audio._process(0.04)
	enter.pressed.emit()
	app.audio._process(1.0)
	check(app.arcade_hub_open and lobby.playing and spring.stream_paused
		and lobby.get_stream_playback() == lobby_voice, "Fast reversal settles on the lobby without restarting it")

func run() -> void:
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var app := AppScene.instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 12000
	while app.main_view.board == null and Time.get_ticks_msec() < deadline:
		await process_frame
	app.close_modal()
	app.open_settings()
	var main := app.find_child("VolumeSlider", true, false) as HSlider
	var global_mute := app.find_child("Setting_global_mute", true, false) as CheckBox
	var window_bus := AudioServer.get_bus_index(app.audio.WINDOW_BUS)
	var arcade_bus := AudioServer.get_bus_index(app.audio.ARCADE_BUS)
	var output_bus := AudioServer.get_bus_index(app.audio.OUTPUT_BUS)
	check(slider_is(main, .65, true) and bus_has_gain(window_bus, .65), "Main starts at its saved gain")
	app.audio.select_campaign_music(app.model)
	var main_bgm: AudioStreamPlayer = app.audio.main_story_music
	app.audio.current = "garden"
	app.audio._process(1.0)
	check(main_bgm.stream != null and main_bgm.stream.resource_path == app.audio.MAIN_STORY_MUSIC
		and main_bgm.stream.loop, "Spring opens with its own loop")
	var prep_gain := main_bgm.volume_db
	app.audio.current = "battle"
	app.audio._process(1.0)
	check(main_bgm.volume_db > -20 and main_bgm.volume_db < prep_gain and app.audio.battle.volume_db <= -79,
		"Ordinary combat lowers the chapter loop without switching")
	app.audio.current = "garden"
	app.audio._process(1.0)
	check(main_bgm.bus == app.audio.WINDOW_BUS and main_bgm.volume_db > -20.0 and app.audio.main_story_active,
		"Main BGM fades in on the window bus")
	main_bgm.play()
	app.close_modal()
	app.open_arcade_hub()
	app.audio._process(1.0)
	var lobby: AudioStreamPlayer = app.audio.lobby_music
	check(lobby != null and lobby.stream.resource_path == app.audio.LOBBY_MUSIC and lobby.stream.loop
		and lobby.volume_db > -20 and main_bgm.volume_db <= -79, "Lobby plays its own loop")
	var greeting: AudioStreamPlayer = app.arcade_hub.arrival
	check(greeting.playing and greeting.bus == app.audio.WINDOW_BUS
		and greeting.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED
		and is_equal_approx(greeting.stream.get_length(), 1.30), "Lobby greeting plays once on the window bus")
	await verify_hub_round_trips(app, main_bgm, lobby)
	app.start_arcade_game("play_sky")
	check(not greeting.playing, "Cabinet entry stops the lobby greeting immediately")
	check(app.audio.arcade_active and not app.audio.main_story_active and window_music_silenced(app.audio),
		"Entering play_sky immediately stops main BGM and keeps window BGM off the arcade bus")
	await process_frame
	app.audio._process(1.0)
	check(app.audio.arcade_active and not app.audio.main_story_active and window_music_silenced(app.audio),
		"Window BGM stays stopped during play_sky")
	app.desktop_view.exit_activity()
	await process_frame
	app.audio._process(1.0)
	check(not app.audio.arcade_active and app.audio.main_story_active
		and main_bgm.bus == app.audio.WINDOW_BUS and main_bgm.volume_db <= -79 and lobby.volume_db > -20,
		"Lobby has no borrowed chapter music")
	check(not greeting.playing and app.arcade_hub.visible, "Returning to the lobby does not replay the greeting")
	app.close_arcade_hub()
	app.audio._process(1.0)
	check(main_bgm.volume_db > -20 and lobby.volume_db <= -79, "Closing lobby restores chapter music")
	app.open_arcade_hub()
	check(not greeting.playing, "Reopening the lobby immediately is quiet")
	app.close_arcade_hub()
	app.open_settings()
	main = app.find_child("VolumeSlider", true, false) as HSlider
	global_mute = app.find_child("Setting_global_mute", true, false) as CheckBox
	main.value = 0.0
	check(slider_is(main, 0.0, true) and AudioServer.is_bus_mute(window_bus), "Main slider at zero silences its bus")
	global_mute.button_pressed = true
	check(slider_is(main, 0.0, false) and AudioServer.is_bus_mute(output_bus), "Main checkbox mutes the output and locks zero")
	app.set_hidden_audio(true)
	app.set_hidden_audio(false)
	check(AudioServer.is_bus_mute(output_bus), "Restoring a hidden window preserves global mute")

	app.start_arcade_game("play_sky")
	await process_frame
	var sky := app.desktop_view.find_child("ArcadeVolumeSlider", true, false) as HSlider
	check(slider_is(sky, 0.0, false) and AudioServer.is_bus_mute(arcade_bus), "An arcade opened while globally muted displays zero")
	app.set_audio_mute("global_mute", false)
	check(slider_is(sky, 1.0, true) and bus_has_gain(arcade_bus, 1.0) and not app.audio.playback_muted(),
		"Restoring arcade sound does not depend on main volume")
	app.audio._process(1.0)
	check(window_music_silenced(app.audio), "Unmuting arcade at 100% keeps main and garden BGM silent")
	sky.value = .37
	check(slider_is(sky, .37, true) and bus_has_gain(arcade_bus, .37), "Arcade slider changes its own bus")
	check(is_zero_approx(app.effective_volume("main")) and is_equal_approx(app.effective_volume("play_pea"), 1.0),
		"Arcade volume leaves main and another arcade independent")
	app.desktop_view.exit_activity()
	await process_frame

	app.switch_mode("garden")
	var garden_stream: AudioStream = app.audio.garden.stream
	if ResourceLoader.exists(app.audio.GARDEN_MUSIC):
		check(garden_stream is AudioStreamMP3 and garden_stream.resource_path == app.audio.GARDEN_MUSIC
			and not garden_stream.loop and absf(garden_stream.get_length() - 254.1) < 1.0,
			"Garden starts with the complete OpenTracks 24135 import")
	elif not ResourceLoader.exists(app.audio.GARDEN_AFTERNOON):
		check(garden_stream == app.audio.default_garden_loop, "Source-only checkout uses the original garden loop")
	if ResourceLoader.exists(app.audio.GARDEN_AFTERNOON):
		app.audio.garden.finished.emit()
		var afternoon: AudioStream = app.audio.garden.stream
		check(afternoon.resource_path == app.audio.GARDEN_AFTERNOON and not afternoon.loop
			and absf(afternoon.get_length() - 172.0) < 1.0, "Next garden track is Dappled Afternoon")
		app.audio.garden.finished.emit()
		check(app.audio.garden.stream == garden_stream, "Garden playlist wraps to its first track")
	app.open_manage_center("settings")
	var garden := app.manage_window.find_child("ManageVolume", true, false) as HSlider
	var garden_mute := app.manage_window.find_child("Setting_camp_mute", true, false) as CheckBox
	check(slider_is(garden, 0.0, false), "A locally muted garden displays zero")
	garden_mute.button_pressed = false
	garden.value = .42
	check(slider_is(garden, .42, true) and bus_has_gain(window_bus, .42), "Garden slider adjusts only the garden")
	app.close_manage_center()
	app.audio._process(1.0)
	check(app.audio.garden.bus == app.audio.WINDOW_BUS and app.audio.garden.volume_db > -20.0,
		"Garden BGM plays on the window bus when unmuted")
	app.audio.garden.play()
	app.start_arcade_game("play_pea")
	await process_frame
	app.audio._process(1.0)
	check(app.audio.arcade_active and window_music_silenced(app.audio),
		"Entering an arcade from the garden stops garden BGM and keeps it on the window bus")
	app.desktop_view.exit_activity()
	await process_frame
	app.audio._process(1.0)
	check(not app.audio.arcade_active and app.audio.garden.bus == app.audio.WINDOW_BUS and app.audio.garden.volume_db > -20.0,
		"Exiting an arcade restores garden BGM on the window bus")
	check(app.audio.garden.stream == garden_stream, "Arcade exit retains the loaded garden track")

	app.switch_mode("pet")
	check(app.audio.garden.stream == app.audio.default_garden_loop, "Pet never inherits the courtyard MP3")
	app.s4_menu.pet_menu_ui().settings()
	var pet := app.companion_menu.find_child("PetVolumeSlider", true, false) as HSlider
	check(slider_is(pet, 0.0, false), "Pet keeps its mute after the garden is unmuted")
	app.set_audio_mute("pet_mute", false)
	pet.value = .71
	check(slider_is(pet, .71, true) and bus_has_gain(window_bus, .71), "Pet has a separate gain")
	app.switch_mode("typing")
	app.s4_menu.pet_menu_ui().settings()
	var typing := app.companion_menu.find_child("PetVolumeSlider", true, false) as HSlider
	check(slider_is(typing, .65, true) and app.model.state.settings.typing_tone == "keyboard",
		"Typing starts with independent key sounds, not ambient music")
	app.audio._process(1.0)
	check(window_music_silenced(app.audio), "Typing keeps every BGM voice stopped even with its own bus audible")
	app.set_audio_mute("typing_mute", true)
	check(slider_is(typing, 0.0, false), "Typing retains its independent mute control")
	app.set_audio_mute("typing_mute", false)
	typing.value = .24
	check(slider_is(typing, .24, true) and bus_has_gain(window_bus, .24), "Typing adjusts its own gain")
	app.switch_mode("main")
	app.open_settings()
	main = app.find_child("VolumeSlider", true, false) as HSlider
	global_mute = app.find_child("Setting_global_mute", true, false) as CheckBox
	main.value = .8
	global_mute.button_pressed = true
	for scope in ["main", "garden", "pet", "typing", "play_sky", "play_pea", "play_pack"]:
		check(is_zero_approx(app.effective_volume(scope)), scope + " has zero effective volume under global mute")
	while app.save_thread != null:
		await process_frame
	var saved: Dictionary = app.store.load_state()
	check(saved.settings.global_mute and is_equal_approx(saved.settings.volume, .8)
		and is_equal_approx(saved.settings.garden_volume, .42) and is_equal_approx(saved.settings.pet_volume, .71)
		and is_equal_approx(saved.settings.typing_volume, .24) and is_equal_approx(saved.settings.arcade_volumes.play_sky, .37),
		"Saving under global mute preserves every individual volume")
	global_mute.button_pressed = false
	check(slider_is(main, .8, true) and bus_has_gain(window_bus, .8), "Unchecking global mute restores the main gain")

	var legacy: Dictionary = app.model.state.duplicate(true)
	for key in ["garden_volume", "pet_volume", "typing_volume", "pet_mute", "typing_mute", "global_mute"]:
		legacy.settings.erase(key)
	var migrated: Dictionary = app.model.migrate(legacy)
	check(is_equal_approx(migrated.settings.garden_volume, .8) and is_equal_approx(migrated.settings.pet_volume, .8)
		and not migrated.settings.global_mute and is_equal_approx(migrated.settings.arcade_volumes.play_sky, .37),
		"Legacy saves inherit desktop volumes once and retain arcade settings")

	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures}))
	report.close()
	quit(0 if failures.is_empty() else 1)
