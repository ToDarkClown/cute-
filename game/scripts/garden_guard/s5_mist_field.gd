extends Node2D
## Ground mist for the Fog guardian.
##
## Lives under the actor layer, so it can never cover a guard body, an enemy
## health bar or a damage number. Every puff uses an approved alpha-only cloud
## texture whose border is empty, so no rectangular edge can reach the screen.
## Layers drift and rotate on their own clocks; the field allocates nothing per
## frame once its sources are set.

const TONES := [Color("e3ebdd"), Color("d2dee1"), Color("eaeddb")]
const LAYERS := [[0, 1.0, 0.0], [1, .82, .34], [2, .58, -.27]]

var art: RefCounted
var clock := 0.0
var reduced := false
var awake := true
var redraw_clock := 0.0
var sources: Array = []
var textures: Array[Texture2D] = []

func setup(library: RefCounted) -> void:
	art = library
	textures.clear()
	for index in range(3):
		var image: Texture2D = art.texture("s5_battle_mist_%d" % (index + 1))
		if image != null:
			textures.append(image)
	if textures.is_empty():
		hide()

func set_sources(next: Array) -> void:
	sources = next
	queue_redraw()

func _process(delta: float) -> void:
	if sources.is_empty() or not awake:
		return
	clock = fmod(clock + delta, 7200.0)
	# Vapour drifts slowly; 30 Hz repaints are indistinguishable and leave the
	# frame budget to the battle layer.
	redraw_clock += delta
	if redraw_clock < 1.0 / 30.0:
		return
	redraw_clock = 0.0
	queue_redraw()

func _draw() -> void:
	if textures.is_empty():
		return
	for source in sources:
		var seconds: float = source.get("seconds", 0.0)
		var age: float = clock - source.get("born", clock)
		if seconds > 0.0 and age >= seconds:
			continue
		var fade := 1.0 if seconds <= 0.0 else clampf(age / seconds, 0.0, 1.0)
		var grow := 1.0 if seconds <= 0.0 else lerpf(.68, 1.16, 1.0 - pow(1.0 - fade, 2.2))
		var seed: int = source.get("seed", 0)
		var origin: Vector2 = source.get("at", Vector2.ZERO)
		var reach: float = source.get("reach", 56.0) * grow
		var alpha: float = source.get("alpha", .18) * (1.0 if seconds <= 0.0 else 1.0 - fade * .55)
		var depths := 3 if seconds > 0.0 else 2
		for layer in LAYERS:
			var depth := int(layer[0])
			if depth >= depths or (reduced and depth != 0):
				continue
			var texture: Texture2D = textures[(seed + depth) % textures.size()]
			var sway := 0.0 if reduced else sin(clock * .21 + seed * 1.7 + depth * 2.3) * reach * .10
			var rise := 0.0 if reduced else cos(clock * .17 + seed * 1.1 + depth) * reach * .05
			var angle := 0.0 if reduced else sin(clock * .07 + seed + depth) * .22 + float(layer[2])
			var size := Vector2(reach * 2.34, reach * 1.52) * float(layer[1])
			var tint: Color = TONES[(seed + depth) % TONES.size()]
			tint.a = alpha * float(layer[1])
			draw_set_transform(origin + Vector2(sway, rise), angle, Vector2(1.0, .74))
			draw_texture_rect(texture, Rect2(-size * .5, size), false, tint)
	draw_set_transform(Vector2.ZERO)
