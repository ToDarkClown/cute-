extends SceneTree
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Model=preload("res://scripts/garden_guard/model.gd")
var app: Node
var assertions=0
var failures=[]
var samples=[]
var notices=[]
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func native(window: Window) -> Dictionary:
	if window.get_window_id()==DisplayServer.INVALID_WINDOW_ID:return {"visible":false,"iconic":false}
	var handle=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,window.get_window_id());var output=[]
	OS.execute("python",["-c","import ctypes,json,sys;u=ctypes.windll.user32;u.IsWindowVisible.argtypes=[ctypes.c_void_p];u.IsIconic.argtypes=[ctypes.c_void_p];h=int(sys.argv[1]);print(json.dumps(dict(visible=bool(u.IsWindowVisible(h)),iconic=bool(u.IsIconic(h)))))",str(handle)],output)
	return JSON.parse_string(output[0]) if not output.is_empty() else {}
func visible_mode(label: String) -> void:
	var main=native(root);var companion=native(app.companion_window)
	samples.append({"label":label,"mode":app.model.state.mode,"main":main,"companion":companion,"tray_hidden":app.minimized_to_tray})
	var active=companion if app.small_mode() else main
	check(active.get("visible",false) and not active.get("iconic",true),label+" active HWND visible and restored")
	check(not app.minimized_to_tray,label+" never starts hidden in tray")
	check(not main.get("visible",true) if app.small_mode() else not companion.get("visible",true),label+" only selected mode is visible")
func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var window=app.toast_back.get_viewport()
	window.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_notice_"+label+".png")
func notice_fits(label: String) -> void:
	var rect=app.toast_back.get_rect();var text_rect=app.toast.get_global_rect()
	var window: Window=app.toast_back.get_viewport()
	var canvas=app.root.size if window==root else Vector2(window.content_scale_size)
	check(rect.position.x>=0 and rect.position.y>=0 and rect.end.x<=canvas.x and rect.end.y<=canvas.y,label+" card fits logical viewport")
	check(rect.encloses(text_rect),label+" text has padding inside card")
	check(app.toast.get_line_count()*app.toast.get_line_height()<=app.toast.size.y+2,label+" every wrapped line fits measured height")
	check(app.toast_back.mouse_filter==Control.MOUSE_FILTER_IGNORE and app.toast.mouse_filter==Control.MOUSE_FILTER_IGNORE,label+" feedback does not block controls")
	check(app.toast_back.get_parent() is CanvasLayer,label+" feedback has its own drawing layer")
	notices.append({"label":label,"text":app.toast.text,"rect":str(rect),"text_size":str(app.toast.size),"lines":app.toast.get_line_count()})
func notice_cases() -> void:
	for target in ["main","garden","pet"]:
		app.switch_mode(target);await frames()
		if target == "main":
			app.clear_notice()
			await shot("main_guide")
		app.notify("已保存");await frames();notice_fits(target+" short");var short_size=app.toast_back.size
		if target == "main":
			check(app.toast_back.get_rect() == app.main_view.command_note.get_rect(), "短提示正好嵌入主线操作栏")
			check(not app.main_view.command_note.visible and app.field_notice_icon.visible, "短提示替换操作说明并显示幼苗图标")
		else:
			check(short_size.x<150,target+" short feedback shrinks to content")
		app.notify("没有有效目标 · 次数保留");await frames();notice_fits(target+" target")
		if target != "main":
			check(app.toast_back.size.x>short_size.x,target+" width follows message length")
		await shot(target+"_target")
		app.notify("保存失败 · 当前文件夹暂时无法写入，请检查磁盘剩余空间和文件权限，处理后再点击重试保存。原有进度仍然保留。");await frames();notice_fits(target+" long")
		check(app.toast.get_line_count()>1 and app.toast_back.size.y>short_size.y,target+" long feedback wraps and grows vertically")
		if target == "main":
			var bounds: Rect2 = app.toast_back.get_rect()
			var slot: Rect2 = app.main_view.command_note.get_rect()
			check(bounds.position.x == slot.position.x and bounds.size.x == slot.size.x and bounds.end.y == slot.end.y,
				"长提示向上展开，底边和两侧仍对齐操作说明位")
			check(not bounds.intersects(app.main_view.speed_button.get_rect()), "长提示避开操作按钮")
		await shot(target+"_long")
		app.model.state.settings.large_text=true;app.refresh_text_size();await frames();notice_fits(target+" large text")
		app.notify("第一行\n第二行：中文与 Latin-word-12345");await frames();notice_fits(target+" explicit newlines")
		app.notify("好了");await frames();notice_fits(target+" shrink again");check(app.toast_back.size.y<=short_size.y+5,target+" long message does not leave stale height")
		if target == "main":
			app.toast_time=.01;await create_timer(.1).timeout
			check(not app.toast_back.visible and app.main_view.command_note.visible, "主线提示到期后恢复操作说明")
		app.model.state.settings.large_text=false;app.refresh_text_size()
	app.open_settings();await frames()
	var menu_size: Vector2i=app.companion_menu.size
	var scroll_bounds: Rect2=app.companion_menu_scroll.get_rect()
	var actions_bounds: Rect2=app.modal_actions.get_rect()
	app.notify("设置已保存\n第二行提示不会改变设置窗口，也不会挤压滚动区。")
	await frames()
	notice_fits("pet floating menu")
	check(app.companion_menu.size==menu_size and app.companion_menu_scroll.get_rect()==scroll_bounds and app.modal_actions.get_rect()==actions_bounds,"floating menu bounds are unchanged while a notice is visible")
	await shot("pet_menu")
	app.toast_time=.01;await create_timer(.1).timeout
	check(not app.toast.visible and not app.toast_back.visible,"card and text expire together")
	check(app.companion_menu.size==menu_size and app.companion_menu_scroll.get_rect()==scroll_bounds and app.modal_actions.get_rect()==actions_bounds,"floating menu bounds are unchanged after the notice expires")
	app.notify("设置已保存");app.close_modal();await frames();notice_fits("pet after menu close")
func run() -> void:
	var args=OS.get_cmdline_user_args();var mode=args[args.find("--startup-mode")+1] if "--startup-mode" in args else "main"
	if "--emit-fixture" in args:
		var fixture=Model.new();fixture.start_mission();fixture.state.mode="main" if mode=="fresh" else mode
		var f=FileAccess.open(args[0]+".fixture.json",FileAccess.WRITE);f.store_string(JSON.stringify(fixture.state));f.close()
	if mode!="fresh":
		var store=Store.new();store.folder="user://test_garden_guard_s5"
		var model=Model.new();model.start_mission();model.state.mode=mode
		check(store.save(model.state),"seed saved startup mode "+mode)
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	if "--native-minimize-during-ready" in args:app.ready.connect(func():app.current_window().mode=Window.MODE_MINIMIZED)
	root.add_child(app);await frames()
	visible_mode("startup "+mode)
	await create_timer(1.2).timeout;visible_mode("settled startup "+mode)
	for target in ["garden","main","pet","main"]:
		app.switch_mode(target);await frames();visible_mode("switch "+target)
	app.minimize_to_tray();await frames();app.restore_from_tray();await frames();visible_mode("restore main from tray")
	if "--notices" in args:await notice_cases()
	app.audio.stop_all();app.flush_save()
	var file=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"native_samples":samples,"notices":notices},"\t"));file.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures,"native_samples":samples}));quit(0 if failures.is_empty() else 1)
func _initialize() -> void:call_deferred("run")
