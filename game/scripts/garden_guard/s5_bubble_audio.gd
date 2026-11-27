extends Node
## Existing effects, with cabinet-local voices and rate limits.

const CUES := {
	"shoot": [preload("res://assets/audio/click.wav"), 1.26, .32],
	"bounce": [preload("res://assets/audio/s3/pod_snap.wav"), 1.48, .24],
	"attach": [preload("res://assets/audio/s3/pod_snap.wav"), 1.04, .33],
	"swap": [preload("res://assets/audio/s4/split_soft.wav"), 1.1, .35],
	"pop": [preload("res://assets/audio/s4/aid_pop.wav"), 1.05, .52],
	"drop_land": [preload("res://assets/audio/s3/root_rustle.wav"), 1.14, .28],
	"bomb": [preload("res://assets/audio/s3/spore_pop.wav"), .74, .72],
	"rainbow": [preload("res://assets/audio/s3/bell_chime.wav"), 1.28, .51],
	"warn": [preload("res://assets/audio/s4/focus_whistle.wav"), .79, .47],
	"descend": [preload("res://assets/audio/s4/dig_soft.wav"), .74, .53],
	"combo": [preload("res://assets/audio/s3/bell_chime.wav"), 1.10, .49],
	"power_ready": [preload("res://assets/audio/s4/visitor_note.wav"), 1.03, .41],
	"clear": [preload("res://assets/audio/s4/wish_complete.wav"), 1.0, .67],
	"reward": [preload("res://assets/audio/s3/bell_chime.wav"), 1.42, .53],
	"coin": [preload("res://assets/audio/s3/bell_chime.wav"), 1.52, .58],
	"gold": [preload("res://assets/audio/s4/heal_blossom.wav"), 1.31, .48],
	"energy": [preload("res://assets/audio/s4/aid_pop.wav"), 1.36, .17],
	"harvest": [preload("res://assets/audio/s4/wish_complete.wav"), 1.06, .5],
	"fail": [preload("res://assets/audio/s4/dig_soft.wav"), .70, .5],
	"time_up": [preload("res://assets/audio/s3/bell_chime.wav"), .88, .42],
}
var service: Node
var voices: Array[AudioStreamPlayer] = []
var after := {}
var muted := false

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(5):
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)

func set_muted(value: bool) -> void:
	if value and not muted:
		for player in voices:
			player.stop()
	muted = value

func cue(key: String, amount: int) -> void:
	if muted or voices.is_empty() or not CUES.has(key) or service.volume <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if now < after.get(key, 0):
		return
	var spec: Array = CUES[key]
	for player in voices:
		if player.playing:
			continue
		after[key] = now + (85 if key == "drop_land" else 52)
		var rise := 0.0
		if key in ["pop", "combo", "drop_land"]:
			rise = mini(16, amount) * .024
		service.play_effect(player, spec[0], spec[1] + rise, spec[2])
		return
