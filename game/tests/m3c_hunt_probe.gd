extends RefCounted
## Real Pxx launcher + GUI purchase/command/projectile. Threshold and duplicate-event
## fixture is marked separately; it is not a claim of ordinary-economy clearance.
const G=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")

static func observe(t,h,k:String,step:String):
	var row:Dictionary=h.m3c_snapshot(k)
	row["step"]=step;row["kind"]=k;row["pending"]=t.app.model.pending();row["paid"]=t.app.model.paid
	t.observations.append(row)

static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle
	var overlay=t.app.get_node("ReworkPresentation").hunt
	if not is_instance_valid(overlay) or not overlay.has_method("m3c_snapshot"):
		t.verify(false,"enabled lineup uses new treasure renderer");return
	var h=overlay
	var layout:Dictionary=m.m1_layout()
	t.verify(h.art.missing.is_empty(),"current biome and every UI/VFX texture & sheet frame resident: "+str(h.art.missing))
	for k in m.points:
		var s:Dictionary=h.m3c_snapshot(k)
		t.verify(s.region==v.m3c_region() and s.state=="intact" and s.picked and m.m1_cell_state(layout.boxes[k])=="treasure","theme, full HP, real occupied foot "+k)
		observe(t,h,k,"initial")
	await t.shot("c-hunt-01-intact")
	var k:String="box";var tile:int=layout.boxes[k]
	await G.tap(t,tile)
	t.verify(h.preview_key==k and m.order=="","prepare click previews without assigning or damaging")
	await t.shot("c-hunt-02-focus")
	# Select a free foot near the cache, but far from the first entrant.
	var best:=-1;var score:=-INF
	var incoming:=Vector2(0,88) # tie-break only; never changes path, timing or battle targets
	for c in Shop.free_ids(m):
		var d:float=m.treasure_distance(k,G.p(c))
		if d>100:continue
		var rank:float=.12*G.p(c).distance_to(incoming)-d
		if rank>score:score=rank;best=c
	if best<0:
		t.verify(false,"reachable ordinary foot near cache");return
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var actor:String="longneck"
	if await Shop.buy(t,actor,best)<0:return
	var guard:Dictionary=b.guardians.back()
	t.verify(m.covers(guard,k),"naturally purchased archer reaches selected treasure")
	await t.click_control(v.start)
	await G.tap(t,tile)
	t.verify(b.phase=="battle" and m.order==k,"actual board click assigns focus during battle")
	var start:=Time.get_ticks_msec();var alive_target:int=m.treasure_life(k)
	while Time.get_ticks_msec()-start<6000 and b.phase=="battle" and int(h.display_durability(k))==alive_target:
		await t.process_frame
	var hit:bool=int(h.display_durability(k))<alive_target
	t.verify(hit,"real attack, projectile arrival and durability decrement")
	observe(t,h,k,"real-aim-and-projectile")
	await t.shot("c-hunt-03-real-contact")
	# Controlled boundary case: actual model chip receipts at prescribed HP;
	# no claim that these threshold hits were fired by the player's archer.
	for state in ["damaged_light","damaged_heavy"]:
		for kind in m.points:
			var target:int=floori(m.treasure_life(kind)*(.65 if state=="damaged_light" else .30))
			var n:int=maxi(0,int(m.left[kind])-target)
			for _i in n:m.chip(kind,guard,"splash",m.points[kind])
		await t.frames(2)
		for kind in m.points:
			t.verify(h.kind_state(kind)==state,"fixture: actual HP selects "+state+" "+kind)
			observe(t,h,kind,"model-boundary-"+state)
		await t.shot("c-hunt-04-"+state)
	var paid:int=m.paid;var pending:int=m.pending()
	for kind in m.points:
		var n:int=m.left[kind]
		for _i in n:m.chip(kind,guard,"splash",m.points[kind])
	await t.frames(2)
	var expected:=0
	for kind in m.points:
		if not m.claimed.has(m.mission+"/"+kind):expected+=int(m.treasure_coin(kind))
		t.verify(h.kind_state(kind)=="breaking" and not h.m3c_snapshot(kind).picked and m.m1_cell_state(layout.boxes[kind])=="free","break and immediate real foot release "+kind)
		observe(t,h,kind,"model-boundary-break")
	await t.shot("c-hunt-05-break-a")
	await t.click_control(v.start)
	var frozen:float=h.elapsed
	await t.frames(4)
	t.verify(t.app.paused and is_equal_approx(frozen,h.elapsed),"real pause freezes treasure presentation time")
	await t.click_control(v.start)
	t.verify(not t.app.paused,"real resume resumes the same burst without a second release")
	for kind in m.points:
		h.settled_contact(kind,0);h.settled_contact(kind,1)
		t.verify(h.m3c_snapshot(kind).breaks==1,"duplicate/stale visual receipt never starts second burst "+kind)
	t.verify(m.pending()==pending+expected and m.paid==paid,"breaks mark unique simulation rewards pending; visual repeats pay zero")
	await t.create_timer(.22).timeout
	await t.shot("c-hunt-06-break-b")
	await t.create_timer(.35).timeout
	await t.shot("c-hunt-07-break-c")
	await t.create_timer(.65).timeout
	for kind in m.points:
		t.verify(h.kind_state(kind)=="released" and m.m1_cell_state(layout.boxes[kind])=="free","effect expires without leaving a collider "+kind)
	await t.shot("c-hunt-08-release")
	t.opening["m3c_hunt"]={"theme":h.region,"actor":actor,"actual_contact":hit,"boundary_source":"isolated real model.chip splash receipts, not natural fight","paid_before":paid,"paid_after":m.paid,"pending_after":m.pending()}

	# Seed only the isolated session ledger as a returning player. This checks the
	# presentation of an existing receipt, not the legality of a new victory.
	for kind in m.points:m.session_ledger[m.mission+"/"+kind]=true
	if not m.restart_campaign():
		t.verify(false,"isolated restart accepts seeded returning-player case");return
	v.rebuild();await t.frames(10)
	h=t.app.get_node("ReworkPresentation").hunt
	for kind in m.points:
		var info:Dictionary=h.m3c_snapshot(kind)
		t.verify(info.claimed and info.state=="intact" and info.picked and int(m.left[kind])==int(m.treasure_life(kind)),"replay: claimed badge and restored physical object "+kind)
		observe(t,h,kind,"already-received-ledger-fixture")
	await G.over(t,tile);await t.shot("c-hunt-09-claimed")
	m.state.settings.reduced_motion=true
	var ledger:Dictionary=m.claimed.duplicate()
	for kind in m.points:
		var n:int=m.left[kind]
		for _i in n:m.chip(kind,guard,"splash",m.points[kind])
	await t.frames(2)
	t.verify(m.pending()==0 and m.paid==0 and ledger==m.claimed,"reduced motion / previously redeemed: no fresh credit or permanent money")
	await t.shot("c-hunt-10-claimed-break-quiet")
	if DisplayServer.get_name()=="headless":
		load("res://tests/m3c_hunt_natural.gd").run(t)
