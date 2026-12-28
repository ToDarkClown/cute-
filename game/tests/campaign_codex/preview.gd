extends ColorRect
const Book = preload("res://tests/campaign_codex/book.gd")

func _ready() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		push_error("Preview requires an isolated --test-user")
		get_tree().quit(2)
		return
	var book := Book.new()
	add_child(book)
	book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	book.close_requested.connect(func(): get_tree().quit())
	if "--codex-check" in OS.get_cmdline_user_args():
		await _verify(book)

func _verify(book: Book) -> void:
	var seen := {}
	var errors := PackedStringArray()
	var counts := [8,14,14,13]
	for section in 4:
		book._open(section)
		if book.entries.size() != counts[section]:
			errors.append("section %d" % section)
		for i in book.entries.size():
			book._select(i)
			var item: Dictionary = book.catalog.tabs[section][i]
			if section == 0:
				for branch in 2:
					for stage in 3:
						book._choose(branch,stage)
						if book.frames == null or not book.frames.has_animation("attack"):
							errors.append(item.id)
						elif stage:
							seen[book.frames.get_instance_id()] = true
						await get_tree().process_frame
			if section == 1 and book.frames == null:
				errors.append(item.id)
			if section == 2 and not item.has("actor"):
				errors.append(item.id)
			await get_tree().process_frame
			if book.paper.size.x > book.scroll.size.x + 1:
				errors.append("overflow " + item.id)
	if seen.size() != 32:
		errors.append("missing evolution frames")
	print("Campaign codex errors ", errors)
	get_tree().quit(0 if errors.is_empty() else 1)

