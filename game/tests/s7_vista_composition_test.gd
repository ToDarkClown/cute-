extends SceneTree
## Inspect the live player AppScene and the actual route/prop footprints.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app
var rows := {}
var failures := []
var checks := 0
var output := ""
var baseline := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func enter(id: String) -> void:
	app.close_modal()
	app.new_mission(false,id)
	app.paused = true
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	await process_frame
	await process_frame
	check(app.model.state.battle.level == id and app.model.state.battle.phase == "prep",id+" main entry")

func vector(p: Vector2) -> Array:
	return [p.x,p.y]

func box(r: Rect2) -> Array:
	return [r.position.x,r.position.y,r.size.x,r.size.y]

func same_geometry(a: Variant, b: Variant) -> bool:
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not same_geometry(a[i],b[i]):
				return false
		return true
	if (a is float or a is int) and (b is float or b is int):
		# Saved JSON decimal round trips must not be treated as route movement.
		return absf(float(a)-float(b)) < .001
	return a == b

func inspect(id: String) -> void:
	var view = app.main_view
	var board: Dictionary = view._vista_board(false)
	var out := {}
	out.lanes = board.lanes
	out.goal = app.model.state.battle.goal.kind
	for key in ["roads","pads","facilities","entries","goals","wetlands"]:
		out[key] = board[key].map(vector)
	if baseline.has(id):
		for key in ["lanes","goal","roads","pads","facilities","entries","goals","wetlands"]:
			check(same_geometry(out[key],baseline[id][key]),id+" preserves before/after gameplay geometry "+key)
	out.protected = board.protected.map(box)
	out.props = []
	for node in view.decor_nodes + view.vista_ground_nodes:
		if node is Sprite2D and node.visible and node.texture != null:
			out.props.append({"rect":box(node.transform * node.get_rect()),"alias":str(node.get_meta("alias","")),"group":str(node.get_meta("vista_group","")),"snow":str(node.get_meta("snow_holiday_tree",""))})
	var plan: Array = view.vista_plan.get("groups",[])
	out.groups = plan.map(func(d): return {"id":d.id,"infield":d.get("infield",false)})
	if id in ["G212","G226"] and not "--baseline" in OS.get_cmdline_user_args():
		check(bool(view.vista_plan.get("authored_clearing",false)),id+" hand-made composition really loaded")
		var inside := 0
		for prop in out.props:
			if prop.snow != "" and prop.rect[1]+prop.rect[3] >= 115.0 and prop.rect[1]+prop.rect[3] <= 465.0:
				inside += 1
		check(inside >= 2,id+" evergreens not all at top/bottom rim")
		check(view.snowbank.animals.size() >= 3,id+" retained squirrels")
	rows[id] = out

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	output = args[0]
	var before := output.get_base_dir().get_base_dir().path_join("before/s7_vista_composition_test.json")
	if not "--baseline" in args and FileAccess.file_exists(before):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(before))
		if saved is Dictionary:
			baseline = saved.get("layouts",{})
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await process_frame
	await process_frame
	app.model.state.settings.reduced_motion = false
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	var ids: Array = ["G006","G067","G103","G112","G134","G166","G208","G212","G225","G226","G250","G252","G266","G283","G300"]
	for arg in args:
		if arg.begins_with("levels="):
			ids = Array(arg.trim_prefix("levels=").split(","))
		elif arg == "--all":
			ids = app.model.campaign.ids()
	for id in ids:
		await enter(id)
		inspect(id)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			check(image.save_jpg(output.get_base_dir().path_join(id+".jpg"),0.94)==OK,id+" screenshot")
	app.audio.stop_all()
	check(app.flush_save(),"isolated save flushed")
	var file := FileAccess.open(output,FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"layouts":rows}))
	file.close()
	print("ROOMS ",checks," failures ",failures)
	quit(int(not failures.is_empty()))
