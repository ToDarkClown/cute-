extends Control
## 重用同一个绘制层。每次传递只保存一个有限数量的粒子批次。

const CoinIcon = preload("res://scripts/card_pack/coin_icon.gd")
const GOLD := Color("ffe1a0")

var _source: Callable
var _target: Callable
var _count := 0
var _wallet := false
var _progress := 0.0
var _last_arrival := 0.0
var _halo_at: Callable
var _halo_strength := 0.0
var _halo_progress := 0.0

func fly(source: Callable, target: Callable, count: int, wallet: bool) -> void:
	_source = source
	_target = target
	_count = count
	_wallet = wallet
	_last_arrival = 0.0
	for i in _count:
		_last_arrival = maxf(_last_arrival, _delay(i) + _flight_duration(i))
	flight_progress(0.0)

func flight_progress(progress: float) -> void:
	_progress = progress
	queue_redraw()

func halo(at: Callable, strength: float) -> void:
	_halo_at = at
	_halo_strength = strength
	halo_progress(0.0)

func halo_progress(progress: float) -> void:
	_halo_progress = progress
	queue_redraw()

func clear() -> void:
	_count = 0
	_halo_strength = 0.0
	queue_redraw()

func arriving_fraction(progress: float) -> float:
	var first := _flight_duration(0)
	return clampf(inverse_lerp(first, _last_arrival, progress * _last_arrival), 0.0, 1.0)

func _delay(index: int) -> float:
	return float(index) / float(_count) * 0.30

func _flight_duration(index: int) -> float:
	return 0.63 + float(index % 4) * 0.022

func _draw() -> void:
	if _count > 0 and _progress < 1.0:
		var source: Vector2 = _source.call()
		var target: Vector2 = _target.call()
		var elapsed := _progress * _last_arrival
		for i in _count:
			var t := (elapsed - _delay(i)) / _flight_duration(i)
			if t < 0.0 or t >= 1.0:
				continue
			var spread := float(i % 7 - 3)
			var from := source + Vector2(spread * 6.0, float(i % 3 - 1) * 8.0)
			var arc := from.lerp(target, 0.52) + Vector2(spread * 21.0, -38.0 - float(i % 4) * 13.0)
			var eased := t * (0.65 + 0.35 * t)
			var point := from.lerp(arc, eased).lerp(arc.lerp(target, eased), eased)
			var alpha := minf(1.0, (1.0 - t) * 8.0)
			if _wallet:
				var edge := 13.0 + float(i % 4) * 2.0
				draw_set_transform(point, spread * (0.18 + t * 0.13), Vector2(0.76 + 0.24 * absf(cos(t * 7.0 + i)), 1.0))
				draw_texture_rect(CoinIcon.texture(), Rect2(Vector2.ONE * -edge * 0.5, Vector2.ONE * edge), false, Color(1, 1, 1, alpha))
				draw_set_transform(Vector2.ZERO)
			else:
				draw_circle(point, 1.8 + float(i % 3) * 0.65, Color(GOLD, alpha), true, -1.0, true)
	if _halo_strength > 0.0 and _halo_progress < 1.0:
		var center: Vector2 = _halo_at.call()
		var alpha := (1.0 - _halo_progress) * _halo_strength
		var radius := lerpf(11.0, 42.0 + _halo_strength * 54.0, _halo_progress)
		draw_circle(center, radius * 0.75, Color(GOLD, alpha * 0.12), true, -1.0, true)
		draw_arc(center, radius, 0.0, TAU, 48, Color(GOLD, alpha), 1.5, true)
