extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
func _initialize() -> void:
	var m=Model.new()
	assert(m.state.schema_version==5)
	assert(m.start_mission())
	assert(m.is_s5())
	m.farm(0);assert(m.place("bigmouth",0));assert(m.start_wave())
	for i in range(200):m.tick()
	print("S5_SMOKE_OK ",m.state.battle.phase," ",m.state.battle.tick)
	quit()
