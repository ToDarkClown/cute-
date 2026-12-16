extends Node

const MAIN_STORY_MUSIC = "res://assets/audio/music/sweet_shade_in_summer_noon.mp3"
const GARDEN_MUSIC = "res://assets/audio/music/the_slow_art_of_becoming.mp3"
const GARDEN_AFTERNOON = "res://assets/audio/music/dappled_afternoon.mp3"
const PREPARATION_MUSIC = "res://assets/audio/music/margaret.mp3"
const SUMMER_MUSIC = "res://assets/audio/music/constellation_journey.mp3"
const SNOW_MUSIC = "res://assets/audio/music/snow_puppet.mp3"
const BOSS_MUSIC = "res://assets/audio/music/answer_quizman.mp3"
const SceneTheme = preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Cadence = preload("res://scripts/garden_guard/s7_campaign_cadence.gd")
const SceneryPop = preload("res://scripts/garden_guard/s7_4_scenery_pop.gd")
const ARCADE_BUS := &"GardenGuardArcade"
const WINDOW_BUS := &"GardenGuardWindow"
const OUTPUT_BUS := &"GardenGuardOutput"
const COMMON_EFFECTS := {
	"click": preload("res://assets/audio/click.wav"),
	"night": preload("res://assets/audio/night.wav"),
	"order": preload("res://assets/audio/order.wav"),
}

var garden: AudioStreamPlayer
var default_garden_loop: AudioStreamWAV
var preparation_track: AudioStreamMP3
var courtyard_playlist: Array[AudioStreamMP3] = []
var courtyard_track: AudioStreamMP3
var courtyard_position := 0.0
var battle: AudioStreamPlayer
var default_battle_loop: AudioStreamWAV
var scored_battle: Dictionary = {}
var scored_wave := -1
var battle_trim_db := 0.0
var main_story_music: AudioStreamPlayer
var outcome_tracks: Array[AudioStreamPlayer] = []
var ending_fade := false
var duck_db := 0.0
var main_story_active := false
var arcade_active := false
var arcade_gain := -1.0
var arcade_muted := false
var window_scope := ""
var window_gain := -1.0
var output_muted := false
var effects: Array = []
var current = ""
var volume = .65
var desktop_mute = true
var desktop = false
var last_effect = 0
var _last_scenery_click := -1000
var effect_streams := COMMON_EFFECTS.duplicate()
var s4_sounds=["split_soft","heal_blossom","dig_soft","focus_whistle","aid_pop","wish_complete","visitor_note"]
func _ready() -> void:
	for bus in [OUTPUT_BUS, WINDOW_BUS, ARCADE_BUS]:
		ensure_bus(bus)
	AudioServer.set_bus_send(AudioServer.get_bus_index(WINDOW_BUS), OUTPUT_BUS)
	AudioServer.set_bus_send(AudioServer.get_bus_index(ARCADE_BUS), OUTPUT_BUS)
	for name in ["garden_loop","battle_loop"]:
		var player = AudioStreamPlayer.new(); player.stream = load("res://assets/audio/"+name+".wav")
		player.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD; player.stream.loop_end = player.stream.data.size()/2
		player.volume_db = -80; add_child(player)
		if DisplayServer.get_name() != "headless": player.play()
		if name == "garden_loop":
			garden = player
			default_garden_loop = player.stream
			garden.finished.connect(advance_courtyard_track)
		else:
			battle = player
			default_battle_loop = player.stream
	for i in range(6):
		var player = AudioStreamPlayer.new(); add_child(player); effects.append(player)

func ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)

func load_main_story_music() -> void:
	# Precompute off the final hit. The sting has its own voices, never steals a combat effect.
	if outcome_tracks.is_empty():
		for track_name in ["FieldImpact", "FieldCadence"]:
			var track := AudioStreamPlayer.new()
			track.name = track_name
			add_child(track)
			outcome_tracks.append(track)
		if DisplayServer.get_name() != "headless":
			Cadence.streams(true)
			Cadence.streams(false)
	if not ResourceLoader.exists(MAIN_STORY_MUSIC):
		return
	var stream := load(MAIN_STORY_MUSIC) as AudioStreamMP3
	if stream == null:
		return
	stream.loop = true
	main_story_music = AudioStreamPlayer.new()
	main_story_music.stream = stream
	main_story_music.bus = window_bus()
	main_story_music.volume_db = -80
	add_child(main_story_music)
	if DisplayServer.get_name() != "headless" and not arcade_active:
		main_story_music.play()

func select_campaign_music(model: RefCounted) -> void:
	var encounter: Dictionary = model.state.battle
	if is_same(scored_battle, encounter) and scored_wave == encounter.wave:
		return
	# Read the active wave snapshot once, including restored or retried waves.
	var restart := not is_same(scored_battle, encounter)
	scored_battle = encounter
	scored_wave = encounter.wave
	var region := SceneTheme.region_for_level(model.campaign, encounter.level)
	var path := ""
	if region == "region-02":
		path = SUMMER_MUSIC
	elif region == "region-05":
		path = SNOW_MUSIC
	for spawn in model.wave_queue():
		if spawn.get("boss", false) and ResourceLoader.exists(BOSS_MUSIC):
			path = BOSS_MUSIC
			break
	var next: AudioStream = default_battle_loop
	if not path.is_empty() and ResourceLoader.exists(path):
		var track := load(path) as AudioStreamMP3
		if track != null:
			# Snow Puppet has a composed ending. Replay the full tail before restarting.
			track.loop = true
			next = track
	if battle.stream == next and not restart:
		return
	battle_trim_db = 0.0 if next == default_battle_loop else (-3.0 if path == SUMMER_MUSIC else -5.0)
	battle.volume_db = -80
	battle.stream = next
	if not arcade_active and DisplayServer.get_name() != "headless":
		battle.play()

func _process(dt: float) -> void:
	var target = linear_to_db(maxf(.0001,volume*.4))
	if ending_fade:
		var silent := true
		for track in outcome_tracks:
			track.volume_db = move_toward(track.volume_db, -80.0, dt * 760.0)
			silent = silent and (not track.playing or track.volume_db <= -79.0)
		if silent:
			stop_outcome()
	var duck := current == "result" and not ending_fade
	duck_db = move_toward(duck_db, -11.0 if duck else 0.0, dt * (105.0 if duck else 30.0))
	var quiet = arcade_active or (desktop and desktop_mute)
	var fade_speed := 150.0 if current == "result" else 90.0
	var use_main_story := main_story_active and main_story_music != null and (
		battle.stream == default_battle_loop if current in ["battle", "result"] else preparation_track == null)
	garden.volume_db = move_toward(garden.volume_db,target if not use_main_story and not current in ["battle", "result"] and not quiet else -80,dt*fade_speed)
	var in_combat: bool = not use_main_story and current == "battle" and not quiet
	battle.volume_db = move_toward(battle.volume_db,target + battle_trim_db if in_combat else -80,dt*fade_speed)
	if battle.playing:
		battle.stream_paused = not in_combat and battle.volume_db <= -80
	if main_story_music != null:
		main_story_music.volume_db = move_toward(main_story_music.volume_db, target + duck_db if use_main_story and not quiet else -80, dt * fade_speed)
func sound(name: String, active: bool = true, pitch: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless": return
	if playback_muted() or (desktop and desktop_mute and not arcade_active and not active): return
	if not name in ["spore_pop","bell_chime","root_rustle","pod_snap"] and not active and Time.get_ticks_msec()-last_effect < 120: return
	last_effect = Time.get_ticks_msec()
	var player := free_effect()
	if player!=null:
		if not effect_streams.has(name):
			var clip="res://assets/audio/"+("s5/" if name.begins_with("s5_") else "s4/" if name in s4_sounds else "s3/" if name in ["spore_pop","bell_chime","root_rustle","pod_snap"] else "")+name.trim_prefix("s5_")+".wav"
			effect_streams[name] = load(clip)
		play_effect(player,effect_streams[name],pitch,.55)

func scenery_pop() -> void:
	if DisplayServer.get_name() == "headless" or playback_muted() or arcade_active or desktop:
		return
	var now := Time.get_ticks_msec()
	if now - _last_scenery_click < 125:
		return
	var player := free_effect()
	if player != null:
		_last_scenery_click = now
		play_effect(player, SceneryPop.stream(), 1.0, 0.35)

func free_effect() -> AudioStreamPlayer:
	for player in effects:
		if not player.playing:return player
	return null

func play_effect(player: AudioStreamPlayer, stream: AudioStream, pitch: float, gain: float) -> void:
	player.bus = active_bus()
	player.stream=stream
	player.volume_db=linear_to_db(maxf(.0001,float(volume)*gain))
	player.pitch_scale=pitch
	player.play()

func window_bus() -> StringName:
	return WINDOW_BUS if not window_scope.is_empty() else &"Master"

func active_bus() -> StringName:
	if arcade_active:
		return ARCADE_BUS
	return window_bus()

func playback_muted() -> bool:
	return volume <= 0.0 or output_muted or (arcade_muted if arcade_active else window_gain == 0.0)

func music_players() -> Array[AudioStreamPlayer]:
	var players: Array[AudioStreamPlayer] = []
	for music in [garden, battle, main_story_music]:
		if is_instance_valid(music):
			players.append(music)
	return players

func route_music_players() -> void:
	var bus := window_bus()
	for music in music_players():
		music.bus = bus

func select_garden_loop(scope: String) -> void:
	var next: AudioStream = default_garden_loop
	if scope == "garden":
		if courtyard_playlist.is_empty():
			for path in [GARDEN_MUSIC, GARDEN_AFTERNOON]:
				if ResourceLoader.exists(path):
					var track := load(path) as AudioStreamMP3
					if track != null:
						track.loop = false
						courtyard_playlist.append(track)
			if not courtyard_playlist.is_empty():
				courtyard_track = courtyard_playlist.front()
		if courtyard_track != null:
			next = courtyard_track
	elif scope == "main":
		if preparation_track == null and ResourceLoader.exists(PREPARATION_MUSIC):
			preparation_track = load(PREPARATION_MUSIC) as AudioStreamMP3
		if preparation_track != null:
			preparation_track.loop = true
			next = preparation_track
	if garden.stream == next:
		return
	remember_courtyard_position()
	garden.volume_db = -80
	garden.stream = next
	if not arcade_active and DisplayServer.get_name() != "headless":
		garden.play(courtyard_position if next == courtyard_track else 0.0)

func advance_courtyard_track() -> void:
	if arcade_active or window_scope != "garden" or courtyard_track == null or garden.stream != courtyard_track:
		return
	var index := (courtyard_playlist.find(courtyard_track) + 1) % courtyard_playlist.size()
	courtyard_track = courtyard_playlist[index]
	courtyard_position = 0.0
	garden.stream = courtyard_track
	garden.volume_db = -80
	if DisplayServer.get_name() != "headless":
		garden.play()

func remember_courtyard_position() -> void:
	if courtyard_track != null and garden.stream == courtyard_track and garden.playing:
		courtyard_position = fposmod(garden.get_playback_position(), courtyard_track.get_length())

func sync_window_music() -> void:
	if arcade_active:
		remember_courtyard_position()
	for music in music_players():
		if arcade_active:
			music.volume_db = -80
			if music.playing:
				music.stop()
		elif DisplayServer.get_name() != "headless" and music.stream != null and not music.playing:
			music.volume_db = -80
			music.play(courtyard_position if music == garden and music.stream == courtyard_track else 0.0)

func set_window_mix(scope: String, gain: float, muted: bool) -> void:
	if (muted or gain <= 0.0 or scope != "main") and (scope != window_scope or muted != output_muted or gain != window_gain):
		stop_outcome()
	if output_muted != muted:
		output_muted = muted
		AudioServer.set_bus_mute(AudioServer.get_bus_index(OUTPUT_BUS), muted)
	if window_scope != scope:
		window_scope = scope
		select_garden_loop(scope)
		if arcade_active:
			route_music_players()
		else:
			route_shared_players()
	if window_gain != gain:
		window_gain = gain
		set_bus_mix(WINDOW_BUS, gain, gain <= 0.0)

func route_shared_players() -> void:
	stop_outcome()
	route_music_players()
	for player in effects:
		player.stop()

func set_arcade_mix(active: bool, gain: float, hidden: bool) -> void:
	if arcade_active != active:
		arcade_active = active
		route_shared_players()
		sync_window_music()
	var muted := hidden or gain <= 0.0
	if arcade_gain == gain and arcade_muted == muted:
		return
	arcade_gain = gain
	arcade_muted = muted
	set_bus_mix(ARCADE_BUS, gain, muted)

func set_bus_mix(name: StringName, gain: float, muted: bool) -> void:
	var bus := AudioServer.get_bus_index(name)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(.0001, gain)))
	AudioServer.set_bus_mute(bus, muted)

func battle_outcome(won: bool) -> void:
	stop_outcome()
	if DisplayServer.get_name() == "headless" or playback_muted() or desktop or arcade_active or outcome_tracks.is_empty():
		return
	var clips := Cadence.streams(won)
	for i in outcome_tracks.size():
		play_effect(outcome_tracks[i], clips[i], 1.0, .72 if i == 0 else .84)

func stop_outcome(fade := false) -> void:
	ending_fade = fade
	if not fade:
		for track in outcome_tracks:
			track.stop()
		duck_db = 0.0

func cabinet_sound(stream: AudioStream, pitch: float = 1.0) -> void:
	if DisplayServer.get_name()=="headless" or playback_muted():return
	var player := free_effect()
	if player!=null:play_effect(player,stream,pitch,.82)

func companion_note(stream: AudioStream, pitch: float) -> void:
	if DisplayServer.get_name() == "headless" or playback_muted() or desktop_mute:
		return
	var player := free_effect()
	if player != null:
		play_effect(player, stream, pitch, .32)

func stop_all() -> void:
	stop_outcome()
	for player in [garden,battle,main_story_music]+effects:
		if is_instance_valid(player): player.stop(); player.stream = null

func _exit_tree() -> void:
	stop_all()
	if output_muted:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(OUTPUT_BUS), false)
