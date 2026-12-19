extends "res://tests/s7_counterraid_phase2_demo.gd"
## The live ten-level picker, both dispatch buttons, and in-flight/reloaded/wave outcomes.
const LegalGrowth=preload("res://scripts/garden_guard/s7_growth_profiles.gd")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	path=args[0].get_base_dir();visible_run=DisplayServer.get_name()!="headless"
	app=AppScene.instantiate();root.add_child(app);await frames(3)
	app.set_process(false);app.paused=true
	var m=app.model
	for i in range(1,270):
		var id:="G%03d"%i
		if id not in m.state.profile.cleared:
			m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	var cfg:Dictionary=m.state.settings
	for key: String in EnemyLesson.COPY:EnemyLesson.acknowledge(cfg,key)
	for key: String in EnemyLesson.BOSS_COPY:EnemyLesson.acknowledge(cfg,"boss."+key)
	for key: String in MechanicLesson.KEYS:MechanicLesson.acknowledge(cfg,key)
	var official:Dictionary=m.campaign.base_level("G270")
	var old:Dictionary=m.campaign.base_level("G270",4)
	ck(official.content_revision==5 and old.content_revision==4,"distinct new/old official revisions")
	ck(Rule.check_level(official)=="" and Rule.check_level(old)=="","both archived and live nest contracts valid")
	var opt:Callable=m.economy_persist
	m.economy_persist=Callable()
	var plan:=LegalGrowth.install(m,"B",269)
	m.economy_persist=opt
	ck(plan.spent>0 and not plan.future_income,"only B-grade previously-earned upgrades")
	for side in Rule.SIDES:await test_case("G270",side)
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":assertions,"failures":failures,"cases":results,"growth":"B"},"  "));f.close()
	app.queue_free();await frames(2);quit(0 if failures.is_empty() else 1)
