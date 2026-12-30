extends Node
## Standalone campaign host. Every map is read from the installed game; the
## trusted scene, not the user's command line, selects the business rules.
signal campaign_ready(gid:String)
const Catalog=preload("res://scripts/garden_guard/m14/resource_catalog.gd")
const SaveStore=preload("res://scripts/garden_guard/m14/save_store.gd")
const Factory=preload("res://scripts/garden_guard/m14/factory.gd")
const Shell=preload("res://scripts/garden_guard/m14/generated/core/m67_app.gd")
const Art=preload("res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd")
const ThemeM12=preload("res://scripts/garden_guard/m14/generated/core/m12_theme.gd")
const UI=preload("res://scripts/garden_guard/m14/generated/core/rework_ui.gd")
var store=SaveStore.new()
var app
var current:=""
var had_save:=false
var blocked:=false
var opened:=false
var loading:=false
var scheduled:=false
var last_error:=""
var _last_snapshot:Dictionary={}
var _saved_warning:=""
# The plain campaign scene opts into its permanent namespace. Historical
# probes/candidate hosts keep their original identity and cannot open that bank.
func uses_player_profile()->bool:return false

func _enter_tree()->void:
	store.player_profile=uses_player_profile()
	Engine.set_meta("garden_guard_m14_campaign",true)
func _exit_tree()->void:
	Engine.remove_meta("garden_guard_m14_campaign")
func _ready()->void:
	# Reject invalid launcher paths BEFORE even looking for the terms receipt.
	if uses_player_profile():
		var trusted:Dictionary=store.Paths.roots(true)
		if trusted.has("error"):fail_closed(str(trusted.error));return
	if uses_player_profile() or OS.has_feature("template"):
		if not await preload("res://scripts/garden_guard/audio_terms.gd").new().confirm(self):
			return
	call_deferred("_boot")
func _boot()->void:
	var opened_slot:Dictionary=store.open_slot("main")
	if not opened_slot.get("ok",false):
		fail_closed(str(opened_slot.get("error",store.error)));return
	opened=true;had_save=opened_slot.get("exists",false)
	_saved_warning=str(opened_slot.get("warning",""))
	var snapshot:Dictionary=opened_slot.get("payload",{})
	if not Catalog.verify_registry():fail_closed(Catalog.last_error);return
	await _mount(_initial_gid(snapshot),snapshot,had_save)
func _initial_gid(snapshot:Dictionary)->String:return str(snapshot.get("current","G001"))
func _restore_or_seed(model,snapshot:Dictionary,_gid:String)->bool:
	return snapshot.is_empty() or store.apply_persistent(model,snapshot)
func _mount(gid:String,snapshot:Dictionary,offer_continue:bool)->void:
	loading=true;scheduled=false
	var restore:=func(model,g:String)->bool:return _restore_or_seed(model,snapshot,g)
	var next_model=Factory.build(gid,restore,offer_continue and not snapshot.is_empty())
	if next_model==null:fail_closed(Factory.last_error);return
	var plan:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/m14/runtime/m67_plan.json"))
	if not plan is Dictionary or not plan.get("maps") is Dictionary or not ThemeM12.apply_plan(plan.maps,next_model.held_candidate):
		fail_closed("战役目录与关卡资源不匹配。");return
	if is_instance_valid(app):
		var old=app
		app=null
		old.set_process(false);old.set_process_input(false)
		if old.audio!=null:old.audio.stop_all()
		remove_child(old);old.free()
	var view=Shell.new()
	current=gid;app=view
	app.store.host=self;app.campaign_host=self;app.model=next_model
	app.art=Art.new();app.m67_plan=plan.maps
	next_model.economy_persist=save_checkpoint
	add_child(app)
	var installed=UI.install(app)
	if not is_instance_valid(installed):fail_closed("无法装配战役操作界面。");return
	app.art.install_wardrobe(app.cosmetic_visuals)
	preload("res://scripts/garden_guard/m14/render.gd").install(app)
	app.focused=true;Engine.max_fps=60
	app.model.economy_persist=save_checkpoint
	app.audio.select_campaign_music(next_model)
	var stream:AudioStream=app.audio.main_story_music.stream
	if stream==null or stream.resource_path!=str(next_model.held_candidate.brief.bgm):
		fail_closed("无法载入本区域音乐。");return
	await get_tree().process_frame
	if not is_instance_valid(app):return
	ThemeM12.first_prep(app);app.m12_project_copy()
	get_window().title="守住萝卜田 · "+ThemeM12.heading(gid)
	loading=false
	if not save_checkpoint():fail_closed(store.error);return
	if offer_continue:_welcome()
	if not _saved_warning.is_empty():app.notify(_saved_warning);_saved_warning=""
	campaign_ready.emit(current)
func _welcome()->void:
	var page=app.s4_menu.page("欢迎回来",false,false,460,true)
	app.s4_menu.info_card(page,ThemeM12.heading(current),"继续当前关卡，或从已解锁的战役中重新选择。")
	app.s4_menu.menu_button(app.modal_actions,"战役选关",app.show_levels)
	var keep=app.s4_menu.menu_button(app.modal_actions,"继续游戏",app.close_modal)
	keep.name="ContinueCampaign";keep.theme_type_variation="JournalPrimaryAction";keep.grab_focus()
func travel(gid:String)->bool:
	if blocked or loading or not is_instance_valid(app) or not app.model.available_level(gid):return false
	if not save_checkpoint():app.notify("进度未保存，未切换关卡。");return false
	loading=true;scheduled=false
	var snapshot:Dictionary=store.snapshot(app.model,current)
	call_deferred("_mount",gid,snapshot,false)
	return true
func restart_current()->bool:return travel(current)
func save_checkpoint()->bool:
	if not opened or blocked or not is_instance_valid(app):return false
	if loading:return false
	scheduled=false
	var resume_gid:=current
	var b:Dictionary=app.model.state.battle
	if b.get("phase","")=="victory" and current in app.model.state.profile.get("cleared",[]) and b.get("id","") in app.model.state.profile.get("settled",[]):
		var next:=int(current.substr(1))+1
		var successor:="G%03d"%next
		if next<=300 and successor not in app.model.state.profile.cleared and app.model.available_level(successor):resume_gid=successor
	var payload:Dictionary=store.snapshot(app.model,resume_gid)
	if payload==_last_snapshot:
		_m19_after_honor_commit()
		return true
	if not store.commit_model(app.model,resume_gid):
		last_error=store.error;return false
	_last_snapshot=payload.duplicate(true)
	_m19_after_honor_commit()
	return true
# Read-only milestone presentation: only after the canonical save succeeds.
func _m19_after_honor_commit()->void:
	if not uses_player_profile() or not is_instance_valid(app) or not app.model.has_method("m19_take_new_honors"):
		return
	var milestones:Array[String]=app.model.m19_take_new_honors()
	if milestones.is_empty():
		return
	var view_ref:WeakRef=weakref(app)
	var synopsis:String=" · ".join(PackedStringArray(milestones.slice(0,2)))
	if milestones.size()>2:
		synopsis+="  +%d"%int(milestones.size()-2)
	_m19_show_honor_notice.call_deferred(view_ref,synopsis)

func _m19_show_honor_notice(view_ref:WeakRef,synopsis:String,waited:bool=false)->void:
	var view=view_ref.get_ref()
	if not is_instance_valid(view) or app!=view:
		return
	if not waited and view.toast_time>0 and view.notice_priority>0:
		get_tree().create_timer(clampf(float(view.toast_time)+0.05,0.1,15.0)).timeout.connect(_m19_show_honor_notice.bind(view_ref,synopsis,true),CONNECT_ONE_SHOT)
		return
	view.notify("荣誉手记 · "+synopsis)
func queue_save()->void:
	if scheduled or loading or blocked:return
	scheduled=true;call_deferred("_flush_queued")
func _flush_queued()->void:
	if scheduled and not save_checkpoint() and is_instance_valid(app):
		app.save_failure=true;app.if_storage_error()
func fail_closed(reason:String)->void:
	blocked=true;loading=false;last_error=reason
	push_error("Campaign: "+reason)
	if is_instance_valid(app):app.set_process(false);app.set_process_input(false)
	var dialog:=AcceptDialog.new()
	dialog.title="无法继续游戏";dialog.dialog_text=reason+"\n未覆盖存档，请关闭游戏后检查资源或存档。"
	get_tree().root.add_child(dialog);dialog.confirmed.connect(func():get_tree().quit(2));dialog.close_requested.connect(func():get_tree().quit(2))
	if DisplayServer.get_name()!="headless":dialog.popup_centered()
