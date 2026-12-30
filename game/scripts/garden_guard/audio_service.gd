extends Node

const MAIN_STORY_MUSIC = "res://assets/audio/music/sweet_shade_in_summer_noon.mp3"
const GARDEN_MUSIC = "res://assets/audio/music/the_slow_art_of_becoming.mp3"
const GARDEN_AFTERNOON = "res://assets/audio/music/dappled_afternoon.mp3"
const PREPARATION_MUSIC = "res://assets/audio/music/margaret.mp3"
const SUMMER_MUSIC = "res://assets/audio/music/constellation_journey.mp3"
const AUTUMN_MUSIC = "res://assets/audio/music/sunset.mp3"
const FOREST_MUSIC = "res://assets/audio/music/melty_night.mp3"
const ANCIENT_MUSIC = "res://assets/audio/music/hidden_land.mp3"
const LOBBY_MUSIC = "res://assets/audio/music/tokotoko_kids.mp3"
const SNOW_MUSIC = "res://assets/audio/music/snow_puppet.mp3"
const BOSS_MUSIC = "res://assets/audio/music/answer_quizman.mp3"
const SceneTheme = preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Cadence = preload("res://scripts/garden_guard/s7_campaign_cadence.gd")
const SceneryPop = preload("res://scripts/garden_guard/s7_4_scenery_pop.gd")
const SoundPacks18 = preload("res://scripts/garden_guard/m18_sound_packs.gd")
const ARCADE_BUS := &"GardenGuardArcade"
const WINDOW_BUS := &"GardenGuardWindow"
const OUTPUT_BUS := &"GardenGuardOutput"
const COMMON_EFFECTS := {
	"click": preload("res://assets/audio/click.wav"),
	"night": preload("res://assets/audio/night.wav"),
	"order": preload("res://assets/audio/order.wav"),
}

const IMPACT_CLIPS := {
	"whistle_focus":preload("res://assets/garden_guard/active_skill_fx/skill_whistle_focus.tres"),
	"radish_aid":preload("res://assets/garden_guard/active_skill_fx/skill_radish_aid.tres"),
	"grass_hedge":preload("res://assets/garden_guard/active_skill_fx/skill_grass_hedge.tres"),
	"radish_decoy":preload("res://assets/garden_guard/active_skill_fx/skill_radish_decoy.tres"),
	"bean_bomb":preload("res://assets/garden_guard/active_skill_fx/skill_bean_bomb.tres"),
	"quiet_whistle":preload("res://assets/garden_guard/active_skill_fx/skill_quiet_whistle.tres"),
	"store_bolt":preload("res://assets/garden_guard/active_skill_fx/skill_store_bolt.tres"),
}
const CART_HIT_CLIP := preload("res://assets/garden_guard/active_skill_fx/skill_cart_hit.tres")
const STRAW_SHOT_CLIP := preload("res://assets/garden_guard/active_skill_fx/skill_straw_shot.tres")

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
var scored_active := false
var chapter_trim_db := 0.0
var use_preparation := false
var boss_active := false
var main_story_music: AudioStreamPlayer
var outcome_tracks: Array[AudioStreamPlayer] = []
var ending_fade := false
var duck_db := 0.0
var main_story_active := false
var lobby_music: AudioStreamPlayer
var lobby_open := false:
	set(value):
		lobby_open = value
		if value and lobby_music == null and ResourceLoader.exists(LOBBY_MUSIC):
			var track := load(LOBBY_MUSIC) as AudioStreamMP3
			if track == null:
				return
			track.loop = true
			lobby_music = AudioStreamPlayer.new()
			lobby_music.stream = track
			lobby_music.volume_db = -80
			lobby_music.bus = window_bus()
			add_child(lobby_music)
			if not window_bgm_suppressed() and DisplayServer.get_name() != "headless":
				lobby_music.play()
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
var active_sfx_pack := ""
var _sfx_pack_seq := 0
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
	main_story_music = AudioStreamPlayer.new()
	main_story_music.bus = window_bus()
	main_story_music.volume_db = -80
	add_child(main_story_music)

func select_campaign_music(model: RefCounted) -> void:
	var encounter: Dictionary = model.state.battle
	var active: bool = encounter.phase in ["prep", "battle"]
	if is_same(scored_battle, encounter) and scored_wave == encounter.wave and scored_active == active:
		return
	scored_battle = encounter
	scored_wave = encounter.wave
	scored_active = active
	# Isolated M3-2 maps can visit a different biome on the same source G-level.
	var region := str(model.call("m32_scene_region")) if model.has_method("m32_scene_region") else SceneTheme.region_for_level(model.campaign, encounter.level)
	# Empty chapters deliberately have no fallback. Margaret stays on non-campaign maps.
	use_preparation = region.is_empty() and not model.campaign.entries.has(encounter.level)
	var path: String = {
		"region-01": MAIN_STORY_MUSIC,
		"region-02": SUMMER_MUSIC,
		"region-03": AUTUMN_MUSIC,
		"region-04": FOREST_MUSIC,
		"region-05": SNOW_MUSIC,
		"region-06": ANCIENT_MUSIC,
	}.get(region, "")
	# Playback gains only. Leave the licensed originals intact.
	chapter_trim_db = {SUMMER_MUSIC: -3.0, AUTUMN_MUSIC: -2.0, FOREST_MUSIC: -3.0, SNOW_MUSIC: -5.0}.get(path, 0.0)
	var previous := main_story_music.stream
	if path != (previous.resource_path if previous != null else ""):
		main_story_music.stop()
		main_story_music.volume_db = -80
		main_story_music.stream = load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
		if main_story_music.stream != null:
			main_story_music.stream.loop = true
			if DisplayServer.get_name() != "headless":
				main_story_music.play()

	boss_active = false
	if active and model.is_s5():
		for spawn in model.wave_queue():
			if spawn.get("boss", false):
				boss_active = ResourceLoader.exists(BOSS_MUSIC)
				break
	if boss_active:
		battle.stream = load(BOSS_MUSIC)
		boss_active = battle.stream != null
		if boss_active:
			battle.stream.loop = true
			battle.volume_db = -80
			if DisplayServer.get_name() != "headless":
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
	var quiet: bool = window_bgm_suppressed() or (main_story_active and lobby_open) or (desktop and desktop_mute)
	var fade_speed := 150.0 if current == "result" else 90.0
	if lobby_music != null:
		var in_lobby := main_story_active and lobby_open and not window_bgm_suppressed()
		lobby_music.volume_db = move_toward(lobby_music.volume_db, target if in_lobby else -80.0, dt * fade_speed)
		# A paused Godot voice is not playing, but still owns its playback.
		if lobby_music.has_stream_playback():
			lobby_music.stream_paused = not in_lobby and lobby_music.volume_db <= -80
	var boss: bool = main_story_active and not quiet and boss_active and current != "result"
	var chapter := main_story_active and not boss and not quiet
	var foreground: float = target + duck_db - (3.0 if current == "battle" else 0.0)
	var garden_target := -80.0
	if chapter and use_preparation and preparation_track != null:
		garden_target = foreground
	elif not main_story_active and not quiet and current == "garden":
		garden_target = target
	garden.volume_db = move_toward(garden.volume_db, garden_target, dt * fade_speed)
	battle.volume_db = move_toward(battle.volume_db, target - 5.0 if boss else -80.0, dt * fade_speed)
	if battle.has_stream_playback():
		battle.stream_paused = not boss and battle.volume_db <= -80
	if main_story_music != null:
		var audible := chapter and main_story_music.stream != null
		main_story_music.volume_db = move_toward(main_story_music.volume_db, foreground + chapter_trim_db if audible else -80.0, dt * fade_speed)
		if main_story_music.has_stream_playback():
			main_story_music.stream_paused = not audible and main_story_music.volume_db <= -80

func sound(name: String, active: bool = true, pitch: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless": return
	if playback_muted() or (desktop and desktop_mute and not arcade_active and not active): return
	if not name in ["spore_pop","bell_chime","root_rustle","pod_snap"] and not active and Time.get_ticks_msec()-last_effect < 120: return
	last_effect = Time.get_ticks_msec()
	var player := free_effect()
	if player!=null:
		if not active_sfx_pack.is_empty() and name not in ["night", "order", "wish_complete", "visitor_note"]:
			_sfx_pack_seq += 1
			var custom := SoundPacks18.stream_for(active_sfx_pack, _sfx_pack_seq)
			if custom != null:
				play_effect(player, custom, clampf(pitch, 0.88, 1.15), .62)
				return
		if not effect_streams.has(name):
			var clip="res://assets/audio/"+("s5/" if name.begins_with("s5_") else "s4/" if name in s4_sounds else "s3/" if name in ["spore_pop","bell_chime","root_rustle","pod_snap"] else "")+name.trim_prefix("s5_")+".wav"
			effect_streams[name] = load(clip)
		play_effect(player,effect_streams[name],pitch,.55)


func preview_sfx_pack(pack_id: String) -> void:
	if DisplayServer.get_name() == "headless" or playback_muted():
		return
	var player := free_effect()
	if player == null and not effects.is_empty():
		player = effects.back()
		player.stop()
	if player == null:
		return
	_sfx_pack_seq += 1
	var wav := SoundPacks18.stream_for(pack_id, _sfx_pack_seq)
	if wav != null:
		play_effect(player, wav, 1.0, .72)

func skill_contact(id: String) -> void:
	if not IMPACT_CLIPS.has(id) or DisplayServer.get_name()=="headless" or playback_muted() or arcade_active or desktop:
		return
	var voice:=free_effect()
	# A deliberate active cast should read even under enemy volleys; do not
	# touch music/ambient/UI buses or create an unbounded voice stack.
	if voice==null and not effects.is_empty():
		voice=effects.back()
		voice.stop()
	if voice!=null:
		var gain := 0.72 if id in ["whistle_focus", "radish_decoy"] else 0.84
		play_effect(voice, IMPACT_CLIPS[id], 1.0, gain)
		last_effect=Time.get_ticks_msec()

func skill_cart_hit(hit_index: int) -> void:
	if DisplayServer.get_name()=="headless" or playback_muted() or arcade_active or desktop:
		return
	var voice := free_effect()
	if voice == null and not effects.is_empty():
		voice = effects.back()
		voice.stop()
	if voice != null:
		var idx := clampi(hit_index, 0, 2)
		var pitch: float = [0.94, 1.07, 1.20][idx]
		var gain: float = [0.68, 0.60, 0.52][idx]
		play_effect(voice, CART_HIT_CLIP, pitch, gain)
		last_effect = Time.get_ticks_msec()

func skill_straw_shot() -> void:
	if DisplayServer.get_name()=="headless" or playback_muted() or arcade_active or desktop:
		return
	var voice := free_effect()
	if voice == null and not effects.is_empty():
		voice = effects.back()
		voice.stop()
	if voice != null:
		play_effect(voice, STRAW_SHOT_CLIP, 1.0, 0.58)
		last_effect = Time.get_ticks_msec()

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
	for music in [garden, battle, main_story_music, lobby_music]:
		if is_instance_valid(music):
			players.append(music)
	return players

func route_music_players() -> void:
	var bus := window_bus()
	for music in music_players():
		music.bus = bus

func select_garden_loop(scope: String) -> void:
	# Typing has no soundtrack: do not select/start a substitute garden loop.
	if scope == "typing":
		return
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

func window_bgm_suppressed() -> bool:
	return arcade_active or window_scope == "typing"

func sync_window_music() -> void:
	var suppress := window_bgm_suppressed()
	if suppress:
		remember_courtyard_position()
	for music in music_players():
		if suppress:
			music.volume_db = -80
			if music.has_stream_playback():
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
		var typing_transition := scope == "typing" or window_scope == "typing"
		window_scope = scope
		select_garden_loop(scope)
		if arcade_active:
			route_music_players()
		else:
			route_shared_players()
		if typing_transition:
			sync_window_music()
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
	for player in [garden,battle,main_story_music,lobby_music]+effects:
		if is_instance_valid(player): player.stop(); player.stream = null

func _exit_tree() -> void:
	stop_all()
	if output_muted:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(OUTPUT_BUS), false)
