extends "res://tests/m15_player_journey.gd"
## Provenance-only comparison of actual formal entry and original vs M18 Corgi.
const CurrentArt = preload("res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd")
const LegacyArt = preload("res://scripts/garden_guard/art_library.gd")
var provenance:Dictionary={}
var captures:Array[String]=[]
func _initialize()->void:
	var a:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or a.size()!=2 or a[1]!="--test-user":
		quit(2);return
	var base:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path().to_lower()
		if d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m18r_formal_scope_") or (base!="" and d.get_base_dir()!=base):
			quit(2);return
		base=d.get_base_dir()
	if ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/").to_lower()!=OS.get_environment("APPDATA").replace("\\","/").path_join("GardenGuard").to_lower():
		quit(2);return
	report_path=a[0]
	# Same synthetic acceptance receipt as existing isolated campaign probes.
	var f:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	var terms:=FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	if f==null or terms.is_empty():quit(3);return
	f.store_string(terms.sha256_text());f.close()
	call_deferred("run")
func write_report(ok:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"complete":ok,"host":opening,"checks":observations,"failures":failures,"provenance":provenance,"shots":captures,"scope":"Formal default scene and actual game renderer; controlled skin ownership for inspection; no real user save or production code changes."},"  "))
func picture(name_:String)->void:
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var path:=report_path.get_base_dir().path_join(name_+".png")
	verify(img!=null and not img.is_empty() and img.save_png(path)==OK,"native capture "+name_)
	captures.append(path)
func sha_image(img:Image)->String:
	var ctx:=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(img.get_data())
	return ctx.finish().hex_encode()
func observe_game()->void:
	var m=app.model
	provenance={"art_provider":app.art.get_script().resource_path,"field_renderer":app.main_view.get_script().resource_path,"m1":m.m1_active(),"m12":m.m12_active()}
	if not require_(host.current=="G001" and m.m1_active() and m.m12_active(),"real current formal G001 free placement and new art"):return
	verify(provenance.art_provider.ends_with("/m12_corgi_library.gd"),"current Corgi art library")
	verify(provenance.field_renderer.ends_with("/render_view.gd"),"current formal renderer")
	var texture:Texture2D=app.art.portrait("bigmouth")
	var prior:=LegacyArt.new()
	var old:Texture2D=prior.portrait("bigmouth")
	var current_img:=texture.get_image()
	var old_img:=old.get_image()
	provenance["base_portrait_sha"]=sha_image(current_img)
	provenance["legacy_portrait_sha"]=sha_image(old_img)
	verify(provenance.base_portrait_sha!=provenance.legacy_portrait_sha,"new and legacy base portraits are demonstrably different textures")
	var pad:=-1
	for i in m.m1_layout().pad_to_cell.size():
		if m.placement_error("bigmouth",i).is_empty():
			pad=i;break
	if not require_(pad>=0 and m.place("bigmouth",pad),"place real Corgi on legal new-map cell"):return
	app.close_modal()
	app.main_view.refresh();app.main_view.sync_actors()
	await frames(16)
	var g:Dictionary=m.state.battle.guardians.back()
	var view=app.main_view.nodes.get(g.id)
	if not require_(is_instance_valid(view),"actual placed actor in formal renderer"):return
	verify(not view.uses_m18_body() and view.sprite.sprite_frames==CurrentArt.frame_set("battle"),"unskinned real Corgi uses current F1 battle frames")
	await picture("formal-default-corgi")
	var skin:="m18_skin_corgi_stickdog"
	var wing:="m18_wing_gold"
	for sku in [skin,wing]:
		if sku not in m.state.profile.cosmetics.owned:m.state.profile.cosmetics.owned.append(sku)
	var wallet:int=m.state.profile.coins
	if not require_(m.cosmetic_shop.apply_outfit(m.state.profile,"bigmouth",{"skin":skin,"wing_fx":wing}).is_empty(),"controlled isolated outfit equipped"):return
	app.main_view.refresh();app.main_view.sync_actors();await frames(10)
	view=app.main_view.nodes.get(g.id)
	if not require_(is_instance_valid(view),"same formal actor after cosmetic change"):return
	provenance["equipped_skin"]=view.sprite.sprite_frames.get_meta("m18_skin","")
	verify(view.uses_m18_body() and provenance.equipped_skin==skin,"M18 overrides F1 only when selected")
	verify(view.sprite.has_meta("cosmetic_rig") and view.sprite.get_meta("cosmetic_rig").m18_fx.motion.styles.get("wing_fx","")=="gold","actual new formal actor bound to M18 wing")
	verify(m.state.profile.coins==wallet,"no wallet charge for the controlled visual inspection")
	await picture("formal-stickdog-with-wing")
	if not require_(m.cosmetic_shop.apply_outfit(m.state.profile,"bigmouth",{}).is_empty(),"remove test skin"):return
	app.main_view.refresh();app.main_view.sync_actors();await frames(10)
	view=app.main_view.nodes.get(g.id)
	verify(not view.uses_m18_body() and view.sprite.sprite_frames==CurrentArt.frame_set("battle"),"removing M18 restores F1 Corgi, never legacy bigmouth")
	await picture("formal-restored-corgi")

