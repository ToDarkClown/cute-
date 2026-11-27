extends Node
## 接种子机台的独立声部。每个提示音都有最短间隔，高连击只升音高不叠音量，
## 高密度接取时不会糊成一片，也不会刺耳。

const CUES := {
	"catch": [preload("res://assets/audio/s3/pod_snap.wav"), 1.04, .34],
	"gold": [preload("res://assets/audio/s3/bell_chime.wav"), 1.30, .50],
	"combo": [preload("res://assets/audio/s3/bell_chime.wav"), 1.14, .38],
	"wrong": [preload("res://assets/audio/s4/dig_soft.wav"), .62, .28],
	"thorn": [preload("res://assets/audio/s3/spore_pop.wav"), .70, .38],
	"switch": [preload("res://assets/audio/click.wav"), 1.22, .20],
	"harvest": [preload("res://assets/audio/s4/wish_complete.wav"), 1.10, .52],
	"finale": [preload("res://assets/audio/s5/fruit_machine_v3/02_bonus_hit_flash.wav"), .96, .54],
	"harvest_warn": [preload("res://assets/audio/s4/focus_whistle.wav"), .94, .30],
	"harvest_end": [preload("res://assets/audio/s4/wish_complete.wav"), .96, .44],
	"stage": [preload("res://assets/audio/s5/route_gate.wav"), 1.08, .32],
	"finish": [preload("res://assets/audio/harvest.wav"), .94, .52],
	"energy": [preload("res://assets/audio/s3/spore_pop.wav"), 1.42, .16],
	"coin": [preload("res://assets/audio/s3/bell_chime.wav"), 1.44, .36],
}
## 最短间隔（毫秒）。丰收高频接取时靠它压住并发，不会出现爆音。
const GAP := {
	"catch": 46, "gold": 110, "combo": 140, "wrong": 150, "thorn": 150, "switch": 60,
	"energy": 300, "coin": 90, "stage": 300, "harvest": 320, "finale": 320,
	"harvest_warn": 400, "harvest_end": 300, "finish": 400,
}
## 音高上限：连击再高也不会尖到刺耳。
const MAX_RISE := 0.30
const VOICES := 5

var service: Node
var voices: Array[AudioStreamPlayer] = []
var after := {}
var muted := false

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(VOICES):
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)

func set_muted(value: bool) -> void:
	if value and not muted:
		for player in voices:
			player.stop()
	muted = value

func cue(key: String, level: int = 0) -> void:
	if muted or voices.is_empty() or not CUES.has(key) or service == null or service.volume <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if now < int(after.get(key, 0)):
		return
	var spec: Array = CUES[key]
	var rise := 0.0
	if key in ["catch", "combo"]:
		# 连击升调，但很快就封顶，避免高频接取时音高飘到刺耳。
		rise = minf(MAX_RISE, float(maxi(0, level)) * 0.026)
	elif key == "gold":
		rise = 0.05
	for player in voices:
		if player.playing:
			continue
		after[key] = now + int(GAP.get(key, 60))
		player.stream = spec[0]
		player.volume_db = linear_to_db(maxf(0.0001, float(service.volume) * float(spec[2])))
		player.pitch_scale = maxf(0.5, float(spec[1]) + rise)
		player.play()
		return
