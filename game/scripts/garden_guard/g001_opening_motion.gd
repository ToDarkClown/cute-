extends Node2D

# G001 only. All water marks live in the painted pond's 960x540 board space,
# between the shore and lily pads. The windmill alone inherits prop feedback.
const HUB := Vector2(146, 140)
const GLINTS := [
	Vector2(29, 447), Vector2(62, 456), Vector2(22, 483), Vector2(125, 477),
	Vector2(72, 501), Vector2(40, 523), Vector2(111, 520), Vector2(151, 530),
]
const RIPPLES := [Vector2(31, 501), Vector2(84, 471)]

var elapsed := 0.0
var _last_draw := 0.0
var _view
var _sails: Sprite2D
var _reduced := false


static func attach(view, mill: Sprite2D, art) -> void:
	var body: Texture2D = art.texture("s74_g001_mill_body")
	var blades: Texture2D = art.texture("s74_g001_mill_sails")
	if body == null or blades == null or body.get_size() != mill.texture.get_size() or blades.get_size() != body.get_size():
		return # Keep the complete still, never draw two sets of sails.
	mill.texture = body
	var sails := Sprite2D.new()
	sails.name = "G001MillSails"
	sails.centered = false
	sails.texture = blades
	sails.position = mill.offset + HUB
	sails.offset = -HUB
	mill.add_child(sails)

	var pond := new()
	pond.name = "G001PondRipples"
	pond._view = view
	pond._sails = sails
	pond._reduced = view.app.model.state.settings.reduced_motion
	mill.get_parent().add_child(pond)
	mill.tree_exiting.connect(pond._retire, CONNECT_ONE_SHOT)


func _retire() -> void:
	# clear_decor() can immediately rebuild the same scene, before queue_free.
	set_process(false)
	hide()
	name = "RetiredPond"
	queue_free()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _view.presentation_hidden():
		return
	var app = _view.app
	var reduced: bool = app.model.state.settings.reduced_motion
	if reduced != _reduced:
		_reduced = reduced
		_sails.rotation = 0.0
		queue_redraw()
	if reduced or app.modal_open or (app.paused and app.model.state.battle.get("phase", "") != "prep"):
		return
	# Real time, not combat speed. Gentle gusts never reverse the sails.
	var step := minf(delta, 0.1)
	elapsed += step
	var wind := 0.34 + 0.085 * sin(elapsed * 0.81) + 0.026 * sin(elapsed * 1.93)
	_sails.rotation = fposmod(_sails.rotation + step * wind, TAU)
	if elapsed - _last_draw >= 0.05:
		_last_draw = elapsed
		queue_redraw()


func _draw() -> void:
	if _reduced:
		return
	for i in GLINTS.size():
		var t := fposmod(elapsed * (0.28 + 0.023 * (i % 4)) + 0.38197 * i, 1.0)
		var at: Vector2 = GLINTS[i] + Vector2(17.0, 3.0) * (t - 0.5)
		var fade := sin(t * PI)
		_crest(at, 4.0 + 5.0 * fade, -1.2, 0.44 * fade)
		if i % 2 == 0:
			_crest(at + Vector2(-3, 3), 4.0, -0.65, 0.28 * fade)
	for i in RIPPLES.size():
		var t := fposmod(elapsed * (0.24 + 0.05 * i) + 0.5 * i, 1.0)
		var at: Vector2 = RIPPLES[i] + Vector2(4, 1) * t
		var radius := 4.0 + 15.0 * t
		var fade := sin(t * PI)
		_crest(at, radius, radius * 0.31, 0.43 * fade)
		_crest(at + Vector2(1, -1), radius * 0.74, -radius * 0.23, 0.29 * fade)


func _crest(at: Vector2, radius: float, depth: float, alpha: float) -> void:
	var points := PackedVector2Array()
	for k in range(-3, 4):
		var u := float(k) / 3.0
		points.append(at + Vector2(radius * u, depth * (1.0 - u * u)))
	draw_polyline(points, Color(0.90, 1.0, 0.87, alpha), 1.25, true)
