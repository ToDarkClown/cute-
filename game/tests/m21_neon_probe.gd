extends "res://tests/m20_battle_probe.gd"
## Real project entry, isolated purchased-outfit fixture; no cloned renderers or scene previews.
const ZONES := ["G146","G144","G203","G126","G131","G137"]
const WEARERS := {
 "bigmouth":"m18_skin_corgi_stickdog","claude":"m18_skin_cat_neon","mushroom":"m18_skin_mushroom_neon",
 "healer":"m18_skin_healer_neon","deepseek":"m18_skin_chicken_neon","longneck":"m18_skin_longneck_neon",
 "fog":"m18_skin_fog_neon","bell":"m18_skin_bell_neon"
}
func _initialize()->void:
	var a:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or a.size()!=3 or a[2]!="--test-user" or a[1] not in ["before","after","cross"]:quit(2);return
	report_path=a[0];task=a[1]
	var base:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path().to_lower()
		if d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m21_neon_probe_") or (not base.is_empty() and base!=d.get_base_dir()):quit(2);return
		base=d.get_base_dir()
	if ProjectSettings.globalize_path("user://").replace("\\","/").to_lower().trim_suffix("/")!=OS.get_environment("APPDATA").replace("\\","/").to_lower().path_join("gardenguard"):quit(2);return
	var t:=FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	var f:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	if t.is_empty() or f==null:quit(2);return
	f.store_string(t.sha256_text());f.close()
	Engine.set_meta(&"m21_neon_before",task=="before")
	call_deferred("run")

func write_report(ok:bool)->void:
	if report_path.is_empty():return
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"scope":"native formal game, controlled wearers and food, not natural play or independent QA","case":task,"complete":ok,"opening":opening,"checks":observations,"failures":failures,"probe":probe},"  "))

func observe_game()->void:
	if task=="cross":
		await cross_modes();return
	probe["zones"]=[]
	for gid:String in ZONES:
		if not await prep_level(gid):return
		var m=app.model;var v=app.main_view
		m.state.battle.food=150  # Wardrobe fixture, never a natural economy run.
		var units:={}
		for actor:String in WEARERS:
			var eq:={"skin":WEARERS[actor]}
			if actor=="claude": eq["companion_fx"]="m18_comp_copy"
			if actor=="healer":eq["wing_fx"]="m18_wing_tube"
			if not await outfit(actor,eq):return
			var pad:=-1
			for i in m.m1_layout().pad_to_cell.size():
				if m.placement_error(actor,i).is_empty():pad=i;break
			if not require_(pad>=0 and m.place(actor,pad),"legal recruit in "+gid+" "+actor):return
			var g:Dictionary=m.state.battle.guardians.back();units[actor]=g.id
			if actor in ["bigmouth","longneck"]:
				m.chosen_routes[actor]=Skin18.EVOLUTION_ROUTES[actor][0]
				if not require_(m.train(m.quote(g.id)),"real paid E1 "+actor):return
				if actor=="longneck" and not require_(m.train(m.quote(g.id)),"real paid E2 "+actor):return
		v.refresh();v.sync_actors();await frames(4)
		var row:={"gid":gid,"source":Source.inspect(host,app),"actual":[]}
		for actor:String in units:
			var s:SpriteFrames=v.nodes[units[actor]].sprite.sprite_frames
			var rev:=int(s.get_meta(&"m21_neon_version",0))
			var desired:int=0 if task=="before" else 1
			if not require_(s.get_meta(&"m18_skin","")==WEARERS[actor] and rev==desired,"actually bound "+actor+" "+str(rev)):return
			row.actual.append([actor,s.get_meta(&"m18_form",""),rev,s.get_meta(&"m21_neon_path","")])
		await shot(task+"-default")
		for finish:String in ["holo","gold","missing","glitch","mosaic","fakepng"]:
			if gid!=ZONES[0] and finish!="holo":continue
			if not await outfit("claude",{"skin":WEARERS.claude,"companion_fx":"m18_comp_copy","color":"m18_finish_"+finish}):return
			var sprite:AnimatedSprite2D=v.nodes[units.claude].sprite
			var rig=sprite.get_meta("cosmetic_rig").m18_fx
			if not require_(rig.motion.styles.get("companion_fx","")=="copy","green companion is an equipped follower in a single rig"):return
			if finish=="fakepng" and not require_(rig.fakepng,"legacy checker backing plate is still enabled on this wearer"):return
			if finish!="fakepng":
				if not require_(sprite.material is ShaderMaterial,"existing "+finish+" uses a shader"):return
				if task=="after" and not require_(sprite.material.get_meta(&"m21_tube_finish","")==finish,"combined finish "+finish):return
			await shot(task+"-"+finish)
		if gid==ZONES[0]:
			if not await outfit("claude",{"skin":"m18_skin_cat_liquid","color":"m18_finish_holo"}):return
			var plain_sprite:AnimatedSprite2D=v.nodes[units.claude].sprite
			var sh:ShaderMaterial=plain_sprite.material as ShaderMaterial
			if not require_(plain_sprite.sprite_frames.get_meta(&"m18_skin","")=="m18_skin_cat_liquid" and not plain_sprite.sprite_frames.has_meta(&"m21_neon_version") and sh!=null and not sh.has_meta(&"m21_tube_finish") and sh.shader.code==preload("res://scripts/garden_guard/m18_shader_finishes.gd").SHADER_HOLO,"non-stick liquid cat still uses the exact original rainbow shader"):return
			await shot(task+"-ordinary-skin-holo")
		if not await outfit("claude",{"skin":WEARERS.claude}):return
		var clean=v.nodes[units.claude].sprite
		verify(clean.material==null and not clean.get_meta("cosmetic_rig").m18_fx.motion.styles.has("companion_fx"),"unequipping restores default and removes only the miniature")
		app.close_modal();m.start_wave();app.paused=false
		var limit:=Time.get_ticks_msec()+6000
		while m.state.battle.enemies.is_empty() and Time.get_ticks_msec()<limit:await frames(1)
		if not require_(m.state.battle.phase=="battle" and not m.state.battle.enemies.is_empty(),"real waves and eight wearing units in "+gid):return
		await shot(task+"-battle")
		probe.zones.append(row)


func cross_modes()->void:
	if not await prep_level("G146"):return
	var m=app.model
	var actor:="deepseek"
	var sku:="m18_skin_chicken_stick"
	if not require_(sku not in m.state.profile.cosmetics.owned,"fresh fixture does not own the skin"):return
	await app.open_shop();await frames(10)
	var shop=app.shop_view
	if not require_(is_instance_valid(shop) and shop.is_visible_in_tree(),"real shop opened from formal host"):return
	shop.target=actor;shop.change_scope("guardian")
	var item:Dictionary=m.cosmetic_shop.by_id[sku]
	shop.focus_piece(item);await frames(6)
	var tile:Button=shop.grid.get_node_or_null("Product_"+sku)
	if not require_(is_instance_valid(tile) and not tile.disabled,"real product tile exists"):return
	await click_control(tile)
	var sprite:AnimatedSprite2D=shop.preview_actor_sprite()
	if not require_(shop.draft().get("skin","")==sku and sprite.sprite_frames.get_meta(&"m21_neon_version",0)==1,"real tile mouse click fitted projected film"):return
	var balance:int=m.state.profile.coins
	shop.buy_selected();await frames(4)
	if not require_(sku in m.state.profile.cosmetics.owned and balance-m.state.profile.coins==8800,"actual existing item bought once at unchanged 8800"):return
	shop.buy_selected();await frames(3)
	if not require_(balance-m.state.profile.coins==8800,"repeat buy rejected with unchanged balance"):return
	shop.apply_current();await frames(3)
	await shot("after-shop-try-and-buy")
	app.close_modal()
	if not await outfit(actor,{"skin":sku,"wing_fx":"m18_wing_tube"}):return
	m.state.camp.selected_companion_id=actor;m.state.camp.guardian=actor
	m.state.camp.sleep=false;m.state.camp.life_clip="idle"
	probe["cross"]=[]
	for mode:String in ["garden","pet"]:
		app.switch_mode(mode);app.desktop_view.refresh();await frames(16)
		var w:Window=app.companion_window
		var found:AnimatedSprite2D
		for sp in w.find_children("*","AnimatedSprite2D",true,false):
			if sp.is_visible_in_tree() and sp.sprite_frames!=null and sp.sprite_frames.get_meta(&"m18_skin","")==sku:
				found=sp;break
		if not require_(w.visible and is_instance_valid(found) and found.sprite_frames.get_meta(&"m21_neon_version",0)==1,"native "+mode+" visibly bound to purchased M21 body"):return
		probe.cross.append({"mode":mode,"body":str(found.get_path()),"source":str(found.sprite_frames.get_meta(&"m21_neon_path","")),"clip":str(found.animation),"window":str(w.size)})
		await RenderingServer.frame_post_draw
		if not require_(w.get_texture().get_image().save_png(report_path.get_base_dir()+"/"+mode+".png")==OK,"capture actual "+mode+" window"):return
		app.switch_mode("main");await frames(6)
