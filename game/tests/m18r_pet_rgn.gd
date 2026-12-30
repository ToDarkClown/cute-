extends "res://tests/m15_player_journey.gd"
## Actual default campaign host and native transparent pet HWND. Real save never opened.
var samples := {}
var shots := ""
var helper := ""
const Outfits := {
	"bigmouth":{"skin":"m18_skin_corgi_stickdog","companion_fx":"m18_comp_heli","wing_fx":"m18_wing_gold","overhead_fx":"m18_over_champion","backdrop_fx":"m18_back_stool"},
	"healer":{"skin":"m18_skin_healer_neon","companion_fx":"m18_comp_brain","wing_fx":"m18_wing_tube","overhead_fx":"m18_over_certified","backdrop_fx":"m18_back_chair"},
	"claude":{"skin":"m18_skin_cat_neon","companion_fx":"m18_comp_copy","wing_fx":"m18_wing_bags","overhead_fx":"m18_over_typing","backdrop_fx":"m18_back_stool"}
}
func _initialize()->void:
	var a:=OS.get_cmdline_user_args()
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless" or a.size()!=2 or a[1]!="--test-user":
		quit(2);return
	var base:=""
	for key:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path().to_lower()
		if d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m18r_pet_rgn_") or (base!="" and d.get_base_dir()!=base):
			quit(2);return
		base=d.get_base_dir()
	if ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/").to_lower()!=OS.get_environment("APPDATA").replace("\\","/").path_join("GardenGuard").to_lower():
		quit(2);return
	report_path=a[0]
	shots=report_path.get_base_dir().path_join("pet-native")
	# The launcher stages only this signed helper in its wholly fresh test TEMP.
	helper=OS.get_environment("TEMP").path_join("m18r_native_region.py")
	if not FileAccess.file_exists(helper) or FileAccess.get_sha256(helper)!="b8b78f988733d675a5617e289a7b1943b5ce7e03989ee1b3c2afe23d2c2a3cb0" or OS.get_environment("M18_QA_PYTHON").is_empty():
		quit(3);return
	DirAccess.make_dir_recursive_absolute(shots)
	var receipt:=FileAccess.open("user://audio_terms.sha256",FileAccess.WRITE)
	var terms:=FileAccess.get_file_as_string("res://data/opentracks_terms.txt").strip_edges()
	if receipt==null or terms.is_empty():quit(3);return
	receipt.store_string(terms.sha256_text());receipt.close()
	call_deferred("run")

func write_report(ok:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"complete":ok,"host":opening,"checks":observations,"failures":failures,"native_alpha":samples,"scope":"Developer-controlled full formal app / actual GetWindowRgn rect runs, no other windows recorded. Isolation-only item ownership and sleep input; not shopping QA or human gameplay."},"  "))

func observe_game()->void:
	var m=app.model
	var ids:=[]
	for spec:Dictionary in Outfits.values():
		for sku in spec.values():
			if sku not in ids:ids.append(sku)
	var actual_wallet:int=m.state.profile.coins
	m.cosmetic_shop.install(m.state.profile)
	for sku in ids:
		if not m.state.profile.cosmetics.owned.has(sku):m.state.profile.cosmetics.owned.append(sku)
		if not require_(m.state.profile.cosmetics.owned.has(sku),"isolated wardrobe owns "+str(sku)):return
	verify(m.state.profile.coins==actual_wallet,"no wallet mutation or artificial coin popup")
	app.close_modal()
	for actor:String in Outfits:
		if actor not in m.state.profile.unlocked:m.state.profile.unlocked.append(actor)
		m.state.camp.selected_companion_id=actor
		m.state.camp.guardian=actor
		m.state.camp.sleep=false
		m.state.camp.life_clip="idle"
		var wardrobe:Dictionary=Outfits[actor]
		if not require_(m.cosmetic_shop.apply_outfit(m.state.profile,actor,{"skin":wardrobe.skin}).is_empty(),"plain same skin "+actor):return
		app.switch_mode("pet")
		app.desktop_view.refresh()
		await frames(12)
		var v=app.desktop_view
		var w:Window=app.companion_window
		if not require_(is_instance_valid(w) and w.visible and is_instance_valid(v.pet_life) and v.pet_life.actor==actor,"correct pet visible "+actor):return
		app.flush_passthrough()
		await frames(3)
		await clear_transient_ui()
		var plain:Dictionary=await compare_hwnd(w,actor+"-plain")
		if not require_(not plain.is_empty() and plain.get("kind")==2 and int(plain.get("lost_alpha_gt8",-1))==0,"unobstructed plain pet, zero cutoff in its rectangular OS region "+actor):return
		if not require_(m.cosmetic_shop.apply_outfit(m.state.profile,actor,wardrobe).is_empty(),"all four dynamic slots equipped "+actor):return
		v.refresh();await frames(12)
		for pose:String in ["idle","sleep_loop"]:
			for flip:bool in [false,true]:
				m.state.camp.life_clip=pose
				m.state.camp.sleep=pose=="sleep_loop"
				v.pet_life.state="sleep" if pose=="sleep_loop" else "idle"
				v.pet_life.state_started_at=v.pet_life.clock-3.0
				v.pet_life.remaining=99.0
				v.pet_life.speed=0.0
				v.pet_life.sync_body()
				v.sprite.flip_h=flip
				await frames(4)
				app.flush_passthrough()
				await frames(2)
				var tag:=actor+"-"+pose+("-left" if flip else "-right")
				await clear_transient_ui()
				var native:Dictionary=await compare_hwnd(w,tag)
				if not require_(not native.is_empty(),"valid system-region evidence "+tag):return
				native.clip=str(v.sprite.animation);native.facing=v.sprite.flip_h
				verify(v.sprite.flip_h==flip and (pose=="idle" or native.clip=="sleep_loop"),"actual tested facing/pose "+tag)
				verify(native.kind==2 and native.native_mask_sha==plain.native_mask_sha,"same native input/render region as skin alone "+tag)
				verify(int(native.nonzero)>250 and int(native.region_area)>0 and int(native.region_area)<w.size.x*w.size.y,"rendered pixels plus transparent pass-through "+tag)
				verify(int(native.lost_alpha_gt8)==0,"no meaningful alpha outside actual Windows region "+tag+" lost="+str(native.lost_alpha_gt8))
				write_report(false)
		m.state.camp.sleep=false;m.state.camp.life_clip="idle";v.pet_life.interrupt()
		app.switch_mode("main");await frames(6)

func clear_transient_ui()->void:
	# A phase-change/shop toast contributes its rectangle to Win32 input_polygon.
	# It is not an accessory. Dismiss the actual menus/notices and flush their OS hit region.
	if app.companion_menu.visible or app.modal_open:app.close_modal()
	app.clear_notice()
	await frames(2)
	app.clear_notice();app.flush_passthrough()
	await frames(2)
	verify(not app.toast_back.is_visible_in_tree() and not app.companion_menu.visible,"no menu or transient purchase/mode toast in P0 sample")

func compare_hwnd(w:Window,tag:String)->Dictionary:
	await RenderingServer.frame_post_draw
	var img:=w.get_texture().get_image()
	var path:=shots.path_join(tag+".png")
	if img==null or img.is_empty() or img.save_png(path)!=OK:return {}
	var hwnd:=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,w.get_window_id())
	img.convert(Image.FORMAT_RGBA8)
	var raw:=path.get_basename()+".rgba"
	var fp:=FileAccess.open(raw,FileAccess.WRITE)
	if fp==null:return {}
	fp.store_buffer(img.get_data());fp.close()
	var output:=[]
	var status:=OS.execute(OS.get_environment("M18_QA_PYTHON"),["-B","-X","utf8",helper,str(hwnd),str(OS.get_process_id()),raw,str(img.get_width()),str(img.get_height())],output,true)
	var decoded=JSON.parse_string("".join(output)) if status==0 else null
	if not decoded is Dictionary:
		print("M18R native helper exit=",status," ",output);return {}
	samples[tag]=decoded
	return decoded
