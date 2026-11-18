extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
func _initialize() -> void:
	var m=Model.new()
	assert(m.state.schema_version==4)
	assert(m.start_mission())
	m.farm(0);assert(m.place("bigmouth",0));assert(m.place("bigmouth",1));assert(m.place("healer",2));assert(m.start_wave())
	for i in range(3000):
		if m.state.battle.phase!="battle":break
		m.tick()
		var store=Store.new()
		if not store.valid(m.state):push_error(store.error);quit(1);return
	print(JSON.stringify({"phase":m.state.battle.phase,"tick":m.state.battle.tick,"hp":m.state.battle.hp}))
	quit(0)
