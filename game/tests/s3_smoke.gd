extends SceneTree
func _initialize() -> void:
	var model=preload("res://scripts/garden_guard/model.gd").new()
	var store=preload("res://scripts/garden_guard/save_store.gd").new()
	print("FRESH ",store.valid(model.state)," ",store.error)
	model.start_mission();model.farm(0);model.place("bigmouth",0);model.place("bigmouth",1);model.place("healer",2)
	print("PREP ",store.valid(model.state)," ",store.error)
	model.start_wave()
	for i in range(20000):
		if model.state.battle.phase!="battle":break
		model.tick()
	print("RESULT ",model.state.battle.phase," HP ",model.state.battle.hp," VALID ",store.valid(model.state)," ",store.error)
	quit()
