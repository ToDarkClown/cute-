extends RefCounted
## The lane endpoint is the foot of the ramp. Only the painted road continues
## under the loading deck. These offsets are never added to an actor route.
const Anchor = preload("res://scripts/garden_guard/s5_scene_anchor.gd")
const Bounce = preload("res://scripts/garden_guard/s7_4_scenery_bounce.gd")
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const TUCK := 48.0
const FOOT := Vector2(TUCK, 34)
const PLATE := Vector2(TUCK, -86)
const FOCUS := Vector2(TUCK, -14)
const DECK_WIDTH := 108.0

static func base_alias(snow: bool, equipped: bool) -> String:
	if equipped:
		return "s74_basket_dock_snow" if snow else "s74_basket_dock"
	return "s74_basket_snow" if snow else "s74_basket_harvest"

static func basket_tint(damaged: bool) -> Color:
	return Color("cf9b8c") if damaged else Color.WHITE

static func deck_rect(foot: Vector2, image: Texture2D) -> Rect2:
	var size := image.get_size() * (DECK_WIDTH / image.get_width())
	return Rect2(foot - Vector2(size.x * .5, size.y), size)

static func empty_dock_rect(foot: Vector2) -> Rect2:
	# Show more of the rear planks behind the open leaf-wrap skin. Keep the
	# front edge and ramp fixed so no exposed road appears during squash.
	return Rect2(foot - Vector2(DECK_WIDTH * .5, 62), Vector2(DECK_WIDTH, 62))

static func skin_rect(foot: Vector2, shape: Vector2) -> Rect2:
	# On the padded 112x100 skin canvas the basket touches the wood at ~93%.
	var seat := Rect2(foot - Vector2(36, 89), Vector2(82, 73))
	return Bounce.anchored_rect(seat, foot - Vector2(0, 21), shape)

static func draw(view, origin: Vector2, entry: Vector2, lane: int, damaged: bool) -> void:
	var app = view.app
	var id: String = app.cosmetic_visuals.scene_equipped(app.model.state.profile, "scene_basket")
	var snow: bool = view.route_surface.visual_theme_id.contains("snow")
	var key := "basket_%d" % lane
	var foot := entry + FOOT
	var base: Texture2D = app.art.texture(base_alias(snow, not id.is_empty()))
	var scale_now: Vector2 = view.scenery_feedback.flat_scale(key)
	var glow: float = view.scenery_feedback.flat_brightness(key)
	var light := Color(glow, glow, glow)
	var image: Texture2D = base
	var seat := Rect2()
	var tint := basket_tint(damaged)
	# Contact at the very front plank, not a free-standing oval below the basket.
	view.draw_texture_rect(Anchor.soft_shadow(), Rect2(foot - Vector2(63, 14), Vector2(126, 23)),
		false, Color(.22, .16, .20, .20))
	view.draw_texture_rect(Anchor.contact_shadow(), Rect2(foot - Vector2(55, 7), Vector2(110, 10)),
		false, Color(.22, .16, .18, .29))
	# Paid basket skins already contain a rim, shadow and damage state. Give
	# them the matching empty dock instead of stacking them over another basket.
	if id.is_empty() and base != null:
		seat = Bounce.anchored_rect(deck_rect(foot, base), foot, scale_now)
	else:
		if base != null:
			view.draw_texture_rect(base, empty_dock_rect(foot), false, light)
		image = app.cosmetic_visuals.scene_texture("scene_basket", id, "damaged" if damaged else "default")
		if image == null:
			return
		seat = skin_rect(foot, scale_now)
		tint = app.cosmetic_visuals.scene_tint(id, damaged)
	view.scenery_feedback.register_flat(key, image, Rect2(seat.position - origin, seat.size))
	if id == "m18_basket_neon" and AbstractSkins18.tube_revision() and view.has_method("show_neon_basket"):
		view.show_neon_basket(lane, image, seat, tint * light)
	else:
		view.draw_texture_rect(image, seat, false, tint * light)
	if damaged:
		var mark := seat.position + seat.size * Vector2(.78, .44)
		view.draw_circle(mark, 7, Color("fff0ca"), true, -1, true)
		view.draw_arc(mark, 7, 0, TAU, 20, Color("994d41"), 1.5, true)
		view.draw_line(mark - Vector2(0, 4), mark, Color("994d41"), 2, true)
		view.draw_circle(mark + Vector2(0, 3), 1, Color("994d41"))
