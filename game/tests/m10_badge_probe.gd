extends RefCounted
## Native identity / placement fixture. Deliberately rich and selects one direction
## per type (all eight in a group) to show every M10 badge; never a natural victory.
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
const Icon=preload("res://tests/m10_route_badge.gd")
const TEAM=["bigmouth","healer","fog","bell","deepseek","claude","longneck","mushroom"]

static func adjacent(a:int,b:int)->bool:
	return maxi(absi(a%15-b%15),absi(floori(float(a)/15.)-floori(float(b)/15.)))<=1

static func formation(m,n:int)->Array:
	var free:Array=Shop.free_ids(m)
	if free.size()<n:return []
	# Preserve one truly isolated foot as a normal-layout control. Fill the
	# surrounding legal meadow densely, not with artificial overlap of pads.
	var solo:=-1
	var rest:Array=[]
	for q:int in free:
		var domain:Array=free.filter(func(k):return k!=q and not adjacent(int(k),q))
		if domain.size()>=n-1:
			if solo<0 or domain.size()>rest.size():solo=q;rest=domain
	if solo<0:solo=int(free[0]);rest=free.slice(1)
	var cells:Array=[solo]
	rest.sort_custom(func(a,b):return Grid.p(int(a)).distance_squared_to(Vector2(472,282))<Grid.p(int(b)).distance_squared_to(Vector2(472,282)))
	var group:Array=[rest.pop_front()]
	while group.size()<n-1 and not rest.is_empty():
		var best:float=INF
		var pick:=-1
		for k in rest.size():
			var c:int=int(rest[k])
			var near:float=INF
			var neighbors:=0
			for other:int in group:
				near=minf(near,Grid.p(c).distance_squared_to(Grid.p(other)))
				if adjacent(c,other):neighbors+=1
			var cost:float=near-1000.*neighbors
			if cost<best:best=cost;pick=k
		group.append(rest.pop_at(pick))
	cells.append_array(group)
	return cells

static func verify_badges(t,marks,m,v,units:Array,stage:String)->Dictionary:
	var hud=v.m2_get_hud()
	var drawn:=0
	var face_cross:=0
	var own_bar_cross:=0
	var compact:=0
	var ordinary:=0
	for uid:int in units:
		var g:Dictionary=m.unit(uid)
		if g.is_empty() or g.hp<=0:continue
		var rid:String=m.route_for(uid)
		var tier:int=m.tier(uid)
		var box:Rect2=marks.m10_badge_rects.get(uid,Rect2())
		t.verify(box.has_area() and Rect2(Vector2.ZERO,v.board.size).encloses(box) and marks.m10_badge_routes.get(uid,"")==rid and int(marks.badge_tiers.get(uid,-1))==tier,
			stage+" true route and rank "+str(uid)+" "+rid)
		if not box.has_area():continue
		drawn+=1
		var foot:Vector2=m.pad_position(g.pad)
		var hpbox:=Rect2(foot+Vector2(-15,13),Vector2(30,5))
		if hud.clustered.has(uid):
			compact+=1
			var plate:Rect2=hud.plates.get(uid,Rect2())
			hpbox=Rect2(plate.position+Vector2(6,0),Vector2(40,6))
		else:ordinary+=1
		var body_box:=box.grow(-1.5) # actual atlas destination, excludes the reserved collision margin
		if hpbox.intersection(body_box).get_area()>2.:own_bar_cross+=1
		for other:Dictionary in m.state.battle.guardians:
			if other.hp<=0:continue
			var data:Dictionary=v.m2_actor_geometry(other.id)
			var face:Rect2=data.get("face",Rect2())
			if face.has_area() and body_box.intersection(face).get_area()>5.:face_cross+=1
		if m.state.battle.phase=="prep" and m.eligible(g) and m.state.battle.food>=m.PRICE:
			t.verify(int(marks.available_stages.get(uid,-1))==tier+1,stage+" affordable real chevron "+str(uid))
		if m.state.battle.phase=="battle":
			t.verify(not marks.available_stages.has(uid),stage+" no purchase arrow during combat")
	t.verify(drawn>0 and own_bar_cross==0,stage+" genuine badge rectangles avoid their own health bars")
	t.verify(compact>0 and ordinary>0,stage+" dense and native solitary paths both exercised")
	return {"stage":stage,"drawn":drawn,"compact":compact,"ordinary":ordinary,"overlap_face_pairs":face_cross,"own_health_overlaps":own_bar_cross}

static func screenshot_parts(t,marks,m,units:Array,label:String)->void:
	await RenderingServer.frame_post_draw
	var image:Image=t.root.get_texture().get_image()
	for uid:int in units.slice(0,8):
		var g:Dictionary=m.unit(uid)
		if g.is_empty():continue
		var box:Rect2=marks.m10_badge_rects.get(uid,Rect2())
		var foot:Vector2=m.pad_position(g.pad)
		var center:Vector2=(foot+box.get_center())*.5-Vector2(0,8) if box.has_area() else foot-Vector2(0,8)
		var region:=Camera.native_rect(t,center,Vector2i(192,164))
		var file:String=t.report_path.get_base_dir().path_join("badge-%s-%s.png"%[m.route_for(uid),label])
		t.verify(image.get_region(region).save_png(file)==OK,"native route crop "+label+" "+m.route_for(uid))

static func fixture(t,group:int,n:int)->Dictionary:
	var app=t.app;var m=app.model;var v=app.main_view
	var level:String=m.m3_level_id()
	if group>0 and not m.start_mission(false,level):
		t.verify(false,"new isolated same-level fixture");return {}
	var b:Dictionary=m.state.battle
	var cells:=formation(m,n)
	t.verify(cells.size()==n,"real free placement cells %d"%n)
	if cells.size()!=n:return {}
	# Initial grain and all eight chosen directions are intentional visual fixture
	# inputs. Deploy and train through the original paid instance transactions.
	b.food=600
	for k in TEAM.size():
		m.chosen_routes[TEAM[k]]=Icon.ROUTES[k*2+group]
	var units:Array=[]
	for ix in n:
		var actor:String=TEAM[ix%8]
		var pad:int=m.m1_layout().cell_to_pad[cells[ix]]
		var before:int=b.food
		if not m.place(actor,pad):
			t.verify(false,"legal paid "+actor+" "+str(cells[ix]));return {}
		t.verify(before-int(b.food)==int(m.definition(actor).cost),"actual recruit fee "+actor)
		var g:Dictionary=b.guardians.back()
		units.append(int(g.id))
		var tier:int=ix%3
		for stage in tier:
			var quote:Array=m.quote(g.id)
			var cash:int=b.food
			t.verify(not quote.is_empty() and m.train(quote) and int(b.food)==cash-4 and not m.train(quote),"one receipt and one debit "+str(g.id)+"/"+str(stage+1))
	v.rebuild();app.get_node("ReworkPresentation").sync();v.refresh();v.sync_actors()
	await t.frames(7)
	var marks=app.get_node("ReworkPresentation").marks
	if not is_instance_valid(marks):t.verify(false,"real HUD marks");return {}
	var prefix:="M10-badges-%d"%n
	var records:Array=[]
	records.append(verify_badges(t,marks,m,v,units,prefix+"-prep"))
	await t.shot(prefix+"-prep")
	await screenshot_parts(t,marks,m,units,"prep")
	# Left foot still selects actual radius; right foot still opens actual card.
	await Grid.tap(t,cells[1]);await t.frames(3)
	t.verify(v.m3_inspect_id==units[1] and is_equal_approx(v.m3_inspect_radius,float(m.guardian_stats(m.unit(units[1])).radius)),"native foot range unchanged")
	await Grid.tap(t,cells[1],MOUSE_BUTTON_RIGHT);await t.frames(3)
	t.verify(is_instance_valid(v.guard_tip) and int(v.guard_tip.get_meta("m2_guard_id",-1))==units[1],"native right foot card unchanged")
	v.close_guard_tip()
	app.paused=false;app.set_process(true)
	await t.click_control(v.start)
	t.verify(b.phase=="battle","actual start-button wave "+prefix)
	if b.phase!="battle":return {}
	# Advance the actual wave a short bounded time; no injected enemies or fake
	# attack labels. Stage reads from the real same instances in a live battle.
	app.set_process(false)
	var had_enemy:=false
	for j in 120:
		if b.phase!="battle":break
		app.combat_step()
		if not b.enemies.is_empty():had_enemy=true
		if had_enemy and j>=30 and not b.enemies.is_empty():break
	v.sync_actors();await t.frames(7)
	t.verify(had_enemy and b.phase=="battle","native genuine wave with live enemy")
	records.append(verify_badges(t,marks,m,v,units,prefix+"-combat"))
	await t.shot(prefix+"-combat")
	await screenshot_parts(t,marks,m,units,"battle")
	return {"size":n,"group":group,"receipts":m.training_receipts.size(),"records":records,"native_scope":"controlled directions and grain; genuine paid instances and first-wave ticks"}

static func run(t)->void:
	var m=t.app.model
	if DisplayServer.get_name()=="headless" or not Icon.enabled(m) or not m.can_recruit("bell"):
		t.verify(false,"M10 badge probe needs native G143 or later unlocked full roster");return
	t.verify(Icon.sheet()!=null and Icon.sheet().get_width()==512 and Icon.sheet().get_height()==128,"original self-contained M10 route atlas loaded")
	var rows:Array=[]
	rows.append(await fixture(t,0,18))
	rows.append(await fixture(t,1,24))
	t.verify(rows.all(func(row):return not row.is_empty()),"both real formation display fixtures completed")
	t.observations.append({"m10_route_badges":rows,"scope":"16 route icons, preparation and battle crops, 18 and 24 legal dense+isolated guards; not normal-grain or performance evidence"})
