extends RefCounted
## Goes via the player launcher and real viewport, never a composed art reference.
const Art=preload("res://tests/m3c_art.gd")
const G=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
static func sample(t,tag:String)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle
	t.observations.append({"moment":tag,"tick":b.tick,"live":b.enemies.size(),"guards":b.guardians.size(),"food":b.food,"atmosphere":v.m32_atmosphere_probe(),"art":Art.stats(),"native":DisplayServer.get_name()!="headless","nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),"draw_calls":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),"vram_bytes":int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))})
static func run(t)->void:
	var v=t.app.main_view;var m=t.app.model;var b:Dictionary=m.state.battle
	var lay:Dictionary=m.m1_layout()
	t.verify(v.m3c_enabled() and lay.get("scenery")=="B2","real P sample with V2 art, not a composite")
	t.verify(not v.m1_grid_visible() and v.preview_mode=="scene","uncluttered opening")
	await t.frames(3);sample(t,"opening");await t.shot("01-opening")
	var stat:=Art.stats()
	t.verify(stat.loads>0 and stat.errors==0,"real opening loads nonzero eligible assets without error")
	var id:String="01_treasure/%s/treasure_box_%s_intact"%[v.m3c_region(),v.m3c_region()]
	var first=Art.tex(id);var at_first:=Art.stats()
	var reused:=first!=null
	for i in 60:
		if not is_same(first,Art.tex(id)):reused=false
	t.verify(reused,"60 subsequent requests returned exactly the same texture instance")
	t.verify(Art.stats().loads==at_first.loads,"60 visual lookups do not re-decode texture")
	var sheet:String="01_treasure/%s/treasure_box_%s_break_sheet"%[v.m3c_region(),v.m3c_region()]
	var f0:AtlasTexture=Art.frame(sheet,0)
	var f1:AtlasTexture=Art.frame(sheet,1)
	t.verify(f0!=null and f1!=null and f0.atlas==f1.atlas and f0.region!=f1.region,"two atlas slices reference one actual texture")
	t.verify(Art.frame(sheet,-1)==null and Art.frame(sheet,8)==null,"frame indices are strictly bounded")
	var cell:int=Shop.free_ids(m)[0]
	var select_ok:bool=await G.select_guard(t,"bigmouth")
	t.verify(select_ok,"open deployment using real roster")
	await G.over(t,cell);await t.shot("02-deploy")
	await G.tap(t,cell);var g:Dictionary=v.guard_at(G.p(cell))
	t.verify(g.get("actor","")=="bigmouth","only one unit purchased")
	if g.is_empty():return
	await G.tap(t,cell);t.verify(v.m3_inspect_id==g.id and is_equal_approx(v.m3_inspect_radius,m.guardian_stats(g).radius),"left foot shows true instance range")
	await G.tap(t,cell,MOUSE_BUTTON_RIGHT);t.verify(is_instance_valid(v.guard_tip) and v.guard_tip.get_meta("m2_guard_id",-1)==g.id,"right foot opens matching property card")
	v.close_guard_tip();await t.click_control(v.start)
	t.verify(b.phase=="battle","natural wave starts")
	if b.phase!="battle":return
	var until:=Time.get_ticks_msec()+11500
	while b.enemies.is_empty() and b.phase=="battle" and Time.get_ticks_msec()<until:await t.frames(2)
	t.verify(not b.enemies.is_empty(),"real enemy from this sample's wave queue")
	for f in 3:
		await t.create_timer(.18).timeout;await t.shot("03-live-"+str(f))
	sample(t,"combat")
	await t.click_control(v.start);var tick:int=b.tick
	await t.frames(4);t.verify(t.app.paused and b.tick==tick,"pause freezes model")
	var prev:bool=m.state.settings.reduced_motion;m.state.settings.reduced_motion=true
	await t.frames(4);sample(t,"paused_reduced");m.state.settings.reduced_motion=prev
	await t.click_control(v.start)
	t.verify(not t.app.paused,"resume with same instance")
	var old_speed:float=t.app.speed
	await t.click_control(v.speed_button);var at_tick:int=b.tick
	await t.create_timer(.28).timeout
	t.verify(t.app.speed>old_speed and b.tick>at_tick,"real speed control accelerates active M3-C battle without replacing state")
	sample(t,"actual_speed_click")
	t.verify(m.restart_campaign(),"rechallenge")
	v.rebuild();await t.frames(5);sample(t,"restart")
	t.verify(m.state.battle.phase=="prep" and m.state.battle.guardians.is_empty() and m.m3_free_cells()==lay.initial_free,"retry clears occupancy but not scenery")
	var id_before:int=Art.stats().epoch
	var parent=v.get_parent();parent.remove_child(v)
	t.verify(Art.stats().epoch>id_before and Art.stats().textures==0 and Art.stats().frame_regions==0 and Art.stats().sheets==0 and Art.stats().estimated_rgba_bytes==0,"actual view exit releases all session textures and atlas regions")
	parent.add_child(v)
