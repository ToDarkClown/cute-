extends "res://tests/s7_g100_contact_capture.gd"
## Real plate in AppScene; artificial spawn positions and phase thresholds,
## not a full playthrough. Own viewport only, no keyboard/typing workers.
const Plate = preload("res://scripts/garden_guard/s7_boss_plate.gd")
const REGION_LEVELS := ["G050","G100","G150","G200","G250","G300"]
var ledger := []

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	evidence_dir = args[0].get_base_dir()
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://boss_plate_%s" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(14)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null and not app.store.blocked,"no input bridge; isolated startup")
	setup_profile_c()
	app.model.state.profile.cleared = app.model.campaign.ids().slice(0,299)
	for large in [false,true]:
		await set_window_extent(Vector2i(960,540) if large else Vector2i(1280,720))
		await set_accessibility(large,large)
		measure(large)
		for id in REGION_LEVELS:
			await preview_plate(id,large)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null,"workers off")
	var output := FileAccess.open(args[0],FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"screenshots":screenshots,"plates":ledger},"  "))
	output.close()
	app.audio.stop_all()
	print("BOSS PLATE ",assertions," checks; ",failures)
	quit(int(not failures.is_empty()))

func measure(large: bool) -> void:
	var font := Plate.Kit.font(app.ui_theme.default_font,.42)
	var bounds: Vector2 = app.main_view.board.size
	var width := Plate.size_for(large).x
	for point in [Vector2.ZERO, Vector2(bounds.x,0), bounds, Vector2(0,bounds.y),bounds*.5]:
		var rect := MechanismUI.boss_bar_rect(point,bounds,large)
		check(Rect2(Vector2.ZERO,bounds).encloses(rect.grow(4)),"safe edges "+str(point))
	for alert in ["冲锋蓄力 1.6 秒","霜冻蓄力 3.1 秒","术式反击 0.0 秒","即将张壳 2.0 秒","召集援兵 2.2 秒",""]:
		for status in ["被拦截",""]:
			var info := Plate.labels(font,width,status,alert,large)
			check(info.left >= 0,"adjacent badges fit "+status+alert+" "+str(info))
	for status in ["被打断","破阵","冲锋中","被拦截 · 霜冻","收壳防御","张壳 5.4 秒","援兵抵达","援军耗尽"]:
		var info := Plate.labels(font,width,status,"",large)
		check(info.left>=0,"single badge fits "+status)
	for phase in [1,2]:
		check(font.get_string_size("阶段 %d"%phase,HORIZONTAL_ALIGNMENT_LEFT,-1,13 if large else 11).x <= (49 if large else 43),"phase text fits")

func preview_plate(id: String, large: bool) -> void:
	var key := id + ("_large" if large else "_normal")
	var b := await enter_official(id,key)
	var m: RefCounted = app.model
	var appearance := MechanismUI.boss_appearance(m.level())
	check(b.level == id and not appearance.is_empty(),key+" real entry")
	if b.level != id or appearance.is_empty(): return
	var spec := MechanismUI.Mechanics.boss_spec(b.mechanics.boss)
	var font := Plate.Kit.font(app.ui_theme.default_font,.42)
	check(font.get_string_size(spec.name,HORIZONTAL_ALIGNMENT_LEFT,-1,17 if large else 15).x <= (101 if large else 87),key+" name fits")
	b.wave = appearance.wave - 1
	var queue: Array = m.wave_queue()
	var spawn: Dictionary = queue.filter(func(row): return row.get("boss",false))[0]
	b.food = 80
	check(m.place("bigmouth",5 if id=="G100" else b.route.pads.size()-1),key+" actual pad")
	check(m.start_wave(),key+" battle started")
	app.paused = true
	app.clear_notice()
	app.dismiss_resource_floats()
	b.spawn_cursor = queue.size()
	m.combat.spawn(spawn)
	var e: Dictionary = b.enemies.back()
	e.distance = 63.0
	if large: e.hp = maxi(1,floori(e.max_hp*spec.threshold*.01))
	if id == "G100":
		check(Plate.state(b,e).is_empty() and Plate.telegraph(b,e).is_empty(),key+" no idle instruction")
		var future: Dictionary = e.duplicate(true)
		future.boss.break_ready = true
		check(Plate.state(b,future).is_empty(),key+" previous hit never predicts breach")
		await inspect_plate(b,e,key+"_idle",large,true)
		var g: Dictionary = b.guardians[0]
		var radius: float = m.guardian_stats(g).radius
		while e.distance < m.path_length(e.lane)-6 and m.enemy_position(e).distance_to(m.pad_position(g.pad)) > radius-4:
			e.distance += 1
	while b.phase=="battle" and e.boss.warning_until < b.tick and b.tick < 200:
		m.tick()
	check(e.boss.warning_until >= b.tick and "秒" in MechanismUI.boss_status(b,e),key+" genuine timed warning")
	if e.boss.warning_until < b.tick: return
	if id == "G100":
		check(Plate.state(b,e)=="被拦截" and "破阵" not in Plate.telegraph(b,e),key+" held while winding up")
	await inspect_plate(b,e,key+"_warning",large,true)
	if id=="G100":
		e.control_until = b.tick+40
		m.tick()
		check(Plate.state(b,e)=="被打断" and Plate.telegraph(b,e).is_empty(),key+" actual interruption cancels warning")
	else:
		var target: int = e.boss.warning_until
		while b.phase=="battle" and b.tick <= target: m.tick()
		check(Plate.telegraph(b,e).is_empty(),key+" countdown stops on cast")
	await inspect_plate(b,e,key+"_action",large,not large or id=="G100")

func inspect_plate(b: Dictionary, e: Dictionary, key: String, large: bool, photo: bool) -> void:
	var before := hash(b)
	sync_view_now()
	await frames(2)
	var actor: Node2D = app.main_view.nodes[e.id]
	var bounds: Vector2 = app.main_view.board.size
	var box := MechanismUI.boss_bar_rect(actor.head_anchor(),bounds,large)
	var status := Plate.state(b,e)
	var alert := Plate.telegraph(b,e)
	check(Rect2(Vector2.ZERO,bounds).encloses(box.grow(4)),key+" inside board")
	check(app.main_view.find_child("BossHealthHUD",true,false)==null,key+" no input overlay")
	check("大嘴" not in status and "下次" not in status and "将破阵" not in alert,key+" no tutorial text")
	check(hash(b)==before,key+" draw is read-only")
	ledger.append({"key":key,"rect":str(box),"window":str(root.size),"hp":e.hp,"phase":e.boss.phase,"status":status,"warning":alert})
	if photo: await capture_png(key+".png",{"state":status,"alert":alert})
