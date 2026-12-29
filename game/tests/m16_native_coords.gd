extends RefCounted
## Requests exactly one non-destructive, window-scoped Win32 click on Desk Pet Settings.
static func menu_button(w:Window)->Button:
	for item in w.find_children("*","Button",true,false):
		if item.is_visible_in_tree() and item.text=="桌宠设置":return item
	return null

static func button_px(w:Window,b:Button)->Rect2:
	var vp:=Vector2(w.content_scale_size)
	var factor:=minf(w.size.x/vp.x,w.size.y/vp.y)
	var letterbox:=(Vector2(w.size)-vp*factor)*.5
	var r:Rect2=b.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,b.size)
	return Rect2(letterbox+r.position*factor,r.size*factor)

static func click_probe(t,w:Window,phase:String)->Vector2:
	var button:=menu_button(w)
	if not t.require_(button!=null,"safe desktop settings button present before physical "+phase):return Vector2.ZERO
	var rect:=button_px(w,button)
	var pixel:=Vector2i(rect.get_center().round())
	var req={"schema":"m16.safe-settings-click/1","phase":phase,"pid":OS.get_process_id(),"hwnd":str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,w.get_window_id())),"width":w.size.x,"height":w.size.y,"x":pixel.x,"y":pixel.y,"title":w.title}
	var dir:String=t.report_path.get_base_dir()
	var path:=dir.path_join(phase+"-menu-request.json")
	var f:=FileAccess.open(path+".new",FileAccess.WRITE);f.store_string(JSON.stringify(req));f.close()
	if not t.require_(DirAccess.rename_absolute(path+".new",path)==OK,"published single safe click request"):return Vector2.ZERO
	var end:=Time.get_ticks_msec()+6000
	var result:=dir.path_join(phase+"-menu-reply.json")
	while Time.get_ticks_msec()<end:
		if FileAccess.file_exists(result) and w.find_child("PetVolumeSlider",true,false)!=null:break
		await t.frames(2)
	var answer:Variant=JSON.parse_string(FileAccess.get_file_as_string(result)) if FileAccess.file_exists(result) else null
	var ok:bool=answer is Dictionary and answer.get("posted",false) and w.find_child("PetVolumeSlider",true,false)!=null
	t.verify(ok,"Win32 click at computed physical pixels opens real Desk Pet Settings: "+phase)
	t.log_.get_or_add("native_menu_click",{})[phase]={"physical_click":str(pixel),"physical_button":str(rect),"real_settings":ok,"os_observer":answer}
	return rect.size
