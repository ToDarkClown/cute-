extends SceneTree
## Developer-only native geometry test. First launch uses the actual default; designated
## late levels use its test-only subclass and fresh, separate four-directory profiles.
var records:Array=[]
var errs:Array=[]
var inputs:Array=[]
var host
var app
var v
var output:String
var before:=false
var crowd:=false
var crowd_receipt:Dictionary={}
var gid:String
func frames(n:int)->void:
	for i in n:await process_frame
func _initialize()->void:
	output=OS.get_environment("GG_M15_LAYOUT_EVIDENCE")
	gid=OS.get_environment("GG_M15_LAYOUT_LEVEL")
	before="--m15-sidebar-before" in OS.get_cmdline_user_args()
	crowd="--m16r-crowd" in OS.get_cmdline_user_args()
	if crowd and (before or gid!="G143" or DisplayServer.get_name()=="headless"):quit(2);return
	var names:Array=[]
	var dirs:Dictionary={}
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if p.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(p):quit(2);return
		names.append(p.to_lower());dirs[p.get_base_dir().to_lower()]=true
	if dirs.size()!=1 or not dirs.has(output.replace("\\","/").simplify_path().to_lower()) or not output.get_file().begins_with("m15-sidebar-"):quit(2);return
	if "--test-user" not in OS.get_cmdline_user_args() or gid not in ["G001","G003","G143","G291"] or not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output):quit(2);return
	call_deferred("run")
func r4(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func sz(w:Vector2)->Array:return [w.x,w.y]
func input_point(pos:Vector2,button:=MOUSE_BUTTON_LEFT)->void:
	var move:=InputEventMouseMotion.new();move.position=pos;move.global_position=pos;root.push_input(move,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=pos;e.global_position=pos;e.button_index=button;e.pressed=down
		root.push_input(e,true);await frames(1)
	await frames(4)
func hit(c:Control)->void:await input_point(c.get_global_transform_with_canvas()*(c.size/2.))
func capture(label_:String,picture:bool,request_size:Vector2i=Vector2i.ZERO)->void:
	await frames(8)
	var bar:Control=v.find_child("BattleSidebar",true,false)
	var nodes:Dictionary={}
	var checks:Array=[]
	var allowed:=Rect2(990,90,266,540)
	var transform_v:Transform2D=v.get_global_transform_with_canvas().affine_inverse()
	var physical:=Rect2(Vector2.ZERO,Vector2(root.size))
	var primary:Array=[bar,v.board,v.hud,v.roster_tag,v.find_child("GuardRosterPanel",true,false),v.find_child("GuardRosterHeader",true,false),v.forecast,v.find_child("BattleInfo",true,false),v.find_child("MainFarm",true,false),v.find_child("BattleFacilities",true,false)]
	var title:Control=v.find_child("GuardRosterTitle",true,false)
	if title!=null:primary.append(title)
	for c:Control in primary+v.guard_buttons+v.plot_buttons:
		var local_box:=Rect2(Vector2.ZERO,c.size)
		var xf:Transform2D=c.get_global_transform_with_canvas()
		var rr:Rect2=transform_v*xf*local_box
		var px:Rect2=root.get_stretch_transform()*xf*local_box
		var inf:Dictionary={"rect":r4(rr),"client_px":r4(px),"min":sz(c.get_combined_minimum_size())}
		if c is Label or c is Button:inf["text"]=c.text
		var name_:String="board" if c==v.board else ("recruit_"+str(c.actor_id) if c in v.guard_buttons else str(c.name))
		nodes[name_]=inf
		if not c.is_visible_in_tree():checks.append(name_+" hidden")
		if c!=v.board and not allowed.grow(.1).encloses(rr):checks.append(name_+" outside sidebar")
		if not physical.grow(1).encloses(px):checks.append(name_+" outside window")
		if (c is Label or c is Button) and not c.text.is_empty() and c.get_combined_minimum_size().x>c.size.x+.5:checks.append(name_+" minimum width")
	if not v.board.get_rect().is_equal_approx(Rect2(12,90,960,540)):checks.append("board moved")
	if not bar.get_rect().is_equal_approx(allowed):checks.append("sidebar changed")
	if not before:
		var count:int=app.model.state.battle.guardians.size()
		var fallen:int=app.model.state.battle.guardians.filter(func(g):return g.hp<=0).size()
		if v.hud.text!="在场%d · 空地%d"%[count,app.model.m3_free_cells()]:checks.append("wrong live capacity")
		if (fallen>0 and v.roster_tag.text!="倒地%d"%fallen) or (fallen==0 and ("倒地" in v.hud.text or "倒地" in v.roster_tag.text)):checks.append("wrong casualty status")
		if title==null or title.get_global_rect().intersects(v.hud.get_global_rect()) or v.hud.get_global_rect().intersects(v.roster_tag.get_global_rect()):checks.append("header overlap")
		if not checks.is_empty():errs.append([label_,checks])
	if picture and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		if shot==null or shot.save_png(output.path_join(label_+".png"))!=OK:errs.append("screenshot "+label_)
	records.append({"case":label_,"raw_request_px":sz(request_size),"window":sz(root.size),"window_mode":root.mode,"viewport":r4(root.get_visible_rect()),"dpi":DisplayServer.screen_get_dpi(),"nodes":nodes,"violations":checks,"phase":app.model.state.battle.phase,"army":app.model.state.battle.guardians.size(),"large_text":app.model.state.settings.large_text})
func finish()->void:
	var f:=FileAccess.open(output.path_join("layout.json"),FileAccess.WRITE)
	if f:
		var doc:Dictionary={"schema":"m15.control-geometry/2","before":before,"gid":gid,"records":records,"errors":errs,"input_checks":inputs}
		if crowd:doc.m16r_crowd=crowd_receipt
		f.store_string(JSON.stringify(doc,"  "))
	if is_instance_valid(host):host.queue_free()
	await frames(3)
	quit(0 if errs.is_empty() else 1)
func font_size_(big:bool)->void:
	if app.model.state.settings.large_text!=big:
		app.model.state.settings.large_text=big;app.refresh_text_size();await frames(7);v=app.main_view
func sizes()->void:
	for item:Vector2i in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(1011,730),Vector2i(960,540)]:
		root.size=item;await frames(12)
		await capture("size-%d-%d"%[item.x,item.y],item in [Vector2i(1366,768),Vector2i(2560,1440),Vector2i(1011,730)],item)
	for mode in [Window.MODE_MAXIMIZED,Window.MODE_FULLSCREEN,Window.MODE_WINDOWED]:
		root.mode=mode;await frames(12)
		await capture("window-mode-"+str(mode),true)
	root.size=Vector2i(1280,720);await frames(7)
func input_test(m,b:Dictionary)->void:
	var g:Dictionary=b.guardians[0]
	var center:Vector2=m.pad_position(g.pad)
	var pos:Vector2=v.board.get_global_transform_with_canvas()*center
	await input_point(pos)
	var expected:float=float(m.guardian_stats(g).radius)
	var range_ok:bool=(v.m3_inspect_id==int(g.id) and v.m3_inspect_center.is_equal_approx(center) and is_equal_approx(expected,v.m3_inspect_radius))
	inputs.append({"test":"left foot actual circle","foot":sz(center),"actual_id":v.m3_inspect_id,"expected_id":g.id,"actual":v.m3_inspect_radius,"expected":expected,"ok":range_ok})
	if not range_ok:errs.append("left foot actual range")
	await input_point(pos,MOUSE_BUTTON_RIGHT)
	var tip:bool=is_instance_valid(v.guard_tip) and v.guard_tip.is_visible_in_tree()
	inputs.append({"test":"right foot opens properties","ok":tip})
	if not tip:errs.append("right foot properties")
	v.close_guard_tip();await frames(2)
func recruitment(tall:bool)->void:
	var m=app.model;var b:Dictionary=m.state.battle
	var ids:Array=[]
	for c in 120:
		if m.m1_cell_state(c)=="free":ids.append(c)
	var max_n:=24 if tall else 3
	if ids.size()<max_n:errs.append("insufficient legal grid for planned test");return
	var types:Array=["bigmouth","longneck","healer","mushroom","deepseek","claude","fog","bell"].filter(func(k):return m.can_recruit(k))
	if types.is_empty():errs.append("no legal recruits");return
	if tall:b.food=250 # artificial crowd ONLY; separate from economy/natural progress
	for i in max_n:
		var actor:String=types[i%types.size()] if tall else "bigmouth"
		if not tall and b.food<int(m.definition(actor).cost):break
		var pad:int=m.m1_layout().cell_to_pad[ids[i]]
		var cost:int=m.definition(actor).cost
		var start:int=b.food
		if not m.place(actor,pad) or b.food!=start-cost:errs.append("legal placement "+str(i));return
		if i+1 in [1,3,10,18,24]:
			v.sync_actors();v.refresh()
			await capture("prep-"+str(i+1),i+1 in [18,24])
	if not b.guardians.is_empty():await input_test(m,b)
	if tall and b.guardians.size()==24:
		await font_size_(true)
		# Test the rare warning using a disposable local combat snapshot. Not a loss or a pressure benchmark.
		var snapshots:Array=[]
		for i in 12:
			snapshots.append(b.guardians[i].hp);b.guardians[i].hp=0
		v.sync_actors();v.refresh();await capture("large-24-including-12-fallen",true)
		for i in snapshots.size():b.guardians[i].hp=snapshots[i]
		v.rebuild();v.sync_actors();v.refresh();await frames(5)
		await hit(v.start)
		var until:=Time.get_ticks_msec()+7500
		while b.phase=="battle" and b.enemies.is_empty() and Time.get_ticks_msec()<until:await frames(3)
		if b.phase!="battle" or b.enemies.is_empty():errs.append("crowd wave did not start")
		await capture("live-enemies-and-24-large",true)
# Deliberate dense drawing/input study, not a natural C run. Choose one
# debug direction on the isolated board; ALL placements and paid upgrades
# thereafter use the actual transaction, and the wave uses the real input.
func record_corgi_attachment(id:int)->void:
	var actor=v.nodes.get(id)
	if not is_instance_valid(actor) or actor.sprite.animation!="m16_strike":return
	var rig=actor.sprite.get_meta("cosmetic_rig",null)
	var key:="%d:%d"%[id,actor.sprite.frame]
	var seen:Dictionary=crowd_receipt.get_or_add("strike_ear_frames",{})
	var shown:bool=is_instance_valid(rig) and rig.head.texture!=null and rig.head.is_visible_in_tree()
	var row:Dictionary={"id":id,"frame":actor.sprite.frame,"flip":actor.sprite.flip_h,"visible":shown}
	if is_instance_valid(rig):row.point=sz(rig.head.position)
	if seen.has(key) and not seen[key].visible:return
	seen[key]=row

func corgi_crowd()->void:
	var m=app.model;var b:Dictionary=m.state.battle
	var free:Array=[]
	var advanced:Dictionary={}
	var early:Dictionary={}
	m.map_data()
	var radius:float=float(m.stats("bigmouth").radius)
	for i in 120:
		if m.m1_cell_state(i)!="free":continue
		var pad:int=m.m1_layout().cell_to_pad[i]
		free.append(i)
		var pt:Vector2=m.pad_position(pad)
		var best:float=1e9
		var first_contact:float=1e9
		for lane:PackedVector2Array in m.logical_lanes:
			var arc:=0.
			for k in range(1,lane.size()):
				var pos:=Geometry2D.get_closest_point_to_segment(pt,lane[k-1],lane[k])
				var off:=pos.distance_to(pt)
				best=minf(best,off)
				if off<radius-2.:
					first_contact=minf(first_contact,arc+lane[k-1].distance_to(pos))
				arc+=lane[k-1].distance_to(lane[k])
		advanced[i]=best
		early[i]=first_contact
	var pair:Array=[]
	var rank:float=INF
	for i:int in free:
		for j:int in [i+1,i+15]:
			if not j in free or (j==i+1 and floori(j/15.)!=floori(i/15.)):continue
			# First melee contact must occur before the full field of ranged
			# guards can wipe out the wave. Prefer adjacent entry-approach sites.
			if early[i]>=1e8 or early[j]>=1e8:continue
			var score:float=early[i]+early[j]+advanced[i]+advanced[j]
			if score<rank:rank=score;pair=[i,j]
	if pair.size()!=2 or free.size()<18:errs.append("no suitable adjacent pads");return
	var sku:="m16_folded_leaf_cuff";var before_wallet:int=m.state.profile.coins
	var purchase:String=m.buy_and_equip_cosmetic(sku,"bigmouth",{"head":sku})
	var equipped:bool=purchase=="" and m.state.profile.coins==before_wallet-4200
	crowd_receipt={"scope":"controlled dense native battle; injected grain only + explicitly selected eligible direction; not normal grain, natural draft or a performance benchmark","natural_food":b.food,"injected_food_target":250,"corgi_cuff_real_wallet_debit":before_wallet-m.state.profile.coins,"equip_problem":purchase,"paid_stages":[],"bodies":[],"combat_events":[]}
	if not equipped:errs.append("could not buy actual cuff before crowd");return
	b.food=250
	var order:Array=pair.duplicate()
	var other:Array=free.filter(func(x):return not x in pair)
	# Keep the secondary screen defenders out of the pair's initial
	# interception area. All eighteen still use legal map pads.
	other.sort_custom(func(a,z):return early[a]>early[z] if early[a]!=early[z] else a<z)
	order.append_array(other)
	var team:Array=["bigmouth","bigmouth","healer","mushroom","fog","bigmouth","longneck","deepseek","claude","healer","mushroom","fog","bigmouth","bell","longneck","deepseek","healer","bigmouth"]
	for i in team.size():
		var pid:int=m.m1_layout().cell_to_pad[order[i]]
		var food:int=b.food
		if not m.place(team[i],pid) or food-b.food!=int(m.definition(team[i]).cost):errs.append("controlled legal recruit "+team[i]);return
	if not m.available_routes().has("bigmouth_bump"):errs.append("planned direction must be eligible");return
	m.chosen_routes["bigmouth"]="bigmouth_bump" # controlled visual preparation ONLY
	var ids:Array=[b.guardians[0].id,b.guardians[1].id]
	for i in ids.size():
		var unit:int=ids[i]
		for k in i+1:
			var food:int=b.food
			var q:Array=m.quote(unit)
			if q.is_empty() or not m.train(q) or food-b.food!=4:errs.append("real independent 4 grain purchase");return
			crowd_receipt.paid_stages.append([unit,m.tier(unit),food,b.food])
	v.rebuild();v.sync_actors();v.refresh();await frames(6)
	for g:Dictionary in b.guardians:
		var actor=v.nodes.get(g.id)
		if not is_instance_valid(actor):errs.append("missing actual guard node "+str(g.id));continue
		if g.actor!="bigmouth":continue
		var stage:int=m.tier(g.id)
		var form=actor.get_node_or_null("M8EvolutionBody")
		var rig=actor.sprite.get_meta("cosmetic_rig",null)
		var has_cuff:bool=is_instance_valid(rig) and rig.head.texture!=null and rig.head.texture==app.cosmetic_visuals.equipment_texture(sku)
		var shown:bool=has_cuff and rig.head.is_visible_in_tree()
		# Dense M2 deliberately suppresses the actor-native HP bar and
		# replaces it with the non-overlapping foot plate (same real HP).
		var compact:bool=is_instance_valid(v.m2_hud) and v.m2_hud.display.has(g.id) and v.m2_hud.plates.has(g.id)
		var plate_valid:bool=compact and Rect2(Vector2.ZERO,v.board.size).encloses(v.m2_hud.plates[g.id]) and int(v.m2_hud.display[g.id][3])==stage and is_equal_approx(float(v.m2_hud.display[g.id][0]),float(actor.hp))
		var row:Dictionary={"id":g.id,"pad":g.pad,"stage":stage,"foot":sz(actor.position),"visual_scale":actor.sprite_factor,"hp_bar_drawn":actor.show_bar or plate_valid,"native_bar":actor.show_bar,"real_compact_m2_plate":plate_valid,"actual_form":form.form_key if is_instance_valid(form) else "","body_shown":actor.sprite.is_visible_in_tree(),"owned_cuff_on_rig":has_cuff,"cuff_visible":shown}
		crowd_receipt.bodies.append(row)
		if not row.body_shown or not row.hp_bar_drawn:errs.append("missing body or blood bar "+str(g.id))
		if stage>0 and (row.actual_form!="bigmouth_bump:"+str(stage) or not actor.sprite.sprite_frames.has_animation("m16_strike")):errs.append("wrong paid form "+str(g.id))
		if stage==0 and not shown:errs.append("base corgi outfit must visibly attach "+str(g.id))
	crowd_receipt.pair_cells=pair
	await capture("m16r-18-adjacent-corgi-prep",true)
	for id:int in ids:
		var g:Dictionary=m.unit(id)
		var center:Vector2=m.pad_position(g.pad)
		var pos:Vector2=v.board.get_global_transform_with_canvas()*center
		await input_point(pos)
		var range_ok:bool=v.m3_inspect_id==id and v.m3_inspect_center.is_equal_approx(center) and is_equal_approx(v.m3_inspect_radius,float(m.guardian_stats(g).radius))
		await input_point(pos,MOUSE_BUTTON_RIGHT)
		var tip_ok:bool=is_instance_valid(v.guard_tip) and v.guard_tip.is_visible_in_tree()
		inputs.append({"test":"adjacent paid corgi actual foot controls","id":id,"range_ok":range_ok,"properties_ok":tip_ok})
		if not range_ok or not tip_ok:errs.append("adjacent unit input not exact "+str(id))
		await capture("m16r-adjacent-right-"+str(id),true)
		v.close_guard_tip();await frames(3)
	# The installed rig receives animation/frame signals first; this
	# downstream observer only records the already-presented accessory.
	for id:int in ids:
		var actor=v.nodes.get(id)
		actor.sprite.frame_changed.connect(record_corgi_attachment.bind(id))
		actor.sprite.animation_changed.connect(record_corgi_attachment.bind(id))
	await hit(v.start)
	var until:=Time.get_ticks_msec()+24000
	var seen:Dictionary={}
	var pictures:=0
	while b.phase=="battle" and Time.get_ticks_msec()<until:
		await frames(2)
		for ev:Dictionary in m.route_events:
			if ev.kind in ["m16_shoulder","m16_charge_wave"] and not seen.has(ev.seq):
				seen[ev.seq]=true
				crowd_receipt.combat_events.append({"tick":ev.tick,"id":ev.id,"stage":ev.tier,"kind":ev.kind,"actual_hp":ev.get("m16_primary_lost",0)})
				if pictures<3:
					pictures+=1
					await capture("m16r-crowd-real-contact-"+str(pictures),true)
		if pictures>=3:
			var tracks:Dictionary=crowd_receipt.get("strike_ear_frames",{})
			if tracks.size()>=12:break
	await capture("m16r-g143-real-wave",true)
	if seen.is_empty():errs.append("no real upgraded corgi attack in dense short encounter")
	var tracks:Dictionary=crowd_receipt.get("strike_ear_frames",{})
	for id:int in ids:
		for i in 6:
			var key:="%d:%d"%[id,i]
			if not tracks.has(key) or not tracks[key].visible:
				errs.append("real strike frame must carry visible cuff "+key)
	if m.state.profile.coins!=before_wallet-4200:errs.append("attack must not charge or refund cosmetics")
	crowd_receipt.ending_phase=b.phase
	crowd_receipt.wave_tick=b.tick

func run()->void:
	root.size=Vector2i(1280,720)
	var entry:String=ProjectSettings.get_setting("application/run/main_scene")
	if before:entry="res://scenes/garden_guard/m14_candidate.tscn"
	elif entry!="res://scenes/garden_guard/campaign.tscn":errs.append("formal default not installed");await finish();return
	elif gid!="G001":entry="res://tests/campaign_level_host.tscn"
	host=load(entry).instantiate();root.add_child(host);current_scene=host
	var start:=Time.get_ticks_msec()
	while not host.blocked and (host.loading or not is_instance_valid(host.app) or not is_instance_valid(host.app.main_view)) and Time.get_ticks_msec()-start<22000:await frames(2)
	if host.blocked or not is_instance_valid(host.app) or not is_instance_valid(host.app.main_view):
		errs.append("player failed to start");await finish();return
	app=host.app;v=app.main_view
	if host.current!=gid:errs.append("wrong actual map");await finish();return
	if crowd:
		await corgi_crowd();await finish();return
	await capture(gid+"-normal",true)
	await font_size_(true);await capture(gid+"-large",true)
	if not before:
		if gid=="G001":await sizes()
		if gid in ["G143","G291"]:
			await font_size_(false);await recruitment(gid=="G143")
	await finish()
