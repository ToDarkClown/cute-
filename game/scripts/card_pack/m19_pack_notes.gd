extends RefCounted
## Read-only notes for a paid pack. The collectible is (persistent slot, star),
## not just an actor or its historical best star. Never issues currency.
const Cards = preload("res://scripts/garden_guard/s5_card_collection.gd")
const FontUI = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")

static func current() -> bool:
	return bool(Engine.get_meta("garden_guard_player", false))

static func cells(payload: Resource) -> Array:
	var found: Array = []
	if payload != null:
		var ids: Array = payload.meta.get("new_ids", [])
		for card in payload.cards:
			if str(card.card_id) in ids:
				found.append({"id":str(card.card_id),"star":int(card.star)})
	return found

static func serial(card: Resource) -> int:
	var entries := Cards.catalog()
	for slot in range(entries.size()):
		if str(entries[slot].id) == str(card.card_id):
			return (int(card.star) - 1) * entries.size() + slot + 1
	return 0

static func summarize(profile: Dictionary, payload: Resource) -> Dictionary:
	var fresh := cells(payload)
	var new_keys := {}
	for cell in fresh:
		new_keys["%s:%d" % [cell.id, cell.star]] = true
	var pages := Cards.dex_pages()
	var dex: Dictionary = profile.get("card_dex", {})
	var total := 0
	var available := 0
	var pages_done := 0
	var near := false
	var stars_count := {}
	var stars_total := {}
	var touched_stars := {}
	var actors := {}
	var actor_total := {}
	var touched_actors := {}
	for page in pages:
		var owned := 0
		var added := 0
		for cell in page:
			available += 1
			var id := str(cell.id)
			var star := int(cell.star)
			actor_total[id] = int(actor_total.get(id,0)) + 1
			stars_total[star] = int(stars_total.get(star,0)) + 1
			if not Cards.has_cell(dex,id,star): continue
			owned += 1
			total += 1
			stars_count[star] = int(stars_count.get(star,0)) + 1
			actors[id] = int(actors.get(id,0)) + 1
			if new_keys.has("%s:%d" % [id,star]):
				added += 1
				touched_stars[star] = true
				touched_actors[id] = true
		if added:
			if owned == page.size(): pages_done += 1
			elif owned == page.size() - 1: near = true
	var headline := "重复卡 · 返还已入账" if fresh.is_empty() else "新入册 %d 张" % fresh.size()
	var completed_rank := 0
	for star in touched_stars:
		if stars_count.get(star,0) == stars_total[star]: completed_rank = maxi(completed_rank, int(star))
	var complete_actor := ""
	var opened_cards: Array = payload.cards if payload != null else []
	for card in opened_cards:
		var id := str(card.card_id)
		if touched_actors.has(id) and actors.get(id,0) == actor_total.get(id,-1):
			complete_actor = str(card.display_name)
			break
	if not fresh.is_empty():
		if available > 0 and total == available: headline = "花园全册集齐"
		elif completed_rank: headline = "%s星分册集齐" % ["零","一","二","三","四","五"][completed_rank]
		elif pages_done > 0: headline = "集齐 %d 页 · 翻开查看页奖" % pages_done
		elif not complete_actor.is_empty(): headline = "%s · 五星谱已齐" % complete_actor
		elif near: headline += " · 一页只差一张"
	return {"cells":fresh,"count":total,"capacity":available,"title":headline,
		"completed_pages":pages_done,"completed_star":completed_rank,"completed_actor":complete_actor,"near":near}

## A folded paper slip, botanical stitch and ink text. Draw once when static;
## its short arrival tween never talks to the shop, album model or wallet.
class FieldSlip extends Control:
	var left_ink := Color("315942")
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var points := PackedVector2Array([Vector2(4,2),Vector2(w-18,2),Vector2(w-2,16),Vector2(w-4,h-3),Vector2(5,h),Vector2(0,h-9)])
		var shadow := PackedVector2Array()
		for point in points: shadow.append(point+Vector2(1,3))
		draw_colored_polygon(shadow,Color("46322263"))
		draw_colored_polygon(points,Color("f9edd1"))
		draw_colored_polygon(PackedVector2Array([Vector2(w-18,2),Vector2(w-18,16),Vector2(w-2,16)]),Color("dac296"))
		draw_dashed_line(Vector2(26,h-5),Vector2(w-18,h-5),Color("bfa477ab"),1.,3.,true)
		var stem := PackedVector2Array([Vector2(9,h-8),Vector2(13,h-14),Vector2(15,h-21),Vector2(18,h-26)])
		draw_polyline(stem,left_ink,1.5,true)
		draw_colored_polygon(PackedVector2Array([Vector2(14,h-17),Vector2(8,h-17),Vector2(5,h-22),Vector2(11,h-21)]),Color("70945b"))
		draw_colored_polygon(PackedVector2Array([Vector2(15,h-20),Vector2(17,h-26),Vector2(23,h-28),Vector2(20,h-22)]),Color("80a268"))

static func mount(parent: Control, summary: Dictionary, large: bool, reduced: bool) -> void:
	var slip := FieldSlip.new()
	slip.name = "M19CollectionSlip"
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(slip)
	var width := 400.0 if large else 365.0
	slip.position = Vector2((parent.size.x - width)*0.5, -53)
	slip.size = Vector2(width,36.0)
	var caption := Label.new()
	caption.name = "M19CollectionSlipText"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.text = "%s    ·    %d / %d" % [summary.title,summary.count,summary.capacity]
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.add_theme_font_override("font",FontUI)
	caption.add_theme_font_size_override("font_size",17 if large else 16)
	caption.add_theme_color_override("font_color",Color("3a5543"))
	slip.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_left = 24
	caption.offset_right = -17
	if not reduced:
		var landing := slip.position
		slip.position = landing+Vector2(0,7)
		slip.modulate.a = 0.0
		var tw := slip.create_tween().set_parallel()
		tw.tween_property(slip,"position",landing,.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(slip,"modulate:a",1.0,.19)

## Imprints travel into the open book on first visit to this result. At most
## five small portrait slips; no viewport, input locks, WAVs or ledger calls.
static func tuck_into_book(layer: Control, payload: Resource, reduced: bool) -> void:
	if reduced or payload == null: return
	var ids: Array = payload.meta.get("new_ids", [])
	if ids.is_empty(): return
	var index := 0
	for card in payload.cards:
		if str(card.card_id) not in ids or card.front_texture == null: continue
		var ticket := Panel.new()
		ticket.name = "M19FiledCard%d" % index
		ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ticket.z_index = 2
		var mount := StyleBoxFlat.new()
		mount.bg_color = Color("fff4d9")
		mount.border_color = card.star_color().darkened(.22)
		mount.set_border_width_all(2)
		mount.set_corner_radius_all(5)
		mount.shadow_color = Color("422d2544")
		mount.shadow_size = 3
		ticket.add_theme_stylebox_override("panel", mount)
		layer.add_child(ticket)
		ticket.size = Vector2(46,58)
		ticket.pivot_offset = ticket.size*.5
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = card.front_texture
		ticket.add_child(icon)
		icon.position = Vector2(4,4)
		icon.size = Vector2(38,42)
		var edition := Label.new()
		edition.text = "★".repeat(clampi(int(card.star),1,5))
		edition.add_theme_font_override("font",FontUI)
		edition.add_theme_font_size_override("font_size",8)
		edition.add_theme_color_override("font_color",Color("89623b"))
		edition.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		edition.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ticket.add_child(edition)
		edition.position = Vector2(0,43)
		edition.size = Vector2(46,12)
		var start := Vector2(layer.size.x*.5 + (index - (ids.size()-1)*.5)*52, layer.size.y*.72)
		var target := Vector2(layer.size.x*.5+(index-2)*6.0,layer.size.y*.46)
		ticket.position = start
		ticket.rotation = deg_to_rad((index-2)*5.)
		var tw := ticket.create_tween()
		tw.tween_interval(index*.035)
		tw.tween_property(ticket,"position",target,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(ticket,"rotation",0.,.32)
		tw.parallel().tween_property(ticket,"scale",Vector2(.58,.58),.32)
		tw.parallel().tween_property(ticket,"modulate:a",0.,.16).set_delay(.16)
		tw.tween_callback(ticket.queue_free)
		index += 1
