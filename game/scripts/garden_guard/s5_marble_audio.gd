extends Node
## Cabinet-local voices for 连珠小径: glass, wood and a little magic. Every
## cue is rate limited so a long chain cannot stack into a wall of noise.

const CUES := {
	"shoot": [preload("res://assets/audio/s3/pod_snap.wav"), 1.32, .34],
	"attach": [preload("res://assets/audio/s4/aid_pop.wav"), 1.18, .30],
	"pop": [preload("res://assets/audio/s3/spore_pop.wav"), 1.22, .44],
	"chain": [preload("res://assets/audio/s3/bell_chime.wav"), 1.04, .46],
	"grand": [preload("res://assets/audio/s4/wish_complete.wav"), 1.34, .34],
	"merge": [preload("res://assets/audio/s3/pod_snap.wav"), .88, .30],
	"bomb": [preload("res://assets/audio/s3/spore_pop.wav"), .70, .70],
	"freeze": [preload("res://assets/audio/s4/heal_blossom.wav"), 1.22, .44],
	"retro": [preload("res://assets/audio/s4/split_soft.wav"), .82, .42],
	"warn": [preload("res://assets/audio/s4/focus_whistle.wav"), .82, .40],
	"clear": [preload("res://assets/audio/s4/wish_complete.wav"), 1.02, .60],
	"stage": [preload("res://assets/audio/s5/route_gate.wav"), 1.10, .40],
	"finish": [preload("res://assets/audio/s4/wish_complete.wav"), .94, .55],
	"miss": [preload("res://assets/audio/s4/dig_soft.wav"), 1.28, .20],
	"hurt": [preload("res://assets/audio/s4/dig_soft.wav"), .68, .52],
	"swap": [preload("res://assets/audio/click.wav"), 1.24, .26],
	"load": [preload("res://assets/audio/click.wav"), .94, .18],
	"coin": [preload("res://assets/audio/s3/bell_chime.wav"), 1.48, .50],
}
const GAP := {
	"pop": 48, "merge": 62, "attach": 55, "chain": 90, "coin": 70, "miss": 90, "shoot": 40,
	"load": 120, "grand": 180
}
var service: Node
var voices: Array[AudioStreamPlayer] = []
var after := {}
var muted := false

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(6):
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)

func set_muted(value: bool) -> void:
	if value and not muted:
		for player in voices:
			player.stop()
	muted = value

func cue(key: String, amount: int) -> void:
	if muted or voices.is_empty() or not CUES.has(key) or service == null or service.volume <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if now < int(after.get(key, 0)):
		return
	var spec: Array = CUES[key]
	for player in voices:
		if player.playing:
			continue
		after[key] = now + int(GAP.get(key, 55))
		# Chain levels rise in pitch instead of volume: louder is not better.
		var rise := 0.0
		if key == "chain":
			rise = minf(0.55, float(maxi(0, amount - 1)) * 0.11)
		elif key == "pop":
			rise = minf(0.24, float(maxi(0, amount - 3)) * 0.02)
		service.play_effect(player, spec[0], float(spec[1]) + rise, float(spec[2]))
		return
