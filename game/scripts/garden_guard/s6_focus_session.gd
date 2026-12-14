extends RefCounted
## One opt-in session lives on the companion surface, not a disposable actor.
## No timer, event log, clock value or notification is stored in the profile.
const NOTICE := 3.6
var deadline := 0
var paused_ms := 0

func now_ms() -> int:
	return Time.get_ticks_msec()

func active() -> bool:
	return deadline > 0 or paused_ms > 0

func remaining_ms() -> int:
	return maxi(0, deadline - now_ms()) if deadline > 0 else paused_ms

func start(minutes: int) -> bool:
	if active():
		return false
	deadline = now_ms() + clampi(minutes, 1, 90) * 60000
	return true

func pause() -> void:
	var left := remaining_ms()
	if deadline > 0 and left > 0:
		paused_ms = left
		deadline = 0

func resume() -> void:
	if paused_ms > 0:
		deadline = now_ms() + paused_ms
		paused_ms = 0

func cancel() -> void:
	deadline = 0
	paused_ms = 0

func take_due(enabled: bool) -> bool:
	if deadline <= 0 or now_ms() < deadline:
		return false
	# The visible owner consumes the deadline before playing any gesture.
	cancel()
	return enabled

static func draw_note(item: CanvasItem, font: Font, center: Vector2) -> void:
	# Ink only: no widget, hit target, system notification or extra window.
	var text := "专注时间到"
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var span := roundf(width * .5)
	for i in 2:
		var radius := 13.0 - i
		var tint := Color("92a579") if i == 0 else Color("fff5dc")
		item.draw_rect(Rect2(center - Vector2(span, radius), Vector2(2*span, 2*radius)),tint)
		for side in [-1,1]:
			item.draw_circle(center + Vector2(side*span,0), radius, tint, true, -1.0, true)
	var baseline := (font.get_ascent(14) - font.get_descent(14)) * .5
	item.draw_string(font, center + Vector2(-span,baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("475c3c"))
