extends SceneTree

const Gate = preload("res://scripts/garden_guard/audio_terms.gd")
const Host = preload("res://scripts/garden_guard/app.gd")
const Campaign = preload("res://scripts/garden_guard/m14/player.gd")

func _initialize() -> void:
	call_deferred("run")

func choose(gate: CanvasLayer, agree: bool) -> void:
	await process_frame
	var card := gate.find_child("WelcomeCard", true, false) as Panel
	assert(card != null and not card.clip_contents)
	var backdrop := card.get_parent() as Control
	assert(backdrop != null and backdrop.name == "Backdrop")
	var meadow := backdrop.find_child("MeadowBackground", true, false) as TextureRect
	assert(meadow != null and meadow.texture != null)
	var plaque := card.find_child("TitlePlaque", true, false) as PanelContainer
	assert(plaque != null and plaque.visible)
	var hero := card.find_child("HeroStage", true, false) as Control
	assert(hero != null and hero.visible)
	var bunny := card.find_child("WelcomeBunny", true, false) as AnimatedSprite2D
	assert(bunny != null and bunny.animation == &"idle" and bunny.is_playing())
	for i in bunny.sprite_frames.get_frame_count(&"idle"):
		var frame := bunny.sprite_frames.get_frame_texture(&"idle", i) as AtlasTexture
		assert(frame.region == Rect2(i * 128, 0, 128, 64))
	var music_box := card.find_child("MusicBox", true, false) as TextureRect
	assert(music_box != null and music_box.texture != null)
	var vp_rect := root.get_visible_rect()
	var card_rect := card.get_global_rect()
	assert(absf(card_rect.get_center().x - vp_rect.get_center().x) < 3.0)
	assert(card_rect.position.y >= 24.0 and card_rect.end.y <= vp_rect.end.y - 8.0)
	var summary := card.find_child("Summary", true, false) as Control
	var full_terms := card.find_child("FullTerms", true, false) as RichTextLabel
	var details := card.find_child("Details", true, false) as Button
	var agree_btn := card.find_child("Agree", true, false) as Button
	var exit_btn := card.find_child("Exit", true, false) as Button
	var back_btn := card.find_child("Back", true, false) as Button
	assert(summary.visible and not full_terms.visible and details.visible)
	assert(agree_btn.visible and exit_btn.visible and not back_btn.visible)
	assert(hero.get_global_rect().end.y <= summary.get_global_rect().position.y + 18.0)
	assert(summary.get_global_rect().end.y <= agree_btn.get_global_rect().position.y + 18.0)
	details.pressed.emit()
	await process_frame
	assert(full_terms.visible and not summary.visible and not hero.visible)
	assert(back_btn.visible and agree_btn.visible and not exit_btn.visible)
	assert(not FileAccess.file_exists(Gate.RECEIPT) or not agree)
	back_btn.pressed.emit()
	await process_frame
	assert(summary.visible and not full_terms.visible and hero.visible)
	assert(agree_btn.visible and exit_btn.visible and not back_btn.visible)
	assert(details.has_focus())
	(agree_btn if agree else exit_btn).pressed.emit()

func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(1)
		return
	var root_dir := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var policy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_dir.path_join("tools/policy_garden_guard_opentracks.json")))
	for track in policy.tracks:
		var stream := load(track.file) as AudioStreamMP3
		assert(stream != null and stream.get_length() > 0)
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(stream.data)
		assert(digest.finish().hex_encode() == track.sha256)
	print("PASS Godot MP3 resources: ", policy.tracks.size())
	var host := Node.new()
	root.add_child(host)
	assert(not FileAccess.file_exists(Gate.RECEIPT))
	var body := FileAccess.get_file_as_string(Gate.TERMS).strip_edges()
	assert("不得提取" in Gate.localized(body, false) and "Do not extract" not in Gate.localized(body, false))
	assert("Do not extract" in Gate.localized(body, true) and "不得提取" not in Gate.localized(body, true))
	var settings := VBoxContainer.new()
	host.add_child(settings)
	Gate.settings_link(settings)
	settings.get_node("MusicTerms").button_pressed = true
	assert(settings.get_child(1).visible and settings.get_child(1).text == Gate.localized(body, Gate.english_ui()))
	settings.get_node("MusicTerms").button_pressed = false
	assert(not settings.get_child(1).visible)
	settings.free()
	var gate := Gate.new()
	choose.call_deferred(gate, true)
	assert(await gate.confirm(host))
	assert(host.process_mode == Node.PROCESS_MODE_INHERIT)
	assert(FileAccess.get_file_as_string(Gate.RECEIPT) == body.sha256_text())
	await process_frame
	assert(await Gate.new().confirm(host))
	assert(host.get_child_count() == 0)
	var outdated := FileAccess.open(Gate.RECEIPT, FileAccess.WRITE)
	outdated.store_string("old")
	outdated.close()
	gate = Gate.new()
	choose.call_deferred(gate, false)
	assert(not await gate.confirm(host))
	assert(FileAccess.get_file_as_string(Gate.RECEIPT) == "old")
	print("PASS audio terms: agree, remember, revised terms, reject")
