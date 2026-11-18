extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var stage=Node2D.new();root.add_child(stage)
	var bg=Sprite2D.new();bg.texture=load("res://assets/garden_guard/scene_garden_02.svg");bg.centered=false;stage.add_child(bg)
	var road=Sprite2D.new();road.texture=load("res://assets/garden_guard/road_overlay_02.svg");road.centered=false;stage.add_child(road)
	var i=0
	for id in ["bigmouth","healer","longneck","fog","mushroom"]:
		var sprite=AnimatedSprite2D.new();sprite.sprite_frames=load("res://assets/animations/garden_guard/"+("s3/" if id=="mushroom" else "")+id+".tres");sprite.position=Vector2(180+i*145,270);stage.add_child(sprite);sprite.play("attack" if id=="mushroom" else "idle");i+=1
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
