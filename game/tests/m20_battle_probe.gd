extends "res://tests/m15_player_journey.gd"
## Formal player, not campaign_level_host. All grants below are QA stress only.
const Pressure = preload("res://tests/m8_pressure_probe.gd")
const Monitor = preload("res://tests/m14_pressure_probe.gd")
const Store18 = preload("res://scripts/garden_guard/m18_fun_shop.gd")
const Skin18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const Source = preload("res://tests/m20_formal_source.gd")
var probe:Dictionary={}
func _initialize()->void:
	var a:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or a.size()!=3 or a[2]!="--test-user":quit(2);return
	report_path=a[0];task=a[1]
	var root_dir:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path().to_lower()
		if d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m20_battle_probe_") or (not root_dir.is_empty() and root_dir!=d.get_base_dir()):quit(2);return
		root_dir=d.get_base_dir()
	if ProjectSettings.globalize_path("user://").replace("\\","/").to_lower().trim_suffix("/")!=OS.get_environment("APPDATA").replace("\\","/").to_lower().path_join("gardenguard"):quit(2);return
	# Fictional prior-consent fixture, confined to these fresh sandbox directories.
	# No consent button in the host, user's personal profile or system settings is touched.
	var terms:=FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	var f:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	if terms.is_empty() or f==null:quit(2);return
	f.store_string(terms.sha256_text());f.close()
	call_deferred("run")

func write_report(ok:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"m20-formal-battle/1","complete":ok,"case":task,"host":opening,"checks":observations,"failures":failures,"probe":probe},"  "))

func prep_level(gid:String)->bool:
	var m=app.model
	# Fixed C-rank table is a synthetic controlled load, not a natural C run
	# or a claim that a real player bought these ranks at pre-M19 prices.
	var plans:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_growth.json"))
	if not require_(plans is Dictionary and plans.maps.has(gid),"known C fixture "+gid):return false
	var rank:Dictionary=plans.maps[gid].levels.C.ranks
	for previous in m.campaign.predecessors(gid):
		if previous not in m.state.profile.cleared:m.state.profile.cleared.append(previous)
		m.unlock_clear(previous)
	for key in rank:
		m.state.profile.growth_ranks[key]=int(rank[key])
		if m.Growth.items()[key].get("legacy",false) and key not in m.state.profile.tree:m.state.profile.tree.append(key)
	m.state.settings.tutorial=false
	m.state.profile.coins=500000
	app.close_modal()
	if not require_(host.travel(gid),"normal player accepts actual travel "+gid):return false
	var until:=Time.get_ticks_msec()+35000
	while host.loading and not host.blocked and Time.get_ticks_msec()<until:await frames(1)
	if not require_(not host.blocked and not host.loading and host.current==gid,"actual frozen map mounted "+gid+" "+host.last_error):return false
	app=host.app;m=app.model;app.close_modal();await frames(7)
	probe["provenance"]=Source.inspect(host,app)
	if not require_(bool(probe.provenance.ok),"M20 provenance: "+str(probe.provenance.issues)):return false
	probe["source"]={"scene":host.scene_file_path,"host":host.get_script().resource_path,"model":m.get_script().resource_path,"view":app.main_view.get_script().resource_path,"art":app.art.get_script().resource_path,"preview":app.preview,"player":host.uses_player_profile(),"gid":m.m3_level_id(),"candidate":m.held_candidate.candidate_id,"free":m.m1_active(),"m12":m.m12_active(),"view_size":str(root.size),"user":ProjectSettings.globalize_path("user://")}
	return require_(probe.source.scene==FORMAL_SCENE and probe.source.player and not probe.source.preview and probe.source.model=="res://scripts/garden_guard/m19/honor_model.gd" and probe.source.view=="res://scripts/garden_guard/m14/render_view.gd" and probe.source.art.ends_with("/m12_corgi_library.gd") and probe.source.gid==gid and m.m1_active() and m.m12_active(),"official player, current Corgi/F1, frozen level, real free placement, non-preview")

func outfit(target:String,items:Dictionary)->bool:
	var m=app.model
	var before:int=m.state.profile.coins
	for id in items.values():
		if id not in m.state.profile.cosmetics.owned:m.state.profile.cosmetics.owned.append(id)
	var err:String=m.cosmetic_shop.apply_outfit(m.state.profile,target,items)
	if not require_(err.is_empty() and before==m.state.profile.coins,"isolated M18 owned items: real equip "+target+" "+err):return false
	app.main_view.refresh();app.main_view.sync_actors();app.main_view.queue_redraw();await frames(5)
	return true

func wardrobe()->void:
	if not await prep_level("G143"):return
	var m=app.model;var v=app.main_view
	var raw_before:Dictionary=v.active_granary_spec()
	var base:Dictionary=v.active_granary_layout()
	var before:Vector2=base.door
	if not await outfit("scene_home",{Store18.HOME_GLOBAL_SLOT:"m18_home_neon"}):return
	var active:Dictionary=v.active_granary_spec()
	var after:Dictionary=v.active_granary_layout()
	probe["warehouse"]={"prior":raw_before.get("skin_id",""),"equipped":Store18.global_home_skin(m.state.profile),"rendered":active.get("skin_id",""),"default_texture":Skin18.scene_texture("m18_home_neon","default").resource_path,"damaged_texture":Skin18.scene_texture("m18_home_neon","damaged").resource_path,"entry_before":str(before),"entry_after":str(after.get("door",Vector2.INF))}
	var actual_texture:Texture2D=v.scenery_feedback._hits.get("granary",{}).get("texture")
	probe["warehouse"]["actual_draw_texture"]=actual_texture.resource_path if actual_texture!=null else ""
	verify(actual_texture!=null and actual_texture==Skin18.scene_texture("m18_home_neon","default"),"actual draw/hit texture is the equipped undamaged M18 skin")
	await shot("global-warehouse")
	verify(active.get("skin_id","")=="m18_home_neon" and after.get("door",Vector2.INF)==before,"equipped global warehouse visible with original real door coordinates")
	var objects:Array=[]
	# A controlled damage threshold only in this isolated window, no monster/HP or wallet rule changes.
	var old_home_hp:=int(m.state.battle.hp)
	for sku:String in ["m18_home_neon","m18_home_cardboard","m18_home_winpopup","m18_home_word3d"]:
		if not await outfit("scene_home",{Store18.HOME_GLOBAL_SLOT:sku}):return
		for state:String in ["default","damaged"]:
			m.state.battle.hp=old_home_hp if state=="default" else 4;v.queue_redraw();await frames(3)
			var wanted:Texture2D=Skin18.scene_texture(sku,state)
			var hit:Texture2D=v.scenery_feedback._hits.get("granary",{}).get("texture")
			var coverage:Dictionary=v.active_granary_layout()
			var draw:Rect2=coverage.draw_rect
			var body:Rect2=coverage.visible_rect
			var uniform:bool=wanted!=null and is_equal_approx(draw.size.x/wanted.get_width(),draw.size.y/wanted.get_height())
			var file:=Skin18.BASE+"scenes/"+sku+"/"+state+".png"
			var original_slot:bool=body.is_equal_approx(base.visible_rect) and Vector2(coverage.door).is_equal_approx(before)
			objects.append({"skin":sku,"state":state,"correct_draw_texture":hit!=null and hit==wanted,"original_slot_and_road_anchor":original_slot,"uniform_scale":uniform,"source_file":file,"source_sha256":FileAccess.get_sha256(file),"draw":str(draw),"visual_slot":str(body)})
			verify(hit!=null and hit==wanted and original_slot and uniform,"real texture + authored proportions + unchanged slot/road for "+sku+"/"+state)
			if sku=="m18_home_neon" and state=="damaged":await shot("global-warehouse-damaged")
	m.state.battle.hp=old_home_hp
	probe["all_home_styles"]=objects
	if not await outfit("scene_home",{}):return
	verify(v.active_granary_spec().get("skin_id","")==raw_before.get("skin_id",""),"return to authored regional warehouse")
	var eq:={"skin":"m18_skin_corgi_stickdog","wing_fx":"m18_wing_gold"}
	if not await outfit("bigmouth",eq):return
	var pad:=-1
	for i in m.m1_layout().pad_to_cell.size():
		if m.placement_error("bigmouth",i).is_empty():pad=i;break
	if not require_(pad>=0 and m.place("bigmouth",pad),"normal recruit in actual formal G143"):return
	m.chosen_routes["bigmouth"]="bigmouth_bump";m.state.battle.food=30
	var g:Dictionary=m.state.battle.guardians.back()
	var evidence:Array=[]
	var tier_sources:Array=[]
	for tier in 3:
		var food:int=m.state.battle.food
		if tier>0 and not require_(m.train(m.quote(g.id)) and m.state.battle.food==food-4,"real per-unit 4-grain evolution "+str(tier)):return
		v.refresh();v.sync_actors();await frames(18)
		var unit=v.nodes[g.id]
		var s:SpriteFrames=unit.sprite.sprite_frames
		var tex:Texture2D=s.get_frame_texture(&"idle",0)
		if tex is AtlasTexture:tex=tex.atlas
		var src:=Skin18.skin_sheet_path("m18_skin_corgi_stickdog","battle") if tier==0 else Skin18.BASE+"skins/m18_skin_corgi_stickdog/evo_bigmouth_bump_%d.png"%tier
		var actual:SpriteFrames=Skin18.build_actor_frames("bigmouth","m18_skin_corgi_stickdog","battle",app.art,"bigmouth_bump",tier)
		var tex_sha:=HashingContext.new();tex_sha.start(HashingContext.HASH_SHA256);tex_sha.update(tex.get_image().get_data())
		tier_sources.append({"tier":tier,"source":src,"file_sha256":FileAccess.get_sha256(src),"actual_rgba_sha256":tex_sha.finish().hex_encode(),"renderer_uses_actual_frames":s==actual})
		verify(s==actual and not str(tier_sources[-1].file_sha256).is_empty(),"actually bound known rendered atlas and source file "+str(tier))
		evidence.append([tier,s.get_meta("m18_skin",""),s.get_meta("m18_form",""),tex.resource_path,unit.sprite.get_meta("cosmetic_rig").m18_fx.motion.styles.get("wing_fx","")])
		verify(evidence[-1][1]=="m18_skin_corgi_stickdog" and evidence[-1][2]==("" if tier==0 else "bigmouth_bump_"+str(tier)) and evidence[-1][-1]=="gold","rendered tier texture and real gold wing "+str(tier))
		await shot("corgi-tier-%d"%tier)
	var unit=v.nodes[g.id]
	g.hp=maxi(1,floori(m.stats("bigmouth").hp*.25));v.sync_actors()
	var actual_hp:float=unit.sprite.get_meta("cosmetic_rig").m18_fx.hp_ratio
	verify(is_equal_approx(actual_hp,unit.hp),"first wearer HP-driven accessory receives same fraction as its live HP bar")
	probe["hp_cue"]={"effect":actual_hp,"bar":unit.hp}
	probe["tiers"]=evidence;probe["tier_sources"]=tier_sources
	var hl_pad:=-1
	for i in m.m1_layout().pad_to_cell.size():
		if m.placement_error("healer",i).is_empty():hl_pad=i;break
	if not await outfit("healer",{"skin":"m18_skin_healer_neon","wing_fx":"m18_wing_tube"}):return
	if not require_(hl_pad>=0 and m.place("healer",hl_pad),"recruit/equip healer in formal G143"):return
	var hl:Dictionary=m.state.battle.guardians.back()
	v.refresh();v.sync_actors();m.start_wave();app.close_modal();app.paused=false
	var until:=Time.get_ticks_msec()+6000
	while m.state.battle.enemies.is_empty() and Time.get_ticks_msec()<until:await frames(1)
	if not require_(m.state.battle.phase=="battle" and not m.state.battle.enemies.is_empty(),"real wave has spawned first enemy"):return
	# A deliberately directed hit/heal via real settlement, NOT a natural AI attack.
	# No manual event is passed to the rig. The HP loss and canonical combat receipt must exist.
	var old_hp:=int(g.hp);m.events.clear()
	m.combat.hit_throw(m.state.battle.enemies[0].id,"shell_thrower",4,g,{})
	var hits:Array=m.events.duplicate(true);m.events.clear()
	for e:Dictionary in hits:v.present_guard_event(e)
	var hurt:float=unit.sprite.get_meta("cosmetic_rig").m18_fx.motion.hurt
	var first:=old_hp-int(g.hp)
	verify(first>0 and hurt>0 and hits.filter(func(e):return e.kind=="hit" and e.amount>0).size()==1,"real damage settles once and reaches evolved wearer's accessory")
	old_hp=int(g.hp);m.combat.settle_heals([{"snail":false,"from":hl.id,"to":g.id,"amount":4}])
	var heals:Array=m.events.duplicate(true);m.events.clear()
	for e:Dictionary in heals:v.present_guard_event(e)
	var healed:=int(g.hp)-old_hp
	var motion=v.nodes[hl.id].sprite.get_meta("cosmetic_rig").m18_fx.motion
	var peak:=0.;var clips:Array=[]
	for frame in 8:
		await frames(1);peak=maxf(peak,motion.attack)
		var clip:String=str(v.nodes[hl.id].sprite.animation)
		if clip not in clips:clips.append(clip)
	verify(healed>0 and heals.any(func(e):return e.kind=="heal" and e.amount>0) and peak>0.0,"real heal settlement animates the equipped healer")
	probe["directed_model_events"]={"hp_loss":first,"wearer_hurt":hurt,"hp_gain":healed,"healer_action_max":peak,"clips":clips,"hit_receipts":hits,"heal_receipts":heals}
	await shot("evolved-combat-heal")

func skin_special()->void:
	var dual:bool=task=="dual"
	if not await prep_level("G278" if dual else "G201"):return
	var m=app.model;var v=app.main_view;var b:Dictionary=m.state.battle
	if not require_(b.goal.kind==("dual" if dual else "escort"),"confirmed frozen goal type"):return
	var key:="scene_basket" if dual else "scene_cart"
	var sku:="m18_basket_neon" if dual else "m18_cart_neon"
	if not await outfit(key,{"skin":sku}):return
	var tex:Texture2D=Skin18.scene_texture(sku,"default")
	var rows:Array=[]
	if dual:
		for lane in 2:
			var actual:Texture2D=v.scenery_feedback._hits.get("basket_%d"%lane,{}).get("texture")
			rows.append({"lane":lane,"matches":actual!=null and actual==tex,"bounds":str(v.m32_basket_frame(lane))})
			verify(actual!=null and actual==tex,"actual basket renderer and click texture lane %d"%lane)
	else:
		var cart=v.escort_cart
		verify(is_instance_valid(cart) and cart.visible and cart.sprite.texture==tex,"actual on-road cart sprite uses equipped item")
		if is_instance_valid(cart):rows.append({"visible":cart.visible,"skin":str(cart.costume),"matches":cart.sprite.texture==tex})
	probe["special"]={"kind":b.goal.kind,"equipped":sku,"slot":key,"normal_loaded":tex!=null,"observed":rows}
	await shot("special-map-real-skin")
	if not await outfit(key,{}):return
	verify(str(app.cosmetic_visuals.scene_equipped(m.state.profile,key)).is_empty(),"special map skin actually unequipped")
	await shot("special-map-unequipped")

func observe_game()->void:
	if task=="wardrobe":await wardrobe();return
	if task in ["dual","escort"]:await skin_special();return
	var pieces:=task.split(":")
	if not require_(pieces.size()==4,"case n:wave:speed:cache"):return
	var n:=int(pieces[0]);var w:=int(pieces[1]);var speed_:=int(pieces[2]);var cache:=int(pieces[3])
	if not require_(n in [18,24] and w in [2,4] and speed_ in [1,2,3] and cache in [0,1],"legal requested case"):return
	if not await prep_level("G143"):return
	var m=app.model;var v=app.main_view
	if "m20_frame_outfits" in v:v.m20_frame_outfits=bool(cache)
	elif cache==1:verify(false,"optimized version not installed");return
	var index:int=[1.,1.5,2.,3.].find(float(speed_))
	m.state.settings.main_speed_index=index
	verify(app.speed==float(speed_) and not v.m14_enabled,"actual speed and conservative original M14 presenter")
	var pre:=Monitor.monitors();var vs:=DisplayServer.window_get_vsync_mode()
	var watcher:=Monitor.Stages.new();watcher.model=m;watcher.process_priority=100;root.add_child(watcher)
	var context:Dictionary={"painter":Monitor.Core+"m12_perf_flowers.gd","evidence":load(Monitor.Core+"m67_evolution_evidence.gd"),"player_cue_annotations":true,"meter":load(Monitor.Core+"m32_perf_clock.gd"),"assets":Monitor.assets}
	await Pressure.run(self,n,context)
	probe["intervals"]=watcher.frame_rows.duplicate()
	probe["ticks"]=watcher.signatures.duplicate();watcher.model=null;watcher.queue_free()
	if "m20_resolved_outfits" in v:probe["outfit_calls"]={"cache_arm":cache,"calculated":v.m20_resolved_outfits,"reused_within_same_sync":v.m20_reused_outfits}
	if not failures.is_empty():return
	var q:Dictionary=opening.pressure
	verify(int(q.wave)==w and q.guards==n and q.alive_min==n and q.valid_pressure and q.actual_skill_pressure and q.spawns>=15 and q.outlet_live_frames.size()==2,"signed both sluice states, full live population, real fire and rain")
	probe["monitors"]={"pre":pre,"post":Monitor.monitors(),"vsync":vs,"speed":app.speed,"window":str(root.size),"logical":str(root.get_visible_rect().size),"adapter":RenderingServer.get_video_adapter_name()}
	# Paired frozen pixel equivalence: same tick and actual body sprite, no during-sample readback.
	var prior=app.process_mode;app.process_mode=Node.PROCESS_MODE_DISABLED
	var state_hash:=hash(m.state.battle);var imgs:Array=[]
	for k in [0,1,0]:
		if "m20_frame_outfits" in v:v.m20_frame_outfits=bool(k)
		v.sync_actors();await frames(3);await RenderingServer.frame_post_draw
		var img:Image=root.get_texture().get_image()
		imgs.append(img.get_data())
		if imgs.size()==2:verify(img.save_png(report_path.get_base_dir()+"/frozen.png")==OK,"capture native frozen whole frame")
	probe["same_rgba"]=imgs[0]==imgs[1] and imgs[0]==imgs[2]
	var rid:=root.get_viewport_rid();RenderingServer.viewport_set_measure_render_time(rid,true)
	var freeze:Array=[];await frames(4)
	for i in 12:
		var start:=Time.get_ticks_usec();await RenderingServer.frame_post_draw
		freeze.append([(Time.get_ticks_usec()-start)*.001,RenderingServer.viewport_get_measured_render_time_cpu(rid),RenderingServer.viewport_get_measured_render_time_gpu(rid),RenderingServer.get_frame_setup_time_cpu()])
	RenderingServer.viewport_set_measure_render_time(rid,false)
	probe["freeze"]=freeze;verify(probe.same_rgba and hash(m.state.battle)==state_hash and DisplayServer.window_get_vsync_mode()==vs,"same-tick full viewport, unchanged business state and player VSync")
	app.process_mode=prior
