extends SceneTree

const Gate = preload("res://scripts/garden_guard/audio_terms.gd")
const Host = preload("res://scripts/garden_guard/app.gd")
const Campaign = preload("res://scripts/garden_guard/m14/player.gd")

func _initialize() -> void:
	call_deferred("run")

func choose(gate: CanvasLayer, agree: bool) -> void:
	var actions := gate.get_child(0).get_child(0).get_child(2)
	actions.get_child(1 if agree else 0).pressed.emit()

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
	var gate := Gate.new()
	choose.call_deferred(gate, true)
	assert(await gate.confirm(host))
	assert(host.process_mode == Node.PROCESS_MODE_INHERIT)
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
