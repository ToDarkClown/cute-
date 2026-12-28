extends RefCounted
## Real candidate menus in an explicitly disposable profile. No field battle or win claims.
const Id = preload("res://scripts/garden_guard/m13_identity.gd")
const F1 = preload("res://tests/m12_corgi_library.gd")
const Typers = preload("res://scripts/garden_guard/s6_typing_actors.gd")

static func card_inputs(menu: Node) -> Dictionary:
	var out := {}
	for l in menu.find_children("*", "Label", true, false):
		var label := l as Label
		var p := label.get_parent()
		while p != menu and p != null and not p is Button: p = p.get_parent()
		if p is Button and not p.tooltip_text.is_empty():
			out[label.text] = p.tooltip_text
	return out

static func run(t) -> void:
	var app=t.app; var m=app.model
	var eligible := Id.enabled_for(m)
	t.verify(eligible, "M13 --test-user genuine candidate with existing M12 rules")
	if not eligible: return
	var coins:int=m.state.profile.coins
	var prior:String=m.state.camp.selected_companion_id
	var outfit:Dictionary=m.cosmetic_shop.outfit(m.state.profile,"bigmouth").duplicate(true)
	t.verify(Id.name_for("bigmouth","大嘴守卫",false)=="大嘴守卫","formal fallback unchanged")
	t.verify(Id.name_for("custom_role","古代大嘴兽",true)=="古代大嘴兽","unknown ID/name not replaced")
	t.verify(m.lookup(m.data.guardians,"bigmouth").name=="大嘴守卫","legacy identity untouched")
	for a:String in Id.NAMES:
		var data:Dictionary=m.lookup(m.data.guardians,a)
		t.verify(Id.shown(m,a,str(data.name))==Id.NAMES[a],"resolved intrinsic identity "+a)
		t.verify(app.art.portrait(a)!=null and app.cosmetic_visuals.frames(a,"life",{"skin":"default"})!=null,"live E0 portrait/animation "+a)
	# Verify the source formally returned for asset prewarm, not just visible pixels.
	for context in ["life","battle"]:
		for skin in ["default","bigmouth_garden"]:
			var opts := {"skin":skin,"color":"bigmouth_palette"}
			var warm:Array=app.cosmetic_visuals.equipped_art_paths("bigmouth",context,opts)
			var frames:SpriteFrames=app.cosmetic_visuals.frames("bigmouth",context,opts)
			var tex:=frames.get_frame_texture("idle",0) as AtlasTexture
			t.verify(tex!=null and tex.atlas!=null and warm[0]==tex.atlas.resource_path and str(warm[0]).begins_with(F1.BASE),"warm-up and actual F1 atlas agree: "+str(context)+"/"+str(skin))
			var poses:Dictionary=app.cosmetic_visuals.extra_poses.get("bigmouth/"+str(skin)+"/"+str(context),{})
			var total:int=0
			for clip in frames.get_animation_names():
				total+=frames.get_frame_count(clip)
				t.verify(poses.get(str(clip),{}).size()==frames.get_frame_count(clip),"per-frame anchors "+str(skin)+"/"+str(context)+"/"+str(clip))
			t.verify(total>0,"genuine existing animation frame count")
	var old_selected_ok:bool=prior=="bigmouth" or m.camp_goals.select_actor("bigmouth")
	t.verify(old_selected_ok,"existing unlocked actor selected by service")
	if not old_selected_ok: return
	var p=app.s4_menu.pet_menu_ui()
	app.switch_mode("pet");await t.frames(6)
	p.companions();await t.frames(4)
	var names:=card_inputs(p.body)
	t.verify(names.has("菜叶柯基") and str(names.get("菜叶柯基","")).begins_with("菜叶柯基") and not names.has("大嘴守卫"),"visible companion selection and hover both use F1 identity")
	t.verify(names.has("叶帽医师") and names.has("铃铛团子"),"other companion names unchanged")
	await RenderingServer.frame_post_draw
	var im:Image=p.body.get_viewport().get_texture().get_image()
	t.verify(im!=null and not im.is_empty() and im.save_png(t.report_path.get_base_dir().path_join("M13-生活桌宠选角.png"))==OK,"native pet menu screenshot")
	app.close_modal()
	app.switch_mode("typing");await t.frames(6)
	p.typing_companions();await t.frames(4)
	var supported:Array=p._typing_choices()
	t.verify(supported.size()==3 and supported.has("fog") and supported.has("deepseek") and supported.has("claude"),"typing real rig readiness / three original actors")
	t.verify(not supported.has("bigmouth") and not Typers.selectable(m.state,"bigmouth"),"candidate does not add typing Corgi or change saved typing IDs")
	var typing_names:=card_inputs(p.body)
	t.verify(typing_names.has("鸡太美") and typing_names.has("萝卜猫") and typing_names.has("雾团守护") and not typing_names.has("菜叶柯基"),"actual typing chooser matches original roster")
	await RenderingServer.frame_post_draw
	im=p.body.get_viewport().get_texture().get_image()
	t.verify(im!=null and not im.is_empty() and im.save_png(t.report_path.get_base_dir().path_join("M13-打字模式选角.png"))==OK,"native typing chooser screenshot")
	app.close_modal();app.switch_mode("main");await t.frames(4)
	await preload("res://tests/m12_corgi_probe.gd").check_modes(t,app)
	if prior!="bigmouth":m.camp_goals.select_actor(prior)
	t.verify(m.state.profile.coins==coins and m.cosmetic_shop.outfit(m.state.profile,"bigmouth")==outfit,"mode visits and wardrobe preview did not spend or equip")
