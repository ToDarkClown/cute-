extends Button
## A cabinet prop with a real button hitbox, not a fourth pack or a purchase.
## The book and ink labels ignore input: mouse, keyboard, focus and screen readers share one control.
const Notes = preload("res://scripts/card_pack/m19_pack_notes.gd")
const Marks = preload("res://scripts/garden_guard/m19/album_marks.gd")
const Cards = preload("res://scripts/garden_guard/s5_card_collection.gd")
const FontUI = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const COVER = "res://assets/garden_guard/m19r_album/closed_album.webp"
const EXTENT := Vector2(210, 54)
var _title: Label
var _progress: Label
var _badge: Label
var _turn: Control
var _table: Control

func setup(profile: Dictionary, large: bool) -> void:
	custom_minimum_size = EXTENT
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	add_theme_stylebox_override("normal", _finish(Color("253e36"), Color("ae935f"), false))
	add_theme_stylebox_override("hover", _finish(Color("355345"), Color("edcb8d"), false))
	add_theme_stylebox_override("pressed", _finish(Color("20372e"), Color("caac73"), false))
	add_theme_stylebox_override("focus", _finish(Color.TRANSPARENT, Color("ffdc88"), true))
	var cover := TextureRect.new()
	cover.name = "DeckBookCover"
	cover.texture = load(COVER) as Texture2D
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cover.position = Vector2(5, 0)
	cover.size = Vector2(53, 53)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cover)
	_title = _ink("AlbumEntryTitle", Rect2(62, 3, 100, 28), 20 if large else 18, Color("ffedc6"))
	_title.text = "收藏卡册"
	_progress = _ink("AlbumEntryProgress", Rect2(63, 29, 95, 20), 14 if large else 13, Color("d1e0c3"))
	_turn = Control.new()
	_turn.name = "OpenFolioArrow"
	_turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn.position = Vector2(182, 17)
	_turn.size = Vector2(15, 20)
	add_child(_turn)
	_turn.draw.connect(func():
		_turn.draw_polyline(PackedVector2Array([Vector2(3,4),Vector2(9,10),Vector2(3,16)]),Color("d9be84"),2.0,true))
	_badge = _ink("DexBadge", Rect2(151, 16, 51, 23), 12, Color("fff1d3"))
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var seal := StyleBoxFlat.new()
	seal.bg_color = Color("943f37")
	seal.border_color = Color("c98866")
	seal.set_border_width_all(1)
	seal.set_corner_radius_all(4)
	_badge.add_theme_stylebox_override("normal", seal)
	refresh(profile)

func _finish(fill: Color, edge: Color, focus_only: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2 if focus_only else 1)
	style.set_corner_radius_all(7)
	if not focus_only:
		style.shadow_color = Color("1c17165e")
		style.shadow_size = 2
		style.shadow_offset = Vector2(0,2)
	return style

func _ink(key:String, rect:Rect2, px:int, tint:Color) -> Label:
	var line := Label.new()
	line.name = key
	line.add_theme_font_override("font", FontUI)
	line.add_theme_font_size_override("font_size", px)
	line.add_theme_color_override("font_color", tint)
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.position = rect.position
	line.size = rect.size
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	return line

func refresh(profile: Dictionary) -> void:
	var info := Notes.summarize(profile,null)
	_progress.text = "已藏 %d/%d" % [int(info.count), int(info.capacity)]
	var badge_text := ""
	var deck: Dictionary = profile.get("card_dex",{})
	var visited: Array = profile.get("card_dex_completed_seen",[])
	var pages := Cards.dex_pages()
	for i in pages.size():
		if i not in visited and Cards.page_complete(pages[i],deck):
			badge_text = "可领奖"
			break
	var fresh := Marks.read(profile).size()
	if badge_text.is_empty() and (fresh>0 or not profile.get("card_dex_new",[]).is_empty()):
		badge_text = "新 %d" % fresh if fresh>0 else "有新卡"
	_badge.text = badge_text
	_badge.visible = not badge_text.is_empty()
	_turn.visible = not _badge.visible
	tooltip_text = "翻开收藏卡册 · %s%s（无需购买）" % [_progress.text, " · "+badge_text if _badge.visible else ""]
	accessibility_name = "收藏卡册，%s%s" % [_progress.text, "，"+badge_text if _badge.visible else ""]

func dock(table: Control) -> void:
	_table = table
	size = EXTENT
	_table.resized.connect(_place)
	get_parent_control().item_rect_changed.connect(_place)
	_place()
	_place.call_deferred()

func _place() -> void:
	if not is_instance_valid(_table) or not is_instance_valid(get_parent_control()): return
	# The cabinet uses a fit-scaled logical canvas. Reserve the strip below exit/tools and above
	# the felt (y=128). The receipt sits at center (724 wide); keep its right edge clear.
	var corner := Vector2(_table.size.x - 45.0 - EXTENT.x, 68)
	if corner.x < (_table.size.x+724.0)*0.5+6.0:
		corner.y = 122.0
	position = corner - get_parent_control().position
