extends SceneTree
## Mounts the real cabinet window and plays a few frames of 连珠小径, then
## advances a level through the result panel code path. Catches wiring mistakes
## that headless rules tests cannot see.

var app: Node
var steps: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func mark(text: String) -> void:
	steps.append(text)
	print("[smoke] ", text)

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	mark("instancing")
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(6)
	mark("mode pet")
	app.switch_mode("pet")
	await frames(6)
	mark("start activity mode=" + str(app.model.state.mode) + " activity_empty=" + str(app.model.state.camp.activity.is_empty()) + " busy=" + str(app.model.camp_goals.busy() if app.model.camp_goals.has_method("busy") else "?"))
	var started: bool = app.model.camp_goals.start_activity("play_marble")
	mark("started=" + str(started))
	if not started:
		quit(1)
		return
	app.resize_companion()
	await frames(10)
	var activity: Dictionary = app.model.state.camp.activity
	mark("level=" + str(activity.get("level")) + " wave=" + str(activity.get("stage")))
	var view: Control = app.current_window_view() if app.has_method("current_window_view") else null
	mark("advanced=" + str(app.model.camp_goals.start_activity("play_marble")))
	# Simulate a cleared level and drive the frame loop through the result card.
	activity.level_done = true
	activity.stage = 1
	await frames(20)
	mark("level_done frames ok")
	var next: bool = app.model.camp_goals.activity_tick != null
	mark("tick wired=" + str(next))
	app.model.camp_goals.stop_activity()
	await frames(4)
	mark("SMOKE_OK")
	quit(0)
