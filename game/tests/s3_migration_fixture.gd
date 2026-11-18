extends SceneTree
const Old=preload("res://scripts/garden_guard/s3_frozen/model.gd")
func _initialize() -> void:
	var m=Old.new()
	for l in m.data.levels:
		if l.id in ["L01","L02","L03","L04","L05","L06"]:m.state.profile.cleared.append(l.id);m.unlock_clear(l.id)
	m.start_mission(false,"L07");m.farm(0);m.place("longneck",2);m.place("bell",3);m.start_wave()
	for i in range(210):m.tick()
	m.state.settings.main_speed_index=0;m.state.profile.supply=2;m.state.camp.crop=true;m.state.camp.crop_id="leafy";m.state.camp.remaining=83.5;m.state.camp.watered=true;m.state.camp.guardian="mushroom"
	m.set_decor("A","camp_decor_01");m.set_decor("B","camp_decor_02");m.set_decor("C","camp_decor_03")
	var args=OS.get_cmdline_user_args();var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(m.state,"\t",true,true));f.close();print("Real frozen S3 active fixture written");quit()
