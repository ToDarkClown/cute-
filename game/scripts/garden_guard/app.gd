extends "res://scripts/garden_guard/s5_app.gd"

func _ready() -> void:
	if OS.has_feature("template"):
		if not await preload("res://scripts/garden_guard/audio_terms.gd").new().confirm(self):
			return
	super._ready()
