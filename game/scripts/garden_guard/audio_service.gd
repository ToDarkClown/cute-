extends Node
var garden: AudioStreamPlayer
var battle: AudioStreamPlayer
var effects: Array = []
var current = ""
var volume = .65
var desktop_mute = true
var desktop = false
var last_effect = 0
var s4_sounds=["split_soft","heal_blossom","dig_soft","focus_whistle","aid_pop","wish_complete","visitor_note"]
func _ready() -> void:
	for name in ["garden_loop","battle_loop"]:
		var player = AudioStreamPlayer.new(); player.stream = load("res://assets/audio/"+name+".wav")
		player.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD; player.stream.loop_end = player.stream.data.size()/2
		player.volume_db = -80; add_child(player)
		if DisplayServer.get_name() != "headless": player.play()
		if name == "garden_loop": garden = player
		else: battle = player
	for i in range(6):
		var player = AudioStreamPlayer.new(); add_child(player); effects.append(player)
func _process(dt: float) -> void:
	var target = linear_to_db(maxf(.0001,volume*.4))
	var quiet = desktop and desktop_mute
	garden.volume_db = move_toward(garden.volume_db,target if current != "battle" and not quiet else -80,dt*90)
	battle.volume_db = move_toward(battle.volume_db,target if current == "battle" and not quiet else -80,dt*90)
func sound(name: String, active: bool = true) -> void:
	if DisplayServer.get_name() == "headless": return
	if volume <= 0 or (desktop and desktop_mute and not active): return
	if not name in ["spore_pop","bell_chime","root_rustle","pod_snap"] and not active and Time.get_ticks_msec()-last_effect < 120: return
	last_effect = Time.get_ticks_msec()
	var player := free_effect()
	if player!=null:
		var clip="res://assets/audio/"+("s5/" if name.begins_with("s5_") else "s4/" if name in s4_sounds else "s3/" if name in ["spore_pop","bell_chime","root_rustle","pod_snap"] else "")+name.trim_prefix("s5_")+".wav"
		play_effect(player,load(clip),1.0,.55)

func free_effect() -> AudioStreamPlayer:
	for player in effects:
		if not player.playing:return player
	return null

func play_effect(player: AudioStreamPlayer, stream: AudioStream, pitch: float, gain: float) -> void:
	player.stream=stream
	player.volume_db=linear_to_db(maxf(.0001,float(volume)*gain))
	player.pitch_scale=pitch
	player.play()

func cabinet_sound(stream: AudioStream, pitch: float = 1.0) -> void:
	if DisplayServer.get_name()=="headless" or volume<=0:return
	var player := free_effect()
	if player!=null:play_effect(player,stream,pitch,.82)

func stop_all() -> void:
	for player in [garden,battle]+effects:
		if is_instance_valid(player): player.stop(); player.stream = null

func _exit_tree() -> void:
	stop_all()
