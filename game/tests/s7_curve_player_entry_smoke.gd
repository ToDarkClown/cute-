extends "res://tests/s75_campaign_promise_test.gd"
## UI witness only. Full-length fights are measured separately by the official campaign model.
const SelectRange=preload("res://tests/s7_range_picker_driver.gd")
const Catalog=preload("res://scripts/garden_guard/s5_campaign_catalog.gd")
func sample(record:Dictionary)->void:
	var id:String=record.id
	var m=app.model
	app.close_modal();app.paused=false
	await frames(3)
	var plaque=app.main_view.find_child("LevelPlaque",true,false)
	check(is_instance_valid(plaque),id+" plaque exists")
	if not is_instance_valid(plaque):return
	await press(plaque);await frames(4)
	if not SelectRange.select_for(app,id):
		check(false,id+" numbered range available");return
	await frames(5)
	var card:Button=get_button("CampaignLevel_"+id)
	check(is_instance_valid(card) and not card.disabled,id+" selectable in real list")
	if not is_instance_valid(card) or card.disabled:return
	await press(card);await frames(4)
	for i in 3:
		if m.state.battle.level==id:break
		var yes:Button=get_button("RestartConfirm")
		if not is_instance_valid(yes):
			for c in app.modal_actions.find_children("*","Button",true,false):
				if c.text in ["进入布阵","确认","继续出征"]:yes=c;break
		if not is_instance_valid(yes):break
		await press(yes);await frames(4)
	check(m.state.battle.level==id,id+" entered expected level via card")
	if m.state.battle.level!=id:return
	app.close_modal();await frames(3)
	var b:Dictionary=m.state.battle
	var expected:Dictionary=Catalog.read_json(str(record.path))
	var digest:String=FileAccess.get_sha256(str(record.path))
	check(digest==str(record.sha) and expected.get("id")==id and Catalog.validate(expected)=="",id+" exact certified formal content")
	check(b.balance_level.content_revision==expected.content_revision and b.balance_level.waves==expected.waves,id+" every wave from the signed level loaded at runtime")
	check(b.phase=="prep" and int(b.wave)==0,id+" real first prep, no wave skip")
	var placed:=-1
	var food0:int=b.food
	for p in range(b.route.pads.size()):
		if m.place("bigmouth",p):placed=p;break
	check(placed>=0 and b.food<food0,id+" actual unsealed slot, ordinary purchase")
	if placed<0:return
	app.main_view.refresh();await frames(4)
	await press(app.main_view.start);await frames(3)
	check(b.phase=="battle",id+" real Start Defense activated")
	if b.phase!="battle":return
	var first:Dictionary={}
	for i in 400:
		m.tick()
		if not b.enemies.is_empty():
			var e:Dictionary=b.enemies[0]
			first={"enemy":e.actor,"lane":e.lane,"tick":b.tick};break
	check(not first.is_empty(),id+" actual first wave starts spawning")
	evidence.append({"level":id,"sha":digest,"revision":b.balance_level.content_revision,"total_waves":b.balance_level.waves.size(),"paid":food0-b.food,"pad":placed,"spawn":first,"ui_path":"LevelPlaque > numbered sheet > CampaignLevel > confirm > Start Defense"})
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<3 or "--test-user" not in args:quit(2);return
	var items=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not items is Array or items.is_empty():quit(2);return
	app=Scene.instantiate()
	app.store.folder="user://curve_picker_witness_"+str(Time.get_ticks_msec())
	app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	root.add_child(app)
	await frames(20)
	app.set_process(false);app.clear_notice()
	check(app.boss_key.runner.is_empty() and app.typing_input.worker==null,"no operating-system key hooks")
	var m=app.model
	for record in items:
		for prev in m.campaign.predecessors(record.id):
			if prev not in m.state.profile.cleared:m.state.profile.cleared.append(prev);m.unlock_clear(prev)
		await sample(record)
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":assertions,"failures":failures,"evidence":evidence}, "  "));out.close()
	app.queue_free();await frames(3)
	print("PLAYER ENTRY CHECKS: ",assertions,"; failures: ",failures.size())
	quit(0 if failures.is_empty() else 1)
