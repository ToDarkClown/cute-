extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var service=preload("res://scripts/garden_guard/audio_service.gd").new();root.add_child(service)
	service.garden.stop();service.battle.stop()
	var checks: Array=[]
	for id in ["spore_pop","bell_chime","root_rustle","pod_snap"]:
		service.sound(id,true)
		var playing=false
		for player in service.effects:
			if player.playing and player.stream!=null:playing=true
		checks.append({"sound":id,"native_player_started":playing})
		await create_timer(.7).timeout
	service.stop_all();await create_timer(.1).timeout
	var args=OS.get_cmdline_user_args()
	if args.size()>0:
		var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"human_listening_quality_claimed":false},"\t"));f.close()
	service.free();quit()
