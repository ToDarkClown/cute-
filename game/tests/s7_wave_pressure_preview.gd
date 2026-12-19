extends SceneTree
## Existing modal + data validation, with one fixture shifted to a selected prep boundary.
const App = preload("res://scenes/garden_guard/app.tscn")
const Catalog = preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
const Pressure = preload("res://scripts/garden_guard/s7_wave_pressure.gd")
var checks:=0
var failures:Array[String]=[]
var app:Node
func _initialize()->void:run.call_deferred()
func ck(ok:bool,detail:String)->void:
	checks+=1
	if not ok:failures.append(detail);print(detail)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	var path := OS.get_environment("GARDEN_PRESSURE_VARIANTS")
	var set: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not set is Dictionary or not set.get("levels") is Array:quit(2);return
	var rows: Array=set.levels.filter(func(r):return r.mode=="rotation")
	for item in rows:
		var data: Dictionary=Catalog.norm(item.candidate)
		ck(Catalog.validate(data).is_empty(),"valid catalog "+item.id)
		var count: int=data.recipe.variants[0].paths.size()
		var selected: Array=data.waves.filter(func(w):return w.has("pressure_focus"))
		ck(selected.size()==2,"exactly two different authored pressure waves "+item.id)
		if selected.size()!=2:continue
		for w in selected:
			var text := Pressure.forecast(data,w.wave-1,w.spawns,count)
			ck(not text.is_empty(),item.id+" uses actual queue "+str(w.wave))
			var misleading: Array=w.spawns.duplicate(true)
			for enemy in misleading:enemy.lane=(enemy.lane+1)%count
			ck(Pressure.forecast(data,w.wave-1,misleading,count).is_empty(),item.id+" refuses stale cue "+str(w.wave))
			var broken:Dictionary=data.duplicate(true)
			broken.waves[w.wave-1].pressure_focus.lane=count
			ck(not Catalog.validate(broken).is_empty(),item.id+" invalid lane cannot enter saved catalog")
		ck(Pressure.forecast(data,0,data.waves[0].spawns,count).is_empty(),item.id+" opening wave unchanged")
	app=App.instantiate();root.add_child(app);await process_frame;app.set_process(false)
	var m=app.model
	var preview: Array = rows.filter(func(p):return p.id=="G052")
	ck(not preview.is_empty(),"temporary G052 fixture")
	if not preview.is_empty():
		var d: Dictionary=Catalog.norm(preview[0].candidate)
		m.campaign.overrides["G052"]=d
		ck(m.start_campaign_preview("G051"),"legitimate predecessor profile")
		m.state.profile.cleared.append("G051");m.unlock_clear("G051");m.state.settings.tutorial=false
		app.close_modal();app.mission_prompt("G052");app.close_modal()
		var b: Dictionary=m.state.battle
		ck(b.level=="G052" and b.campaign_snapshot.level.waves[1].has("pressure_focus"),"real campaign entry pins pressure")
		var fixture_index: int=d.waves.find(d.waves.filter(func(w):return w.has("pressure_focus"))[0])
		b.wave=fixture_index
		app.refresh_active_views()
		app.main_view.forecast.pressed.emit()
		var mark:Node=app.modal.find_child("WavePressureForecast",true,false)
		var expected := Pressure.forecast(d,fixture_index,m.wave_queue(),b.route.paths.size())
		ck(mark is Label and mark.text==expected and not expected.is_empty(),"the real player forecast label uses actual queue")
		app.close_modal()
		b.wave=0
		app.refresh_active_views()
		app.main_view.forecast.pressed.emit()
		ck(app.modal.find_child("WavePressureForecast",true,false)==null,"untagged forecast remains unchanged")
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":checks,"failures":failures,"candidates":rows.size()}));out.close()
	app.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
