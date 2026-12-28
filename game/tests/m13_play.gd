extends "res://scripts/garden_guard/m13/player.gd"
## Test/launcher adapter; screenshots and automation never enter the candidate host.
var observations:Array=[]
func verify(ok:bool,label:String)->void:
	observations.append({"ok":ok,"label":label})
	if not ok:failures.append(label)
func frames(n:int)->void:
	for i in n:await process_frame
func click_point(pos:Vector2,button:MouseButton=MOUSE_BUTTON_LEFT)->void:
	var move:=InputEventMouseMotion.new();move.position=pos;move.global_position=pos
	root.push_input(move,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=pos;e.global_position=pos;e.button_index=button;e.pressed=down
		root.push_input(e,true);await process_frame
	await frames(4)
func click_control(c:Control)->void:
	if is_instance_valid(c):await click_point(c.get_global_transform_with_canvas()*(c.size/2.0))
func shot(name_:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(report_path.get_base_dir().path_join(name_+".png"))==OK,"截图 "+name_)
func on_player_ready()->void:
	var cmd:=option_("--check=")
	if cmd.is_empty():return
	match cmd:
		"opening":
			await frames(4);await shot("opening")
			verify(is_instance_valid(app.main_view) and app.model.state.battle.level==opening.id,"真实战场已显示")
			app.show_levels();await frames(4);await shot("level-select")
			verify(app.model.campaign.browsing,"原生战役选关")
		"m13-perf-sample":
			await load("res://tests/m13_perf_sample.gd").run(self)
		"m13-pressure18", "m13-pressure24":
			await load("res://tests/m13_pressure_extra.gd").run(self,18 if cmd=="m13-pressure18" else 24)
		"m13-live-actions", "m13-identity":
			var p=load("res://tests/m13_identity_probe.gd" if cmd=="m13-identity" else "res://tests/m13_action_watch.gd")
			if p==null:verify(false,"M13 identity probe missing")
			else:await p.run(self)
		_:verify(false,"未知专项 "+cmd)
	opening.checks=observations
	finish()
